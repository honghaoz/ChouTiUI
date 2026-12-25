//
//  AnimationClock.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/25/26.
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

/// The timing of an animation, read once, since reading an animation's properties takes longer than evaluating them.
struct AnimationClock {

  /// The time that the animation begins at, or the offset from the commit if it isn't committed yet.
  let beginTime: TimeInterval

  let isUncommitted: Bool
  let isRemovedOnCompletion: Bool

  private let curve: AnimationCurve
  private let duration: TimeInterval
  private let speed: TimeInterval
  private let timeOffset: TimeInterval
  private let autoreverses: Bool
  private let fillMode: CAMediaTimingFillMode

  /// The time that the animation runs for with its repeats, in its own timeline.
  private let activeDuration: TimeInterval

  /// Read the timing of an animation.
  ///
  /// - Parameter animation: The animation. It shouldn't change while the clock is used.
  init(_ animation: CAAnimation) {
    curve = AnimationCurve(animation)
    beginTime = animation.beginTime
    isUncommitted = animation.isUncommitted
    isRemovedOnCompletion = animation.isRemovedOnCompletion
    duration = animation.duration
    speed = TimeInterval(animation.speed)
    timeOffset = animation.timeOffset
    autoreverses = animation.autoreverses
    fillMode = animation.fillMode
    if animation.repeatDuration > 0 {
      activeDuration = animation.repeatDuration
    } else {
      let repeatCount = animation.repeatCount
      activeDuration = duration * (repeatCount > 0 ? TimeInterval(repeatCount) : 1) * (autoreverses ? 2 : 1)
    }
  }

  /// Whether the animation can be evaluated: it has a duration and doesn't run backwards.
  var isSupported: Bool {
    duration > 0 && speed >= 0
  }

  /// Returns the time since the animation began.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The time, negative before the animation begins.
  func elapsedTime(at time: TimeInterval, ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    time - beginTime(ifUncommitted: commitTime)
  }

  /// Returns the time after which the animation shows the same, see `CAAnimation.lastChangeTime(ifUncommitted:)`.
  ///
  /// - Parameter commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The time, in the layer's time space.
  func lastChangeTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    let begin = beginTime(ifUncommitted: commitTime)
    return speed > 0 ? begin + activeDuration / speed : begin
  }

  /// Returns whether the animation doesn't change its layer any more, see `CAAnimation.isAtRest(at:)`.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: `true` if it doesn't change the layer from this time on.
  func isAtRest(at time: TimeInterval) -> Bool {
    let elapsedTime = elapsedTime(at: time, ifUncommitted: time)
    if speed == 0 {
      // a paused animation shows once it begins
      return elapsedTime >= 0
    }
    return !isRemovedOnCompletion && isFinished(elapsedTime: elapsedTime)
  }

  /// Whether the animation has ended.
  ///
  /// - Parameter elapsedTime: The time since the animation began.
  /// - Returns: Whether it has ended, `false` when nothing tells when it ends.
  func isFinished(elapsedTime: TimeInterval) -> Bool {
    guard duration > 0, speed > 0 else {
      return false
    }
    // the elapsed time at the end can round to less than the duration
    return elapsedTime >= activeDuration / speed - Constants.timeTolerance
  }

  /// Returns how far the animation is from its first value to its last.
  ///
  /// - Parameter elapsedTime: The time since the animation began.
  /// - Returns: The progress, or `nil` when the animation doesn't change its layer, before it begins or after it ends.
  func progress(elapsedTime: TimeInterval) -> CGFloat? {
    shownTime(elapsedTime: elapsedTime).map { time in
      // as precise as Core Animation, so that a time on a step of a discrete animation shows the same step
      CGFloat(Float(curve.progress(atFraction: Double(Float(time / duration)))))
    }
  }

  /// Returns the time that the animations in a group show.
  ///
  /// - Parameter elapsedTime: The time since the group began.
  /// - Returns: The time since the group's start, or `nil` when the group doesn't change its layer.
  func groupTime(elapsedTime: TimeInterval) -> TimeInterval? {
    guard duration.isFinite else {
      return nil // Core Animation doesn't show the animations of a group that never ends
    }
    return shownTime(elapsedTime: elapsedTime).map { time in
      // the animations that end with the group still show at its end
      min(curve.progress(atFraction: time / duration) * duration, duration - 2 * Constants.timeTolerance)
    }
  }

  private func beginTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    isUncommitted ? commitTime + beginTime : beginTime
  }

  /// The time in the animation's duration that it shows, with its repeats.
  ///
  /// - Parameter elapsedTime: The time since the animation began.
  /// - Returns: The time, or `nil` when the animation doesn't change its layer, before it begins or after it ends.
  private func shownTime(elapsedTime: TimeInterval) -> TimeInterval? {
    guard elapsedTime >= 0 || fillMode == .backwards || fillMode == .both else {
      return nil
    }
    let isFinished = isFinished(elapsedTime: elapsedTime)
    if isFinished, fillMode != .forwards, fillMode != .both {
      return nil
    }

    // the time offset moves what the animation shows, but not when it begins and ends, so it can go on in a next cycle
    //
    // a finished animation stays right before its end, not at the start of a next cycle
    let activeTime = isFinished ? activeDuration - Constants.endOffset : max(elapsedTime, 0) * speed
    let time = activeTime + timeOffset
    guard duration.isFinite else {
      return time // an animation that holds a layer in place
    }
    let cycle = (time / duration).rounded(.down)
    let cycleTime = time - cycle * duration
    let isReversed = autoreverses && abs(cycle.truncatingRemainder(dividingBy: 2)) == 1
    return isReversed ? duration - cycleTime : cycleTime
  }
}

// MARK: - Constants

private enum Constants {

  /// The error of a time that is worked out from other times, too short to be seen.
  static let timeTolerance: TimeInterval = 1e-6

  /// The time from what a finished animation shows to its end.
  static let endOffset: TimeInterval = 1e-9
}
