//
//  CAAnimation+Extensions.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/30/26.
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
  var animatesTransform: Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains(where: \.animatesTransform)
    }
    return (self as? CAPropertyAnimation)?.keyPath?.rootKeyPath == "transform"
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

  // MARK: - Constants

  private enum Constants {

    /// The key paths of the size.
    static let sizeKeyPaths: Set<String> = ["bounds", "bounds.size", "bounds.size.width", "bounds.size.height"]
  }
}
