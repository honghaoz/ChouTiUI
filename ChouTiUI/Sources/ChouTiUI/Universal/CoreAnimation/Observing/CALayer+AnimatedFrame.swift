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
    animations().filter { $0.animatesSize || $0.animates(Constants.positionKeyPaths) }
  }

  /// The layer's animations that change its size.
  func sizeAnimations() -> [CAAnimation] {
    animations().filter(\.animatesSize)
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
    // `presentation()` has a positive size too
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

// MARK: - Constants

private enum Constants {

  /// The key paths of the position.
  static let positionKeyPaths: Set<String> = ["position", "position.x", "position.y"]
}
