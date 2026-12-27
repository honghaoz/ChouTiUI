//
//  AnimationTimeline+ScheduleTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/23/26.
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
@_spi(Private) import ComposeUI

import ChouTiTest

@testable import ChouTiUI

class AnimationTimeline_ScheduleTests: XCTestCase {

  private let layer = CALayer()

  /// An animation that takes the given time.
  private func animation(_ duration: TimeInterval) -> AnimationTimeline {
    layer.sequence(.opacity(to: 0).timing(.linear(duration: duration)))
  }

  private func beginTimes(_ timeline: AnimationTimeline) -> [TimeInterval] {
    AnimationTimeline.Schedule(timeline).steps.map(\.beginTime)
  }

  /// The timings of the animations, in the order of the steps.
  private func timings(_ timeline: AnimationTimeline) -> [AnimationTiming.Timing] {
    AnimationTimeline.Schedule(timeline).steps.compactMap { step in
      switch step.action {
      case .change(_, _, let timing):
        return timing
      case .revert,
           .block,
           .loop:
        return nil
      }
    }
  }

  private func expectAssertion(_ message: String, _ work: () -> Void, file: StaticString = #filePath, line: UInt = #line) {
    var messages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      messages.append(message)
    }
    work()
    Assert.resetTestAssertionFailureHandler()
    expect(messages, file: file, line: line) == [message]
  }

  // MARK: - Arrangement

  func test_empty() {
    expect(AnimationTimeline.sequence().duration) == 0
    expect(AnimationTimeline.parallel().duration) == 0
    expect(self.beginTimes(AnimationTimeline.sequence())) == []
  }

  func test_sequence() {
    // given:
    let timeline = AnimationTimeline.sequence(
      animation(1),
      .delay(0.5),
      animation(2),
      .execute {}
    )

    // then: each part begins when the one before it ends
    expect(self.beginTimes(timeline)) == [0, 1.5, 3.5]
    expect(timeline.duration) == 3.5
  }

  func test_closure() {
    // given:
    let isEnabled = false
    let timeline = AnimationTimeline.sequence {
      for index in 1 ... 2 {
        $0.opacity(to: 0).timing(.linear(duration: TimeInterval(index)))
      }
      if isEnabled {
        $0.delay(10)
      }
      $0.parallel {
        $0.opacity(to: 0)
        $0.scale(to: 2).delay(0.5)
      }
      .timing(.linear(duration: 1))
      [animation(1), animation(1)]
    }

    // then:
    expect(self.beginTimes(timeline)) == [0, 1, 3, 3.5, 4.5, 5.5]
  }

  func test_parallel() {
    // given:
    let timeline = AnimationTimeline.sequence(
      .parallel(
        animation(1),
        animation(3).delay(0.5),
        animation(2)
      ),
      animation(1)
    )

    // then: the next part begins when the longest one ends
    expect(self.beginTimes(timeline)) == [0, 0.5, 0, 3.5]
    expect(timeline.duration) == 4.5
  }

  // MARK: - Delay and Offset

  func test_delay() {
    expect(self.beginTimes(animation(1).delay(2))) == [2]
    expect(self.beginTimes(animation(1).delay(2).offset(-1))) == [1]
    expect(self.animation(1).delay(2).duration) == 3
  }

  func test_offset() {
    expect(self.beginTimes(animation(1).offset(2))) == [2]
    expect(self.beginTimes(animation(1).delay(2).offset(-3).offset(1.5))) == [0.5]
    expect(self.animation(1).offset(2).duration) == 3
  }

  func test_offset_negative_overlaps() {
    // given:
    let timeline = AnimationTimeline.sequence(
      animation(2),
      animation(1).offset(-1.5),
      animation(1)
    )

    // then: the third part follows the second one, and the timeline lasts until all of them end
    expect(self.beginTimes(timeline)) == [0, 0.5, 1.5]
    expect(timeline.duration) == 2.5
  }

  func test_offset_negative_longestPartEndsLast() {
    // given:
    let timeline = AnimationTimeline.sequence(
      animation(4),
      animation(1).offset(-3)
    )

    // then:
    expect(timeline.duration) == 4
  }

  func test_offset_negative_stopsAtTheStart() {
    expect(self.beginTimes(animation(1).offset(-1))) == [0]
    expect(self.beginTimes(AnimationTimeline.parallel(animation(1).offset(-1)))) == [0]
    expect(self.beginTimes(AnimationTimeline.sequence(
      animation(1),
      .sequence(animation(1).offset(-1))
    ))) == [0, 1]
  }

  func test_offset_negative_keptByWrappingModifiers() {
    // given:
    func beginTime(_ modify: (AnimationTimeline) -> AnimationTimeline) -> TimeInterval? {
      beginTimes(AnimationTimeline.sequence(
        animation(2),
        modify(animation(1).offset(-1))
      )).dropFirst().first
    }

    // then:
    expect(beginTime { $0.onStart {} }) == 1
    expect(beginTime { $0.onComplete {} }) == 1
    expect(beginTime { $0.autoreversed() }) == 1
    expect(beginTime { $0.timing(.easeIn()) }) == 1
    expect(beginTime { $0.speed(2) }) == 1.5
  }

  func test_delay_ofTiming() {
    // given:
    let timeline = layer.sequence(.opacity(to: 0).timing(.linear(duration: 1, delay: 0.5, speed: 2)))

    // then:
    expect(self.beginTimes(timeline)) == [0.5]
    expect(timeline.duration) == 1
  }

  // MARK: - Timing

  func test_timing_innermostWins() {
    // given:
    let timeline = AnimationTimeline.sequence(
      layer.sequence(.opacity(to: 0)),
      .sequence(
        layer.sequence(.opacity(to: 0)),
        layer.sequence(.opacity(to: 0).timing(.easeOut(duration: 3)))
      )
      .timing(.easeIn(duration: 2))
    )
    .timing(.linear(duration: 1))

    // then:
    expect(self.timings(timeline)) == [
      AnimationTiming.linear(duration: 1).timing,
      AnimationTiming.easeIn(duration: 2).timing,
      AnimationTiming.easeOut(duration: 3).timing,
    ]
  }

  func test_timing_setTwice_innermostWins() {
    // given:
    let timeline = layer.sequence(.opacity(to: 0)).timing(.linear(duration: 2))

    // then: also with other modifiers in between, which keep adding up
    for (timeline, beginTime, duration) in [
      (timeline.timing(.easeIn(duration: 4)), 0, 2),
      (timeline.onComplete {}.timing(.easeIn(duration: 4)), 0, 2),
      (timeline.delay(1).speed(2).timing(.easeIn(duration: 4)).offset(1).speed(2), 0.75, 0.5),
    ] as [(AnimationTimeline, TimeInterval, TimeInterval)] {
      expect(self.timings(timeline)) == [AnimationTiming.linear(duration: duration).timing]
      expect(self.beginTimes(timeline).first) == beginTime
    }
  }

  func test_timing_default() {
    expect(self.timings(layer.sequence(.opacity(to: 0)))) == [AnimationTiming.spring().timing.scaled(by: 1)]
  }

  func test_duration_spring_matchesAnimation() {
    for timing in [AnimationTiming.spring(), .spring(dampingRatio: 0.4, response: 1), .spring(duration: 2)] {
      expect(self.layer.sequence(.opacity(to: 0).timing(timing)).duration) == CABasicAnimation.makeAnimation(timing).duration
    }
  }

  // MARK: - Speed

  func test_speed_multipliesWhenNested() {
    // given:
    let timeline = AnimationTimeline.sequence(
      animation(4),
      animation(4).speed(2),
      .delay(4),
      animation(4).delay(4)
    )
    .speed(2)

    // then:
    expect(self.beginTimes(timeline)) == [0, 2, 7]
    expect(self.timings(timeline).map(\.duration)) == [2, 1, 2]
    expect(timeline.duration) == 9
    expect(self.animation(4).speed(2).speed(2).duration) == 1
  }

  func test_speed_autoreversed() {
    // given:
    let timeline = AnimationTimeline.sequence(
      animation(2),
      .execute {}
    )
    .autoreversed()
    .speed(2)

    // then:
    expect(self.beginTimes(timeline)) == [0, 1, 1]
    expect(AnimationTimeline.Schedule(timeline).steps.map(\.duration)) == [1, 0, 1]
    expect(timeline.duration) == 2
  }

  func test_speed_spring_keepsTheMotion() {
    // given:
    let spring = AnimationTiming.spring(dampingRatio: 0.4, response: 1, initialVelocity: 3).timing
    let animation = CABasicAnimation.makeAnimation(AnimationTiming(timing: spring))

    // when:
    let fastAnimation = CABasicAnimation.makeAnimation(AnimationTiming(timing: spring.scaled(by: 4)))

    // then: it's at the same progress at the same fraction of its duration
    expect(fastAnimation.duration).to(beApproximatelyEqual(to: animation.duration / 4, within: 1e-6))
    for fraction: Float in [0.05, 0.1, 0.2, 0.5, 0.9] {
      expect(AnimationCurve(fastAnimation).progress(atFraction: Double(fraction))).to(beApproximatelyEqual(to: AnimationCurve(animation).progress(atFraction: Double(fraction)), within: 1e-3))
    }
  }

  func test_speed_invalid() {
    for speed in [0, -1, TimeInterval.infinity, .nan] {
      expectAssertion("the speed must be finite and greater than 0") {
        expect(self.animation(1).speed(speed).duration) == 1
      }
    }
  }

  // MARK: - Repeat

  func test_repeated() {
    expect(self.beginTimes(animation(1).delay(0.5).repeated(3))) == [0.5, 2, 3.5]
    expect(self.animation(1).delay(0.5).repeated(3).duration) == 4.5
    expect(self.beginTimes(animation(1).repeated(0))) == []

    // a repeated part doesn't begin at the start
    let timeline = AnimationTimeline.sequence(
      .delay(10),
      animation(1).repeated(2),
      animation(1)
    )
    expect(self.beginTimes(timeline)) == [10, 11, 12]
    expect(timeline.duration) == 13
  }

  func test_repeated_negativeCount() {
    expectAssertion("the count must not be negative") {
      expect(self.beginTimes(animation(1).repeated(-1))) == []
    }
  }

  func test_repeatedForever() throws {
    // given:
    let timeline = AnimationTimeline.sequence(
      animation(1),
      animation(4).repeated().speed(2),
      animation(1)
    )
    let schedule = AnimationTimeline.Schedule(timeline)

    // then: what comes after it isn't laid out
    expect(schedule.duration) == .infinity
    expect(schedule.steps.map(\.beginTime)) == [0, 1]
    switch try schedule.steps.last.unwrap().action {
    case .loop(let pass):
      expect(pass.duration) == 2
    default:
      fail("expected a loop")
    }

    // more modifiers don't change that it never ends
    expect(self.animation(1).repeated().repeated().duration) == .infinity
    expect(self.animation(1).repeated().repeated(2).duration) == .infinity
    expect(self.animation(1).repeated().autoreversed().duration) == .infinity
  }

  func test_repeatedForever_withoutDuration() {
    expectAssertion("a timeline that repeats forever must take some time") {
      expect(AnimationTimeline.execute {}.repeated().duration) == 0
    }
  }

  // MARK: - Autoreverse

  func test_autoreversed() {
    // given:
    let timeline = AnimationTimeline.sequence(
      animation(1),
      .execute {},
      .delay(0.5),
      animation(2),
      .delay(1)
    )
    .autoreversed()
    let schedule = AnimationTimeline.Schedule(timeline)

    // then: the way back mirrors the way forward
    expect(schedule.steps.map(\.beginTime)) == [0, 1, 1.5, 5.5, 8]
    expect(schedule.steps.map(\.duration)) == [1, 0, 2, 2, 1]
    expect(schedule.duration) == 9
  }

  func test_autoreversed_afterOtherSteps() {
    // given:
    let schedule = AnimationTimeline.Schedule(AnimationTimeline.sequence(
      animation(1),
      animation(1).autoreversed().repeated(2)
    ))

    // then: each way back refers to its own way forward
    let revertedIndexes: [Int] = schedule.steps.compactMap { step in
      switch step.action {
      case .revert(let stepIndex, _):
        return stepIndex
      default:
        return nil
      }
    }
    expect(revertedIndexes) == [1, 3]
  }

  // MARK: - Invalid Values

  func test_delayStep_invalid() {
    for duration in [-1, TimeInterval.infinity, .nan] {
      expectAssertion("the duration must be finite and not negative") {
        expect(AnimationTimeline.delay(duration).duration) == 0
      }
    }
  }

  func test_delay_invalid() {
    for delay in [-1, TimeInterval.infinity, .nan] {
      expectAssertion("the delay must be finite and not negative") {
        expect(self.animation(1).delay(delay).duration) == 1
      }
    }
  }

  func test_offset_invalid() {
    for offset in [TimeInterval.infinity, .nan] {
      expectAssertion("the offset must be finite") {
        expect(self.animation(1).offset(offset).duration) == 1
      }
    }
  }

  // MARK: - Layers

  func test_layers_innermostWins() {
    // given:
    let otherLayer = CALayer()
    let timeline = AnimationTimeline.sequence(
      .opacity(to: 0),
      .delay(1),
      otherLayer.sequence(.opacity(to: 0)),
      otherLayer.sequence(.sequence(.opacity(to: 0).autoreversed())),
      .opacity(to: 0).repeated()
    )

    // then:
    func layers(_ timeline: AnimationTimeline) -> [CALayer?] {
      AnimationTimeline.Schedule(timeline).layers.map { $0?.object }
    }
    expect(layers(timeline)) == [nil, otherLayer, otherLayer, nil]
    expect(layers(self.layer.sequence(timeline))) == [layer, otherLayer, otherLayer, layer]
    expect(layers(otherLayer.sequence(self.layer.sequence(timeline)))) == [layer, otherLayer, otherLayer, layer]
  }

  func test_layers_missing_keepsTheLayout() {
    // given:
    let timeline = AnimationTimeline.opacity(to: 0).timing(.linear(duration: 2)).delay(1)

    // then:
    expect(timeline.duration) == 3
    expect(self.beginTimes(self.layer.sequence(timeline))) == [1]
  }

  // MARK: - Abandoned

  func test_isAbandoned() {
    // given:
    var layer: CALayer? = CALayer()
    let timeline = layer!.sequence(.opacity(to: 0)) // swiftlint:disable:this force_unwrapping
    let schedules = [timeline, timeline.autoreversed(), timeline.repeated()].map { AnimationTimeline.Schedule($0) }
    expect(schedules.map(\.isAbandoned)) == [false, false, false]

    // when:
    layer = nil

    // then:
    expect(schedules.map(\.isAbandoned)) == [true, true, true]
    let timelineWithAnotherLayer = AnimationTimeline.sequence(
      timeline,
      animation(1)
    )
    expect(AnimationTimeline.Schedule(timelineWithAnotherLayer).isAbandoned) == false
    expect(AnimationTimeline.Schedule(AnimationTimeline.execute {}).isAbandoned) == false
  }
}
