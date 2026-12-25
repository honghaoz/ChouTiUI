//
//  CAAnimation+Extensions.swift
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

public extension CAAnimation {

  /// Calculates the progress of the animation for the given progress by time.
  ///
  /// - Parameters:
  ///   - t: The progress of the animation by time. The value should be between 0 and 1.
  /// - Returns: The progress of the animation.
  func progress(for t: Float) -> Float? {
    AnimationProgress(self).value(for: t)
  }
}

/// How an animation progresses over time. Its timing function is read once, since that takes longer than solving it.
struct AnimationProgress {

  private let timingFunction: CAMediaTimingFunction?
  private let springAnimation: CASpringAnimation?

  /// Read how an animation progresses.
  ///
  /// - Parameter animation: The animation. It shouldn't change while this is used.
  init(_ animation: CAAnimation) {
    timingFunction = animation.timingFunction
    springAnimation = animation as? CASpringAnimation
  }

  /// Returns the progress of the animation, see `CAAnimation.progress(for:)`.
  ///
  /// - Parameter t: The progress of the animation by time. The value should be between 0 and 1.
  /// - Returns: The progress, or `nil` when it's linear and the animation has no timing function.
  func value(for t: Float) -> Float? {
    let timedProgress = timingFunction?.solveForInput(t)
    guard let springAnimation else {
      return timedProgress
    }
    guard let timedProgress else {
      return springAnimation.solveForInput(t)
    }
    // the timing function changes the time that the spring shows. before the spring's begin it shows its from value, and
    // from its end on its to value, even when the spring hasn't settled
    guard timedProgress >= 0, timedProgress < 1 else {
      return timedProgress < 0 ? 0 : 1
    }
    return springAnimation.solveForInput(timedProgress)
  }
}
