//
//  CALayer+AnimatedFrame.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/1/25.
//  Copyright © 2020 Honghao Zhang.
//
//  MIT License
//
//  Copyright (c) 2020 Honghao Zhang (github.com/honghaoz)
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to
//  deal in the Software without restriction, including without limitation the
//  rights to use, copy, modify, merge, publish, distribute, sublicense, and/or
//  sell copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
//  IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
//  FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
//  AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
//  LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
//  FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS
//  IN THE SOFTWARE.
//

import QuartzCore

@_spi(Private) import ComposeUI

extension CALayer {

  /// The layer's animations that change its frame.
  func frameAnimations() -> [CAAnimation] {
    animations().filter { $0.animates(Constants.frameKeyPaths) }
  }

  /// The layer's animations that change its size.
  func sizeAnimations() -> [CAAnimation] {
    animations().filter(\.animatesSize)
  }

  /// The current media time, in the layer's time space.
  ///
  /// Unlike ComposeUI's animation clock, it doesn't hold still during a run loop turn.
  var currentMediaTime: TimeInterval {
    convertTime(CACurrentMediaTime(), from: nil)
  }

  /// Whether the layer's time stands still, because it or a layer that it's in is paused.
  var isPaused: Bool {
    let now = CACurrentMediaTime()
    return convertTime(now, from: nil) == convertTime(now + 1, from: nil)
  }

  /// Whether the layer has a transform, or gets one from an animation. Its frame isn't at its size then.
  var isTransformed: Bool {
    !CATransform3DIsIdentity(transform) || animations().contains(where: \.animatesTransform)
  }

  /// Returns the frame that animations give the layer at a time, the way Core Animation shows it.
  ///
  /// Unlike the presentation layer, which only has the current frame, this can tell the frame ahead of time. The layer
  /// doesn't need to be in a window.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - animations: The layer's animations that change its frame, see `frameAnimations()`.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet. If `nil`, it's `time`.
  /// - Returns: The frame, or `nil` if it can't be evaluated, such as for keyframes along a path or a transformed layer.
  func animatedFrame(at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval? = nil) -> CGRect? {
    guard !isTransformed else {
      return nil
    }
    let commitTime = commitTime ?? time
    let animatedPosition = AnimatedValue(keyPath: "position", modelValue: position, animations: animations, commitTime: commitTime)
    guard case .value(let position as CGPoint) = animatedPosition.value(at: time),
          let size = animatedSize(at: time, animations: animations, commitTime: commitTime)
    else {
      return nil
    }
    return CGRect(
      x: position.x - anchorPoint.x * size.width,
      y: position.y - anchorPoint.y * size.height,
      width: size.width,
      height: size.height
    )
  }

  /// Returns the size that animations give the layer at a time, see `animatedFrame(at:animations:commitTime:)`.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - animations: The layer's animations that change its size, see `sizeAnimations()`.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet.
  /// - Returns: The size, or `nil` if an animation can't be evaluated.
  func animatedSize(at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval) -> CGSize? {
    animatedSizes(animations: animations, commitTime: commitTime)(time)?.magnitude
  }

  /// Returns the sizes that animations give the layer over time.
  ///
  /// - Parameters:
  ///   - animations: The layer's animations that change its size, see `sizeAnimations()`.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet.
  /// - Returns: A block that returns the size at a time, which is negative when an animation goes past zero, or `nil` if an
  ///   animation can't be evaluated.
  func animatedSizes(animations: [CAAnimation], commitTime: TimeInterval) -> (TimeInterval) -> CGSize? {
    // the animations are read once for all times
    let animatedSize = AnimatedValue(keyPath: "bounds.size", modelValue: bounds.size, animations: animations, commitTime: commitTime)
    return { time in
      guard case .value(let size as CGSize) = animatedSize.value(at: time) else {
        return nil
      }
      return size
    }
  }
}

extension CGSize {

  /// The size with a positive width and height, as `presentation()` has it.
  var magnitude: CGSize {
    CGSize(width: abs(width), height: abs(height))
  }
}

extension CAAnimation {

  /// Whether the animation begins at the commit or at an offset from it, which Core Animation then turns into a time.
  var isUncommitted: Bool {
    beginTime(ifUncommitted: 0) != beginTime(ifUncommitted: 1)
  }

  /// Returns the time that the animation begins at.
  ///
  /// - Parameter commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The time, in the layer's time space.
  func beginTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    AnimationPlayback(self, commitTime: commitTime).beginTime
  }

  /// Returns the time after which the animation shows the same: its end, or its begin when it's paused.
  ///
  /// - Parameter commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The time, in the layer's time space.
  func lastChangeTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    AnimationPlayback(self, commitTime: commitTime).settleTime
  }

  /// Returns whether the animation stays on its layer without changing it any more: it's paused, or finished and not removed.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: `true` if it doesn't change the layer from this time on.
  func isAtRest(at time: TimeInterval) -> Bool {
    (speed == 0 || !isRemovedOnCompletion) && time >= lastChangeTime(ifUncommitted: time)
  }

  /// Whether the animation, or an animation in the group, animates the size.
  var animatesSize: Bool {
    animates(Constants.sizeKeyPaths)
  }

  /// Whether the animation, or an animation in the group, animates the transform.
  fileprivate var animatesTransform: Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains(where: \.animatesTransform)
    }
    return (self as? CAPropertyAnimation)?.keyPath?.split(separator: ".").first == "transform"
  }

  /// Returns whether the animation, or an animation in the group, animates one of the key paths.
  ///
  /// - Parameter keyPaths: The key paths.
  /// - Returns: `true` if it animates at least one of them.
  fileprivate func animates(_ keyPaths: Set<String>) -> Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains { $0.animates(keyPaths) }
    }
    return (self as? CAPropertyAnimation)?.keyPath.map { keyPaths.contains($0) } ?? false
  }
}

// MARK: - Constants

private enum Constants {

  /// The key paths of the size.
  static let sizeKeyPaths: Set<String> = ["bounds", "bounds.size", "bounds.size.width", "bounds.size.height"]

  /// The key paths of the frame.
  static let frameKeyPaths: Set<String> = sizeKeyPaths.union(["position", "position.x", "position.y"])
}
