//
//  SizedPathMorph.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

/// A change of a sized path to another one over time, such as when a shape animates.
struct SizedPathMorph {

  /// Returns the path that it starts from, for a size, or `nil` when the path isn't known for that size.
  let fromPath: (CGSize) -> CGPath?

  /// Returns the path that it ends at, for a size.
  let toPath: (CGSize) -> CGPath

  /// The animation that tells how far it is, from 0 to 1.
  let progressAnimation: CABasicAnimation

  private let clock: AnimationClock

  /// Initialize a change.
  ///
  /// - Parameters:
  ///   - fromPath: Returns the path that it starts from, for a size, or `nil` when the path isn't known for that size.
  ///   - toPath: Returns the path that it ends at, for a size.
  ///   - progressAnimation: The animation that tells how far it is, from 0 to 1.
  init(fromPath: @escaping (CGSize) -> CGPath?, toPath: @escaping (CGSize) -> CGPath, progressAnimation: CABasicAnimation) {
    self.fromPath = fromPath
    self.toPath = toPath
    self.progressAnimation = progressAnimation
    self.clock = AnimationClock(progressAnimation)
  }

  /// Returns how far it is at a time.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - commitTime: The time of the commit if the animation isn't committed yet.
  /// - Returns: The progress, below 0 or over 1 when a spring goes past an end.
  func progress(at time: TimeInterval, commitTime: TimeInterval) -> CGFloat {
    let elapsedTime = clock.elapsedTime(at: time, ifUncommitted: commitTime)
    guard clock.isSupported, !(clock.isRemovedOnCompletion && clock.isFinished(elapsedTime: elapsedTime)) else {
      return 1
    }
    return clock.progress(elapsedTime: elapsedTime) ?? 1
  }

  /// Returns the path for a size, between the two paths.
  ///
  /// - Parameters:
  ///   - size: The size.
  ///   - progress: How far the path is on its way, see `progress(at:commitTime:)`.
  /// - Returns: The path, or `nil` when there is no path to start from, or when the two paths have different segments, so
  ///   there is no path between them.
  func path(for size: CGSize, progress: CGFloat) -> CGPath? {
    fromPath(size).flatMap { PathPoints($0).path(to: PathPoints(toPath(size)), progress: progress) }
  }

  /// Returns an animation of `path` for a size that doesn't animate. It stays at the end when there is no path to start from.
  ///
  /// - Parameter size: The size.
  /// - Returns: The animation.
  func pathAnimation(for size: CGSize) -> CAAnimation {
    progressAnimation.copy(keyPath: "path") { (value: CGFloat, _) in
      (value == 0 ? fromPath(size) : nil) ?? toPath(size)
    }
  }
}
