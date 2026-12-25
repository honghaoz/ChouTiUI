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

extension CALayer {

  /// Returns the layer's animations that change its frame, in the order that Core Animation applies them.
  ///
  /// - Parameter now: The current time, in the layer's time space.
  /// - Returns: The animations.
  func frameAnimations(at now: TimeInterval) -> [CAAnimation] {
    animationsInBeginOrder(at: now).filter { $0.animates(FrameGeometry.frameKeyPaths) }
  }

  /// Returns the layer's animations that change its size, in the order that Core Animation applies them.
  ///
  /// - Parameter now: The current time, in the layer's time space.
  /// - Returns: The animations.
  func sizeAnimations(at now: TimeInterval) -> [CAAnimation] {
    animationsInBeginOrder(at: now).filter { $0.animates(FrameGeometry.sizeKeyPaths) }
  }

  /// The current time, in the layer's time space.
  var currentTime: TimeInterval {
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

  /// Returns the layer's animations, from the first to begin to the last, and in the order they were added when they begin together.
  ///
  /// That's how they show on screen. It's not the order of `animationKeys()`, which has an animation without a begin time
  /// first, as if it began before the others, although it begins at the commit. `presentation()` has that order too.
  ///
  /// - Parameter now: The current time, in the layer's time space.
  /// - Returns: The animations.
  private func animationsInBeginOrder(at now: TimeInterval) -> [CAAnimation] {
    animations().enumerated()
      .map { (index: $0.offset, beginTime: $0.element.beginTime(ifUncommitted: now), animation: $0.element) }
      .sorted { ($0.beginTime, $0.index) < ($1.beginTime, $1.index) }
      .map(\.animation)
  }

  /// Returns the frame that animations give the layer at a time, the way Core Animation shows it.
  ///
  /// Unlike the presentation layer, which only has the current frame, this can tell the frame ahead of time. The layer
  /// doesn't need to be in a window.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - animations: The layer's animations that change its frame, see `frameAnimations(at:)`.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet. If `nil`, it's `time`.
  /// - Returns: The frame, or `nil` if it can't be evaluated, such as for keyframes along a path or a transformed layer.
  func animatedFrame(at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval? = nil) -> CGRect? {
    guard !isTransformed else {
      return nil
    }
    return AnimatedGeometry(layer: self, animations: animations, keyPaths: FrameGeometry.frameKeyPaths, commitTime: commitTime ?? time).frame(at: time)
  }

  /// Returns the sizes that animations give the layer over time.
  ///
  /// - Parameters:
  ///   - animations: The layer's animations that change its size, see `sizeAnimations(at:)`.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet.
  /// - Returns: The geometry, of which only the size is evaluated.
  func animatedSizes(animations: [CAAnimation], commitTime: TimeInterval) -> AnimatedGeometry {
    AnimatedGeometry(layer: self, animations: animations, keyPaths: FrameGeometry.sizeKeyPaths, commitTime: commitTime)
  }

  /// Returns the size that animations give the layer at a time, see `animatedFrame(at:animations:commitTime:)`.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - animations: The layer's animations that change its size, see `sizeAnimations(at:)`.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet.
  /// - Returns: The size, or `nil` if an animation can't be evaluated.
  func animatedSize(at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval) -> CGSize? {
    animatedSizes(animations: animations, commitTime: commitTime).size(at: time)
  }
}

extension CAAnimation {

  /// Whether the animation begins at the commit or at an offset from it, which Core Animation then turns into a time.
  var isUncommitted: Bool {
    let mode = value(forKey: Self.beginTimeModeKey) as? String
    // UIKit sets an offset for an animation with a delay. on a layer that is paused at 0, the commit is at 0 too
    return mode == "relative" || (beginTime == 0 && mode != "absolute")
  }

  /// Returns the time that the animation begins at.
  ///
  /// - Parameter commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The time, in the layer's time space.
  func beginTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    isUncommitted ? commitTime + beginTime : beginTime
  }

  /// Returns the time after which the animation shows the same: its end, or its begin when it's paused.
  ///
  /// - Parameter commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The time, in the layer's time space.
  func lastChangeTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    AnimationClock(self).lastChangeTime(ifUncommitted: commitTime)
  }

  /// Returns whether the animation, or an animation in the group, animates one of the key paths.
  ///
  /// - Parameter keyPaths: The key paths.
  /// - Returns: `true` if it animates at least one of them.
  func animates(_ keyPaths: Set<String>) -> Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains { $0.animates(keyPaths) }
    }
    return (self as? CAPropertyAnimation)?.keyPath.map { keyPaths.contains($0) } ?? false
  }

  /// Whether the animation, or an animation in the group, animates the size.
  var animatesSize: Bool {
    animates(FrameGeometry.sizeKeyPaths)
  }

  /// Whether the animation, or an animation in the group, animates the transform.
  fileprivate var animatesTransform: Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains(where: \.animatesTransform)
    }
    return (self as? CAPropertyAnimation)?.keyPath?.split(separator: ".").first == "transform"
  }

  /// Returns whether the animation stays on its layer without changing it any more: it's paused, or finished and not removed.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: `true` if it doesn't change the layer from this time on.
  func isAtRest(at time: TimeInterval) -> Bool {
    AnimationClock(self).isAtRest(at: time)
  }

  private static let beginTimeModeKey = String("emiTnigeb".reversed() + "Mode") // beginTimeMode
}
