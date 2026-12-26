//
//  AnimationTimelinePlayback.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/30/23.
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

import ChouTi
import ComposeUI

/// A playing `AnimationTimeline`. Use it on the main thread.
public final class AnimationTimelinePlayback {

  /// A block to run at a time.
  private struct Event {

    let time: TimeInterval
    let block: () -> Void
  }

  /// Whether the timeline is playing. It's `false` after the timeline ends or stops.
  public private(set) var isPlaying = false

  /// The media time of the start.
  private let startTime: TimeInterval

  private let animator: LayerChangeAnimator

  /// The blocks still to run, in order. The other times are, like theirs, in seconds since the start.
  private var events: [Event] = []

  /// The timer for the first event. It keeps the playback alive.
  private var timer: DelayTaskType?

  private var elapsedTime: TimeInterval {
    CACurrentMediaTime() - startTime
  }

  init() {
    startTime = CACurrentMediaTime()
    animator = LayerChangeAnimator(startTime: startTime)
  }

  /// Plays a schedule. Its blocks at the start run before the method returns.
  ///
  /// - Parameter schedule: The schedule.
  func start(_ schedule: AnimationTimelineSchedule) {
    assertOnMainThread()
    isPlaying = true
    animator.takeOver(schedule.changes.flatMap { layer, propertyChanges in
      layer?.object.map { layer in propertyChanges(layer).map { (layer, $0) } } ?? []
    })
    add(schedule, at: 0)
    runDueEvents()
  }

  /// Stops the timeline. The layers stay as they look now, and the remaining blocks don't run.
  public func stop() {
    assertOnMainThread()
    guard isPlaying else {
      return
    }
    end()
    animator.stop()
  }

  // MARK: - Private

  private func end() {
    isPlaying = false
    timer?.cancel()
    timer = nil
    events = []
  }

  /// Adds the animations and the blocks of a schedule.
  ///
  /// - Parameters:
  ///   - schedule: The schedule.
  ///   - offset: When the schedule begins.
  ///   - isLoopPass: Whether it's a pass of a loop, whose blocks stop running when all of its layers are gone.
  private func add(_ schedule: AnimationTimelineSchedule, at offset: TimeInterval, isLoopPass: Bool = false) {
    // the changes back to where each step started
    var reversals: [Int: (layer: CALayer, changes: [LayerPropertyChange])] = [:]

    func animate(_ changes: [LayerPropertyChange], on layer: CALayer, timing: AnimationTiming.Timing, at beginTime: TimeInterval, stepIndex: Int) {
      let reversedChanges = changes.compactMap { animator.animate($0, on: layer, timing: timing, at: beginTime) }
      reversals[stepIndex] = (layer, reversedChanges)
    }

    // a step's change starts from where the ones before it end, so they're added in the order they begin. The times are in
    // whole nanoseconds, since a rounding error can make equal ones differ
    let orderedSteps = schedule.steps.enumerated()
      .map { (index: $0.offset, step: $0.element, beginTime: ((offset + $0.element.beginTime) * 1e9).rounded() / 1e9) }
      .sorted { ($0.beginTime, $0.index) < ($1.beginTime, $1.index) }
    for (index, step, beginTime) in orderedSteps {
      switch step.action {
      case .change(let propertyChanges, let layer, let timing):
        if let layer = layer?.object {
          animate(propertyChanges(layer), on: layer, timing: timing, at: beginTime, stepIndex: index)
        }
      case .revert(let stepIndex, let timing):
        if let reversal = reversals[stepIndex] {
          animate(reversal.changes, on: reversal.layer, timing: timing, at: beginTime, stepIndex: index)
        }
      case .block(let block):
        addEvent(at: beginTime) {
          if !isLoopPass || !schedule.isAbandoned {
            block()
          }
        }
      case .loop(let pass):
        loop(pass, at: beginTime)
      }
    }

    if schedule.duration.isFinite {
      // keeps the timeline playing until its last animation ends
      addEvent(at: offset + schedule.duration) {}
    }
  }

  /// Adds the passes of a schedule that repeats forever, a bit ahead of time so that the main thread can be late.
  private func loop(_ pass: AnimationTimelineSchedule, at beginTime: TimeInterval) {
    guard !pass.isAbandoned else {
      return
    }

    var beginTime = beginTime
    // reading the time again for each pass may never end, when adding a pass takes longer than playing it
    let endTime = elapsedTime + Constants.loopLookahead
    while beginTime <= endTime {
      add(pass, at: beginTime, isLoopPass: true)
      beginTime += max(pass.duration, Constants.shortestPassDuration)
    }
    addEvent(at: beginTime - Constants.loopLookahead) {
      // the app can come back from the background long after the next pass was due
      self.loop(pass, at: max(beginTime, self.elapsedTime))
    }
  }

  /// Adds an event after the ones at the same time.
  private func addEvent(at time: TimeInterval, _ block: @escaping () -> Void) {
    let index = events.firstIndex { $0.time > time } ?? events.endIndex
    events.insert(Event(time: time, block: block), at: index)
  }

  /// Runs the next blocks if their time has come, and waits for the ones after them.
  private func runDueEvents() {
    // only the blocks of one time run at once, so that slow ones in a loop leave the main thread time for other work
    if let dueTime = events.first?.time, dueTime <= elapsedTime {
      while let event = events.first, event.time == dueTime {
        events.removeFirst()
        event.block()
      }
    }

    guard isPlaying else {
      return
    }
    guard let nextEvent = events.first else {
      end()
      return
    }
    timer = ChouTi.delay(max(nextEvent.time - elapsedTime, Constants.shortestWait), leeway: .zero) {
      self.runDueEvents()
    }
  }

  // MARK: - Constants

  private enum Constants {

    /// How long before a pass begins its animations are added.
    static let loopLookahead: TimeInterval = 1

    /// The least time between the passes of a loop, so that adding them takes less time than playing them.
    static let shortestPassDuration: TimeInterval = 1 / 120

    /// The least time to wait for the next block. Without a wait, a block that's already due would run right away.
    static let shortestWait: TimeInterval = 0.001
  }
}
