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
    let change = AnimationTimeline.LayerChange(playbackID: UUID(), keyPath: keyPath, effect: effect, isJump: false, timing: timing, beginTime: 10)
    change.animations = [("key", CABasicAnimation.makeAnimation(AnimationTiming(timing: timing)))]
    return change
  }

  private func makeMove(by distance: CGFloat = 100, duration: TimeInterval = 4) -> AnimationTimeline.LayerChange {
    makeChange(.move(.position, by: CGVector(dx: distance, dy: 0), isToFixedValue: true), duration: duration)
  }

  func test_remainingDistance() {
    // given:
    let move = makeMove()

    // then:
    expect([0, 10, 11, 13, 14, 20].map { move.remainingDistance(at: $0).dx }) == [100, 100, 75, 25, 0, 0]
    expect(self.makeMove(duration: 0).remainingDistance(at: 9).dx) == 100
    expect(self.makeMove(duration: 0).remainingDistance(at: 10).dx) == 0
    expect(self.makeChange(.value(from: 0, to: 1), keyPath: "opacity").remainingDistance(at: 11)) == .zero
  }

  func test_isRunning() {
    // given:
    let move = makeMove()

    // then: it doesn't run any more when it ends, whatever the rounding error
    expect([9, 10, 13, 14 - 1e-9, 14, 15].map { move.isRunning(at: $0) }) == [false, true, true, false, false, false]
    expect([9, 10, 13, 14 - 1e-9, 14, 15].map { move.hasEnded(at: $0) }) == [false, false, false, true, true, true]
  }

  func test_end_move() {
    // given:
    let move = makeMove()

    // when:
    move.end(at: 11)

    // then: it only moves by what it showed, and as fast as before
    expect(move.isHidden) == false
    expect(move.endTime) == 11
    expect(move.coveredTime) == 11
    expect(move.shownTiming.duration) == 1
    expect([10, 10.5, 11, 13].map { move.remainingDistance(at: $0).dx }) == [25, 12.5, 0, 0]
  }

  func test_end_move_atItsBegin() {
    // given:
    let move = makeMove()

    // when:
    move.end(at: 10)

    // then:
    expect(move.isHidden) == true
    expect(move.remainingDistance(at: 9)) == .zero
  }

  func test_makeMove_waitingForAMoveThatEndsEarly_endsWithIt() {
    // given:
    let move = makeMove()
    move.end(at: 11)

    // when:
    let rest = move.makeMove(.position, by: CGVector(dx: 5, dy: 0), isToFixedValue: false, at: 9)

    // then:
    expect(rest.beginTime) == 10
    expect(rest.endTime) == 11
  }

  func test_end_value() {
    for (value, expectedEnd) in [(0.25, 0.25), (nil, 1)] as [(Double?, Double)] {
      // given:
      let change = makeChange(.value(from: 0.0, to: 1.0), keyPath: "opacity")

      // when:
      change.end(at: 11, showing: value)

      // then: its animations still cover the property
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

  func test_makeMove_endsWithTheMove() {
    // given:
    let move = makeMove()

    // when: the move waits, or runs
    for (time, beginTime, duration) in [(5, 10, 4), (10, 10, 4), (11, 11, 3)] as [(TimeInterval, TimeInterval, TimeInterval)] {
      let rest = move.makeMove(.position, by: CGVector(dx: 5, dy: 0), isToFixedValue: true, at: time)

      // then:
      expect(rest.playbackID) == move.playbackID
      expect(rest.beginTime) == beginTime
      expect(rest.timing.duration).to(beApproximatelyEqual(to: duration, within: 1e-9))
      expect(rest.endTime).to(beApproximatelyEqual(to: 14, within: 1e-9))
    }
  }

  func test_keyPath_changesSameProperty() {
    expect("transform.scale".changesSameProperty(as: "transform.scale")) == true
    expect("transform.scale".changesSameProperty(as: "transform")) == true
    expect("transform".changesSameProperty(as: "transform.scale")) == true
    expect("transform.scale".changesSameProperty(as: "transform.rotation.z")) == false
    expect("position".changesSameProperty(as: "positionX")) == false
  }

  func test_insert() {
    // given:
    let changes = layer.timelineChanges
    let moves = (0 ..< 4).map { _ in makeMove() }
    changes.changes = [moves[0], moves[1]]

    // when: one comes after a change, and one after a change that's gone
    changes.insert(moves[2], after: moves[0])
    changes.insert(moves[3], after: makeMove())

    // then:
    expect(changes.changes.map { change in moves.firstIndex { $0 === change } }) == [0, 2, 1, 3]
  }

  func test_timelineChanges() {
    // then: a layer keeps its own, and never uses a key twice
    expect(self.layer.timelineChanges) === layer.timelineChanges
    expect(self.layer.timelineChanges.makeKey()) != layer.timelineChanges.makeKey()
  }
}
