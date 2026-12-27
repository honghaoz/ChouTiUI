//
//  AnimationTimeline+Schedule.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/24/23.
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

extension AnimationTimeline {

  /// A timeline laid out in time: when each of its changes and blocks happens.
  ///
  /// It depends only on the timeline, not on the layers or the time it plays at.
  struct Schedule {

    /// Something that happens at a time.
    struct Step {

      /// What a step does.
      enum Action {

        /// Animates a change of a layer.
        case change((CALayer) -> [PropertyChange], layer: WeakBox<CALayer>?, timing: AnimationTiming.Timing)

        /// Undoes the changes of an earlier step. The group is the steps that are undone together with it.
        case revert(stepIndex: Int, group: Range<Int>)

        /// Runs a block.
        case block(() -> Void)

        /// Plays a schedule over and over.
        case loop(Schedule)
      }

      /// The time from the start of the schedule to the start of the step.
      var beginTime: TimeInterval

      /// How long the step takes.
      var duration: TimeInterval

      /// What the step does.
      var action: Action
    }

    /// The steps. A step that reverts another one comes after it.
    private(set) var steps: [Step] = []

    /// The time until all steps end.
    private(set) var duration: TimeInterval = 0

    /// The changes that the steps make, and the layers that they animate.
    var changes: [(layer: WeakBox<CALayer>?, propertyChanges: (CALayer) -> [PropertyChange])] {
      steps.flatMap { step -> [(layer: WeakBox<CALayer>?, propertyChanges: (CALayer) -> [PropertyChange])] in
        switch step.action {
        case .change(let propertyChanges, let layer, _):
          return [(layer, propertyChanges)]
        case .loop(let pass):
          return pass.changes
        case .revert,
             .block:
          return []
        }
      }
    }

    /// The layers that the steps animate, with `nil` for an animation without one.
    var layers: [WeakBox<CALayer>?] {
      changes.map(\.layer)
    }

    /// Whether the schedule has layers to animate and all of them are gone.
    var isAbandoned: Bool {
      let layers = layers
      return !layers.isEmpty && layers.allSatisfy { $0?.object == nil }
    }

    /// Lays out a timeline that begins at its offset, on its own or as the only content of another timeline.
    ///
    /// - Parameters:
    ///   - timeline: The timeline.
    ///   - inheritedTiming: The timing of the animations when the timeline doesn't set one.
    ///   - inheritedLayer: The layer of the animations when the timeline doesn't set one.
    init(_ timeline: AnimationTimeline, inheritedTiming: AnimationTiming = .spring(), inheritedLayer: WeakBox<CALayer>? = nil) {
      append(
        Schedule(contentOf: timeline, inheritedTiming: inheritedTiming, inheritedLayer: inheritedLayer),
        at: max(0, timeline.beginOffset)
      )
    }

    /// Lays out a timeline without its offset, which is up to the enclosing timeline.
    ///
    /// - Parameters:
    ///   - timeline: The timeline.
    ///   - inheritedTiming: The timing of the animations when the timeline doesn't set one.
    ///   - inheritedLayer: The layer of the animations when the timeline doesn't set one.
    private init(contentOf timeline: AnimationTimeline, inheritedTiming: AnimationTiming, inheritedLayer: WeakBox<CALayer>?) {
      let defaultTiming = timeline.defaultTiming ?? inheritedTiming
      let defaultLayer = timeline.defaultLayer ?? inheritedLayer

      switch timeline.content {
      case .change(let propertyChanges):
        let timing = defaultTiming.timing.scaled(by: defaultTiming.speed)
        append(
          .change(propertyChanges, layer: defaultLayer, timing: timing),
          at: max(0, defaultTiming.delay),
          duration: timing.duration
        )

      case .delay(let delayDuration):
        duration = delayDuration

      case .block(let block):
        append(.block(block), at: 0, duration: 0)

      case .sequence(let timelines):
        var endTime: TimeInterval = 0
        for timeline in timelines {
          let schedule = Schedule(contentOf: timeline, inheritedTiming: defaultTiming, inheritedLayer: defaultLayer)
          let beginTime = max(0, endTime + timeline.beginOffset)
          append(schedule, at: beginTime)
          endTime = beginTime + schedule.duration
        }

      case .parallel(let timelines):
        for timeline in timelines {
          append(
            Schedule(contentOf: timeline, inheritedTiming: defaultTiming, inheritedLayer: defaultLayer),
            at: max(0, timeline.beginOffset)
          )
        }

      case .repeated(let timeline, let count?):
        let pass = Schedule(timeline, inheritedTiming: defaultTiming, inheritedLayer: defaultLayer)
        for _ in 0 ..< count {
          append(pass, at: duration)
        }

      case .repeated(let timeline, count: nil):
        let pass = Schedule(timeline, inheritedTiming: defaultTiming, inheritedLayer: defaultLayer)
        if pass.duration > 0, pass.duration.isFinite {
          append(.loop(pass), at: 0, duration: .infinity)
        } else {
          ChouTi.assert(pass.duration > 0, "a timeline that repeats forever must take some time")
          append(pass, at: 0)
        }

      case .autoreversed(let timeline):
        append(Schedule(timeline, inheritedTiming: defaultTiming, inheritedLayer: defaultLayer), at: 0)
        appendReversedSteps()
      }

      scale(by: timeline.playbackSpeed)
    }

    /// Adds a step.
    ///
    /// - Parameters:
    ///   - action: What the step does.
    ///   - beginTime: When the step begins.
    ///   - stepDuration: How long the step takes.
    private mutating func append(_ action: Step.Action, at beginTime: TimeInterval, duration stepDuration: TimeInterval) {
      steps.append(Step(beginTime: beginTime, duration: stepDuration, action: action))
      duration = max(duration, beginTime + stepDuration)
    }

    /// Adds the steps of another schedule.
    ///
    /// - Parameters:
    ///   - schedule: The schedule to add.
    ///   - beginTime: When the schedule begins. Nothing is added when it's infinite, after a step that never ends.
    private mutating func append(_ schedule: Schedule, at beginTime: TimeInterval) {
      guard beginTime.isFinite else {
        return
      }

      let indexOffset = steps.count
      for var step in schedule.steps {
        step.beginTime += beginTime
        switch step.action {
        case .revert(let stepIndex, let group):
          let group = (group.lowerBound + indexOffset) ..< (group.upperBound + indexOffset)
          step.action = .revert(stepIndex: stepIndex + indexOffset, group: group)
        case .change,
             .block,
             .loop:
          break
        }
        steps.append(step)
      }
      duration = max(duration, beginTime + schedule.duration)
    }

    /// Adds steps that revert the current ones, mirrored in time around the end of the schedule.
    private mutating func appendReversedSteps() {
      let turnTime = duration
      guard turnTime.isFinite else {
        return
      }

      let group = steps.indices
      // the last one to begin is undone first
      let reversedSteps = steps.enumerated().sorted {
        (Playback.rounded($0.element.beginTime), $0.offset) > (Playback.rounded($1.element.beginTime), $1.offset)
      }
      for (index, step) in reversedSteps {
        let beginTime = turnTime + (turnTime - step.beginTime - step.duration)
        switch step.action {
        case .change,
             .revert:
          append(.revert(stepIndex: index, group: group), at: beginTime, duration: step.duration)
        case .block,
             .loop:
          break
        }
      }
      duration = turnTime * 2
    }

    /// Plays the schedule faster or slower.
    ///
    /// - Parameter speed: The speed.
    private mutating func scale(by speed: Double) {
      guard speed != 1 else {
        return
      }

      duration /= speed
      steps = steps.map { step in
        var step = step
        step.beginTime /= speed
        step.duration /= speed
        switch step.action {
        case .change(let propertyChanges, let layer, let timing):
          step.action = .change(propertyChanges, layer: layer, timing: timing.scaled(by: speed))
        case .loop(var pass):
          pass.scale(by: speed)
          step.action = .loop(pass)
        case .revert,
             .block:
          break
        }
        return step
      }
    }
  }
}

extension AnimationTiming.Timing {

  /// Makes a timing that runs the same motion faster or slower, with the duration of the animation that ComposeUI makes for
  /// it. The duration of a spring's own timing is the settling duration, which is longer.
  ///
  /// It changes the timing itself instead of the animation's speed, so that Core Animation doesn't scale the frame rate.
  ///
  /// - Parameter speed: The speed.
  /// - Returns: The timing.
  func scaled(by speed: Double) -> AnimationTiming.Timing {
    switch self {
    case .spring(let spring, let duration):
      return .spring(
        SpringDescriptor(
          initialVelocity: spring.initialVelocity * speed,
          mass: spring.mass,
          stiffness: spring.stiffness * speed * speed,
          damping: spring.damping * speed
        ),
        duration: max(0, duration ?? spring.perceptualDuration()) / speed
      )
    case .timingFunction(let duration, let timingFunction):
      return .timingFunction(max(0, duration) / speed, timingFunction)
    }
  }
}
