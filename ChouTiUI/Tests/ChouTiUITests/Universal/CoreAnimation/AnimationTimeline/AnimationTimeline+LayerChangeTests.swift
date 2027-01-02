//
//  AnimationTimeline+LayerChangeTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/27/26.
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

class AnimationTimeline_LayerChangeTests: XCTestCase {

  private let layer = CALayer()

  /// Makes a change that begins at 10.
  private func makeChange(_ effect: AnimationTimeline.LayerChange.Effect, keyPath: String = "position", duration: TimeInterval = 4) -> AnimationTimeline.LayerChange {
    let timing = AnimationTiming.Timing.timingFunction(duration, CAMediaTimingFunction(name: .linear))
    let change = AnimationTimeline.LayerChange(playbackID: AnimationTimeline.PlaybackID(), keyPath: keyPath, effect: effect, timing: timing, beginTime: 10)
    change.animations = [("key", CABasicAnimation.makeAnimation(AnimationTiming(timing: timing)))]
    return change
  }

  func test_isRunning() {
    // given:
    let change = makeChange(.value(from: 0.0, to: 1.0))

    // then: it doesn't run any more when it ends, whatever the rounding error
    expect([9, 10, 13, 14 - 1e-9, 14, 15].map { change.isRunning(at: $0) }) == [false, true, true, false, false, false]
    expect([9, 10, 13, 14 - 1e-9, 14, 15].map { change.hasEnded(at: $0) }) == [false, false, false, true, true, true]
  }

  func test_end_atItsBegin() {
    // given:
    let change = makeChange(.value(from: 0.0, to: 1.0))

    // when:
    change.end(at: 10)

    // then:
    expect(change.isHidden) == true
  }

  func test_end_value() {
    for (value, expectedEnd) in [(0.25, 0.25), (nil, 1)] as [(Double?, Double)] {
      // given:
      let change = makeChange(.value(from: 0.0, to: 1.0), keyPath: "opacity")

      // when:
      change.end(at: 11, showing: value)

      // then: it's as fast as before, and its animations still cover the property
      expect(change.isHidden) == false
      expect(change.shownTiming.duration) == 1
      expect(change.endTime) == 11
      expect(change.coveredTime) == 14
      switch change.effect {
      case .value(let from, let to):
        expect(from as? Double) == 0
        expect(to as? Double) == expectedEnd
      case .move:
        fail("expected a value")
      }
    }
  }

  func test_timelineChanges() {
    // then: a layer keeps its own, and never uses a key twice
    expect(self.layer.timelineChanges) === layer.timelineChanges
    expect(self.layer.timelineChanges.makeKey()) != layer.timelineChanges.makeKey()
  }
}
