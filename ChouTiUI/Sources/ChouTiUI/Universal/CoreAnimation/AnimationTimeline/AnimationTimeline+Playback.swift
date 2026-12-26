//
//  AnimationTimeline+Playback.swift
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

public extension AnimationTimeline {

  /// A playing timeline. Use it on the main thread.
  ///
  /// The animations are added ahead of time, so they stay on time when the main thread is busy. The blocks run in turns of the
  /// main thread, in the order of their times. In each turn the animations come first, so slow blocks can't delay them.
  final class Playback {

    /// A block to run at a time.
    private struct Event {

      /// When the block runs.
      let time: TimeInterval

      /// The index of the block's step in the timeline, or of its loop. It orders the blocks of one time.
      let order: Int

      /// The loop that the block is in.
      let loop: Loop?

      let block: () -> Void
    }

    /// A part of the timeline that repeats forever.
    private final class Loop {

      /// What the loop repeats.
      let pass: Schedule

      /// The index of the loop's step in the timeline.
      let order: Int

      /// When the first pass without animations begins.
      var nextPassTime: TimeInterval

      /// When the passes begin that have animations, but whose blocks aren't in the events yet.
      var passTimes: [TimeInterval] = []

      /// The number of the loop's blocks in the events. They're all from one pass, so that slow blocks don't pile up.
      var eventCount = 0

      /// The time from one pass to the next.
      var passDuration: TimeInterval {
        max(pass.duration, Constants.shortestPassDuration)
      }

      init(pass: Schedule, order: Int, beginTime: TimeInterval) {
        self.pass = pass
        self.order = order
        self.nextPassTime = beginTime
      }
    }

    /// Whether the timeline is playing. It's `false` after the timeline ends or stops.
    public private(set) var isPlaying = false

    /// The media time of the start.
    private let startTime: TimeInterval

    private let animator: LayerAnimator

    /// The blocks still to run, in order. The other times are, like theirs, in seconds since the start.
    private var events: [Event] = []

    private var loops: [Loop] = []

    /// When the last animation or delay ends, not counting the loops.
    private var endTime: TimeInterval = 0

    /// The timer for the next turn. It keeps the playback alive.
    private var timer: DelayTaskType?

    private var elapsedTime: TimeInterval {
      CACurrentMediaTime() - startTime
    }

    init() {
      startTime = CACurrentMediaTime()
      animator = LayerAnimator(startTime: startTime)
    }

    /// Plays a schedule. Its blocks at the start run before the method returns.
    ///
    /// - Parameter schedule: The schedule.
    func start(_ schedule: Schedule) {
      assertOnMainThread()
      isPlaying = true
      animator.takeOver(schedule.changes.flatMap { layer, propertyChanges in
        layer?.object.map { layer in propertyChanges(layer).map { (layer, $0) } } ?? []
      })
      // a loop makes the duration infinite, but the steps next to it still end
      let stepEndTimes = schedule.steps.map { $0.beginTime + $0.duration }.filter(\.isFinite)
      endTime = Self.rounded(schedule.duration.isFinite ? schedule.duration : stepEndTimes.max() ?? 0)
      addAnimations(of: schedule, at: 0)
      addBlocks(of: schedule, at: 0)
      runTurn(isFirst: true)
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
      loops = []
    }

    /// Adds the animations of a schedule, and starts its loops.
    ///
    /// - Parameters:
    ///   - schedule: The schedule.
    ///   - offset: When the schedule begins.
    private func addAnimations(of schedule: Schedule, at offset: TimeInterval) {
      // the changes back to where each step started
      var reversals: [Int: (layer: CALayer, changes: [PropertyChange])] = [:]

      func animate(_ changes: [PropertyChange], on layer: CALayer, timing: AnimationTiming.Timing, at beginTime: TimeInterval, stepIndex: Int) {
        let reversedChanges = changes.compactMap { animator.animate($0, on: layer, timing: timing, at: beginTime) }
        reversals[stepIndex] = (layer, reversedChanges)
      }

      // a step's change starts from where the ones before it end, so they're added in the order they begin
      let orderedSteps = schedule.steps.enumerated()
        .map { (index: $0.offset, step: $0.element, beginTime: Self.rounded(offset + $0.element.beginTime)) }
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
        case .loop(let pass):
          guard !pass.isAbandoned else {
            break
          }
          // the exact time, so that the times of the passes round like equal ones outside of the loop
          let loop = Loop(pass: pass, order: index, beginTime: offset + step.beginTime)
          loops.append(loop)
          addPasses(of: loop)
        case .block:
          break
        }
      }
    }

    /// Adds the blocks of a schedule to the events.
    ///
    /// - Parameters:
    ///   - schedule: The schedule.
    ///   - offset: When the schedule begins.
    ///   - loop: The loop that the schedule is a pass of.
    private func addBlocks(of schedule: Schedule, at offset: TimeInterval, loop: Loop? = nil) {
      for (index, step) in schedule.steps.enumerated() {
        guard case .block(let block) = step.action else {
          continue
        }
        let event = Event(time: Self.rounded(offset + step.beginTime), order: loop?.order ?? index, loop: loop, block: block)
        let previousIndex = events.lastIndex { ($0.time, $0.order) <= (event.time, event.order) }
        events.insert(event, at: previousIndex.map { $0 + 1 } ?? 0)
        loop?.eventCount += 1
      }
    }

    /// Adds the next passes of a loop, a bit ahead of time so that the main thread can be late.
    private func addPasses(of loop: Loop) {
      // reading the time again for each pass may never end, when adding a pass takes longer than playing it
      let lastPassTime = elapsedTime + Constants.loopLookahead
      while loop.nextPassTime <= lastPassTime {
        addAnimations(of: loop.pass, at: loop.nextPassTime)
        loop.passTimes.append(loop.nextPassTime)
        loop.nextPassTime += loop.passDuration
      }
      addBlocksOfNextPass(of: loop)
    }

    /// Adds the blocks of a loop's next pass, after the ones of the last pass ran.
    private func addBlocksOfNextPass(of loop: Loop) {
      guard loop.eventCount == 0 else {
        return
      }
      // blocks that take longer than the passes would get later and later, so they skip the passes that ended a while ago
      let oldestEndTime = elapsedTime - Constants.longestPassDelay
      loop.passTimes.removeAll { $0 + loop.passDuration < oldestEndTime }
      if !loop.passTimes.isEmpty {
        addBlocks(of: loop.pass, at: loop.passTimes.removeFirst(), loop: loop)
      }
    }

    /// Adds the passes and runs the blocks whose time has come, and waits for the next ones.
    ///
    /// - Parameter isFirst: Whether it's the turn that starts the timeline. It runs all blocks at the start, and no later ones.
    private func runTurn(isFirst: Bool = false) {
      let turnEndTime = elapsedTime + Constants.longestTurn

      for loop in loops where loop.nextPassTime <= elapsedTime + Constants.loopLookahead {
        if loop.pass.isAbandoned {
          loops.removeAll { $0 === loop }
          events.removeAll { $0.loop === loop }
        } else {
          // the app can come back from the background long after the next pass was due
          loop.nextPassTime = max(loop.nextPassTime, elapsedTime)
          addPasses(of: loop)
        }
      }

      while let event = events.first, event.time <= (isFirst ? 0 : elapsedTime) {
        events.removeFirst()
        if let loop = event.loop {
          guard !loop.pass.isAbandoned else {
            continue
          }
          loop.eventCount -= 1
          addBlocksOfNextPass(of: loop)
        }
        event.block()

        // leaves the main thread time for other work
        if !isFirst, elapsedTime >= turnEndTime {
          break
        }
      }

      guard isPlaying else {
        return
      }
      let nextTimes = [events.first?.time].compactMap { $0 } + loops.map { $0.nextPassTime - Constants.loopLookahead }
      let nextTime = nextTimes.min() ?? endTime
      if nextTimes.isEmpty, nextTime <= elapsedTime {
        end()
        return
      }
      timer = ChouTi.delay(max(nextTime - elapsedTime, Constants.shortestWait), leeway: .zero) {
        self.runTurn()
      }
    }

    /// Rounds a time to whole nanoseconds, since a rounding error can make equal times differ.
    private static func rounded(_ time: TimeInterval) -> TimeInterval {
      (time * 1e9).rounded() / 1e9
    }

    // MARK: - Constants

    private enum Constants {

      /// How long before a pass begins its animations are added.
      static let loopLookahead: TimeInterval = 1

      /// How long after a pass ends its blocks can still begin to run.
      static let longestPassDelay: TimeInterval = 1

      /// The least time between the passes of a loop, so that adding them takes less time than playing them.
      static let shortestPassDuration: TimeInterval = 1 / 120

      /// How long blocks run before the main thread gets a turn, about a frame. A slow block can take longer.
      static let longestTurn: TimeInterval = 1 / 120

      /// The least time to wait for the next turn. Without a wait, it would begin right away when a block is already due.
      static let shortestWait: TimeInterval = 0.001
    }
  }
}
