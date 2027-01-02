//
//  AnimationTimelineTests.swift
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

/// Tests what the layers show while a timeline plays, by sampling Core Animation at chosen times.
class AnimationTimelineTests: XCTestCase {

  private var window: TestWindow!
  private var layer: CALayer!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    // the layer's time only moves when a test sets it
    layer.speed = 0
    layer.timeOffset = Constants.startTime
    window.layer.addSublayer(layer)
    CATransaction.flush()
  }

  override func tearDown() {
    layer = nil
    window = nil
    super.tearDown()
  }

  /// Reads what the layer shows at times since the timeline began.
  ///
  /// Core Animation still shows an animation at its exact end time, so a jump shows right after its time.
  private func shown<T>(_ value: (CALayer) -> T, at times: TimeInterval...) throws -> [T] {
    try times.map { time in
      layer.timeOffset = Constants.startTime + time
      CATransaction.flush()
      return try value(layer.presentation().unwrap())
    }
  }

  private func expectShown(_ value: @escaping (CALayer) -> CGFloat, _ expected: KeyValuePairs<TimeInterval, CGFloat>, file: StaticString = #filePath, line: UInt = #line) throws {
    for (time, expectedValue) in expected {
      let shownValue = try shown(value, at: time)[0]
      if abs(shownValue - expectedValue) > 0.01 {
        fail("expected \(expectedValue) at \(time), got \(shownValue)", file: file, line: line)
      }
    }
  }

  /// Expects the turns that the layer shows at times, apart from full ones.
  private func expectTurned(_ expected: KeyValuePairs<TimeInterval, CGFloat>, file: StaticString = #filePath, line: UInt = #line) throws {
    for (time, turns) in expected {
      let angle = try shown(value("transform.rotation.z"), at: time)[0]
      expect((angle / (2 * .pi) - turns).remainder(dividingBy: 1), "at \(time)", file: file, line: line).to(beApproximatelyEqual(to: 0, within: 0.002))
    }
  }

  /// Reads the opacity that Core Animation draws, which is limited to 0 to 1, unlike the one of `presentation()`.
  private func drawnOpacity(_ layer: CALayer) -> CGFloat {
    min(max(CGFloat(layer.opacity), 0), 1)
  }

  /// Reads a number at a key path.
  private func value(_ keyPath: String) -> (CALayer) -> CGFloat {
    { $0.value(forKeyPath: keyPath) as? CGFloat ?? .nan }
  }

  /// Adds a position animation that isn't a timeline's and is at its middle.
  private func addPositionAnimation(from: CGPoint, to: CGPoint, isAdditive: Bool) {
    let animation = CABasicAnimation(keyPath: "position")
    animation.fromValue = from
    animation.toValue = to
    animation.isAdditive = isAdditive
    animation.duration = 4
    animation.beginTime = Constants.startTime - 2
    layer.add(animation, forKey: "position-\(isAdditive)")
  }

  // MARK: - Geometry

  func test_move_sequence() throws {
    // when:
    AnimationTimeline.sequence(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0))),
      .delay(1),
      layer.sequence(.move(by: CGVector(dx: -40, dy: 0)))
    )
    .timing(.linear(duration: 1))
    .play()

    // then:
    expect(self.layer.position.x) == 110
    try expectShown({ $0.position.x }, [0: 50, 0.5: 100, 1: 150, 1.5: 150, 2: 150, 2.5: 130, 2.999: 110.04, 3: 110, 4: 110])
  }

  func test_position_explicitFrom_startsWhenItBegins() throws {
    // when:
    layer.sequence(.move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50)).timing(.linear(duration: 1))).delay(1).play()

    // then: the layer stays until then
    try expectShown({ $0.position.x }, [0: 50, 0.999: 50, 1.001: 200.1, 1.5: 250, 2: 300])
  }

  func test_position_withoutDuration_jumpsWhenItBegins() throws {
    // when:
    layer.sequence(.move(to: CGPoint(x: 300, y: 50)).timing(.linear(duration: 0))).delay(1).play()

    // then:
    try expectShown({ $0.position.x }, [0: 50, 0.999: 50, 1.001: 300, 2: 300])
  }

  func test_move_overlapping_blends() throws {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 2))),
      layer.sequence(.move(by: CGVector(dx: 0, dy: 100)).timing(.linear(duration: 1))).delay(1)
    )
    .play()

    // then:
    expect(self.layer.position) == CGPoint(x: 150, y: 150)
    try expectShown({ $0.position.x }, [0: 50, 1: 100, 2: 150])
    try expectShown({ $0.position.y }, [0: 50, 1: 50, 1.5: 100, 2: 150])
  }

  func test_move_notAdditive_replacesRunningMoves() throws {
    // given: a move at its middle, and an additive one with 20 left
    layer.position = CGPoint(x: 150, y: 50)
    addPositionAnimation(from: CGPoint(x: 50, y: 50), to: CGPoint(x: 150, y: 50), isAdditive: false)
    addPositionAnimation(from: CGPoint(x: 0, y: -40), to: .zero, isAdditive: true)
    try expect(self.shown(\.position, at: 0)[0]) == CGPoint(x: 100, y: 30)

    // when:
    layer.play(.move(by: CGVector(dx: 0, dy: 100)).additive(false).timing(.linear(duration: 1)))

    // then: it starts from what the layer shows, and the earlier moves don't come back when it ends
    expect(self.layer.animationKeys()?.count) == 1
    expect(self.layer.position) == CGPoint(x: 100, y: 130)
    try expectShown({ $0.position.x }, [0: 100, 0.5: 100, 1: 100, 3: 100])
    try expectShown({ $0.position.y }, [0: 30, 0.5: 80, 1: 130, 3: 130])
  }

  func test_move_notAdditive_replacesEarlierMovesOfTheTimeline() throws {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4))),
      layer.sequence(.move(by: CGVector(dx: 0, dy: 100)).additive(false).timing(.linear(duration: 1))).delay(1)
    )
    .play()

    // then: the first move stops where the second one begins
    expect(self.layer.position) == CGPoint(x: 75, y: 150)
    try expectShown({ $0.position.x }, [0: 50, 0.5: 62.5, 0.999: 74.98, 1.001: 75, 2: 75, 3: 75, 5: 75])
    try expectShown({ $0.position.y }, [0: 50, 0.999: 50, 1.5: 100, 2: 150, 3: 150, 5: 150])
  }

  func test_move_notAdditive_laterAdditiveMovesReplaceIt() throws {
    // when: additive moves begin while the second move runs, and while it covers the rest of the first one
    AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4))),
      layer.sequence(.move(by: CGVector(dx: 0, dy: 100)).additive(false).timing(.linear(duration: 1))).delay(1),
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 1))).delay(1.5),
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 2))).delay(3)
    )
    .play()

    // then: each move starts from what the layer shows, and the ones before don't go on
    expect(self.layer.position) == CGPoint(x: 275, y: 100)
    try expectShown({ $0.position.x }, [0: 50, 0.5: 62.5, 1.25: 75, 1.5: 75, 2: 125, 2.5: 175, 2.9: 175, 3.5: 200, 4.5: 250, 5: 275, 6: 275])
    try expectShown({ $0.position.y }, [0: 50, 0.5: 50, 1.5: 100, 2: 100, 3.5: 100, 5: 100])
  }

  func test_move_notAdditive_replacesMoveThatBeginsWithIt() throws {
    // when:
    layer.parallel(
      .move(by: CGVector(dx: 100, dy: 0)).timing(.spring(dampingRatio: 0.3, response: 1)),
      .move(by: CGVector(dx: 0, dy: 100)).additive(false).timing(.linear(duration: 1))
    )
    .delay(1)
    .play()

    // then: only the second one moves
    try expectShown({ $0.position.x }, [0: 50, 0.999: 50, 1.001: 50, 1.5: 50, 3: 50])
    try expectShown({ $0.position.y }, [0: 50, 0.999: 50, 1.5: 100, 2: 150, 3: 150])
  }

  func test_move_notAdditive_twice() throws {
    // when: the second one begins while the first one runs
    AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).additive(false).timing(.linear(duration: 4))),
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).additive(false).timing(.linear(duration: 1))).delay(2)
    )
    .play()

    // then:
    expect(self.layer.position.x) == 200
    try expectShown({ $0.position.x }, [0: 50, 1: 75, 1.999: 99.98, 2.001: 100.1, 2.5: 150, 3: 200, 3.5: 200, 5: 200])
  }

  func test_move_notAdditive_afterAdditiveMove_replacesAnotherPlayback() throws {
    // given:
    layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 2)))
    _ = try shown(\.position, at: 1)

    // when:
    layer.play(
      .sequence(
        .move(to: CGPoint(x: 200, y: 50)),
        .move(to: CGPoint(x: 0, y: 50)).additive(false)
      )
      .timing(.linear(duration: 1))
    )

    // then: the first move starts from where the other playback stops
    try expectShown({ $0.position.x }, [1: 100, 1.5: 150, 2: 200, 2.5: 100, 3: 0, 4: 0])
  }

  func test_move_notAdditive_sequence() throws {
    // when:
    layer.play {
      for _ in 0 ..< 4 {
        $0.move(by: CGVector(dx: 10, dy: 0)).additive(false).timing(.linear(duration: 1))
      }
    }

    // then: each move needs one animation
    expect(self.layer.position.x) == 90
    expect(self.layer.animationKeys()?.count) == 4
    try expectShown({ $0.position.x }, [0: 50, 0.5: 55, 1.5: 65, 2.5: 75, 3.5: 85, 5: 90])
  }

  func test_move_notAdditive_sequenceWithDelays() throws {
    // when:
    layer.play {
      for _ in 0 ..< 20 {
        $0.move(by: CGVector(dx: 10, dy: 0)).additive(false).timing(.linear(duration: 1)).delay(1)
      }
    }

    // then: each move needs an animation, and one that holds the layer until it begins
    expect(self.layer.position.x) == 250
    expect(self.layer.animationKeys()?.count) == 40
    try expectShown({ $0.position.x }, [0: 50, 0.5: 50, 1.5: 55, 2.5: 60, 3.5: 65, 38.5: 240, 39.5: 245, 41: 250])
  }

  func test_move_duringNotAdditiveMoveOfAnotherPlayback_replacesIt() throws {
    // given: a move that replaces a longer one, which would still run
    layer.parallel(
      .move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)),
      .move(by: CGVector(dx: 0, dy: 100)).additive(false).timing(.linear(duration: 2)).delay(1)
    )
    .play()
    _ = try shown(\.position, at: 2)

    // when:
    layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 2)))

    // then: it starts from what the layer shows, and the other move doesn't go on
    expect(self.layer.position) == CGPoint(x: 175, y: 100)
    try expectShown({ $0.position.x }, [2: 75, 3: 125, 4: 175, 5: 175])
    try expectShown({ $0.position.y }, [2: 100, 3: 100, 5: 100])
  }

  func test_position_explicitFrom_afterNotAdditiveMove() throws {
    // when:
    layer.play(
      .delay(1),
      .move(by: CGVector(dx: 10, dy: 0)).additive(false).timing(.linear(duration: 1)),
      .move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50)).timing(.linear(duration: 1))
    )

    // then: the earlier parts don't move
    try expectShown({ $0.position.x }, [0: 50, 0.5: 50, 1.5: 55, 1.999: 59.99, 2.001: 200.1, 2.5: 250, 4: 300])
  }

  func test_position_notAdditive_withoutDuration_jumpsWhenItBegins() throws {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4))),
      layer.sequence(.move(to: CGPoint(x: 300, y: 50)).additive(false).timing(.linear(duration: 0))).delay(1)
    )
    .play()

    // then:
    try expectShown({ $0.position.x }, [0: 50, 0.999: 74.98, 1.001: 300, 3: 300, 5: 300])
  }

  func test_position_notAdditive_explicitFrom() throws {
    // when:
    layer.sequence(.move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50)).additive(false).timing(.linear(duration: 1))).delay(1).play()

    // then:
    try expectShown({ $0.position.x }, [0: 50, 0.999: 50, 1.001: 200.1, 1.5: 250, 2: 300, 3: 300])
  }

  func test_move_notAdditive_autoreversed_returnsToTheStart() throws {
    // when:
    layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).additive(false).timing(.linear(duration: 1))).autoreversed().play()

    // then:
    expect(self.layer.position.x) == 50
    try expectShown({ $0.position.x }, [0: 50, 0.5: 100, 1: 150, 1.5: 100, 2: 50, 3: 50])
  }

  func test_frame_notAdditive_replacesRunningAnimations() throws {
    // given: a bounds animation at its middle
    let animation = CABasicAnimation(keyPath: "bounds")
    animation.fromValue = CGRect(x: 0, y: 0, width: 300, height: 100)
    animation.toValue = CGRect(x: 0, y: 0, width: 100, height: 100)
    animation.duration = 10
    animation.beginTime = Constants.startTime - 5
    layer.add(animation, forKey: "bounds")
    try expect(self.shown(\.bounds.width, at: 0)[0]) == 200

    // when:
    layer.play(.frame(to: CGRect(x: 0, y: 0, width: 400, height: 100)).additive(false).timing(.linear(duration: 1)))

    // then:
    expect(self.layer.animation(forKey: "bounds")) == nil
    expect(self.layer.frame) == CGRect(x: 0, y: 0, width: 400, height: 100)
    try expectShown({ $0.bounds.width }, [0: 200, 0.5: 300, 1: 400, 3: 400])
  }

  func test_size() throws {
    // when:
    AnimationTimeline.sequence(
      layer.sequence(.resize(to: CGSize(width: 200, height: 100))),
      layer.sequence(.resize(by: CGSize(width: 50, height: 0)))
    )
    .timing(.linear(duration: 1))
    .play()

    // then:
    try expectShown({ $0.bounds.width }, [0: 100, 0.5: 150, 1: 200, 1.5: 225, 2: 250])
  }

  func test_size_explicitFrom() throws {
    // when:
    layer.play(.resize(from: CGSize(width: 20, height: 100), to: CGSize(width: 40, height: 100)).timing(.linear(duration: 1)))

    // then:
    try expectShown({ $0.bounds.width }, [0: 20, 0.5: 30, 1: 40])
  }

  func test_frame() throws {
    // given:
    layer.anchorPoint = CGPoint(x: 0, y: 0)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)

    // when:
    layer.play(.frame(from: CGRect(x: 100, y: 0, width: 50, height: 50), to: CGRect(x: 200, y: 0, width: 150, height: 50)).timing(.linear(duration: 1)))

    // then:
    expect(self.layer.frame) == CGRect(x: 200, y: 0, width: 150, height: 50)
    try expectShown({ $0.frame.minX }, [0: 100, 0.5: 150, 1: 200])
    try expectShown({ $0.frame.width }, [0: 50, 0.5: 100, 1: 150])
  }

  // MARK: - Other Properties

  func test_opacity_sequence() throws {
    // when:
    AnimationTimeline.sequence(
      layer.sequence(.opacity(to: 0)),
      .delay(1),
      layer.sequence(.opacity(to: 0.8)),
      layer.sequence(.opacity(to: 0.4))
    )
    .timing(.linear(duration: 1))
    .play()

    // then:
    expect(self.layer.opacity) == 0.4
    try expectShown(
      { CGFloat($0.opacity) },
      [0: 1, 0.5: 0.5, 0.999: 0, 1: 0, 1.5: 0, 1.999: 0, 2: 0, 2.5: 0.4, 3: 0.8, 3.5: 0.6, 4: 0.4, 5: 0.4]
    )
  }

  func test_opacity_delayed_holdsUntilItBegins() throws {
    // when:
    layer.sequence(.opacity(from: 0.2, to: 0.6).timing(.linear(duration: 1))).delay(1).play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 0.999: 1, 1.001: 0.2, 1.5: 0.4, 2: 0.6])
  }

  func test_opacity_withoutDuration_jumpsWhenItBegins() throws {
    // when:
    AnimationTimeline.sequence(
      layer.sequence(.opacity(to: 0.5).timing(.linear(duration: 1))),
      layer.sequence(.opacity(to: 1).timing(.linear(duration: 0))),
      .delay(1),
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 0)))
    )
    .play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 0.5: 0.75, 0.999: 0.5, 1.001: 1, 1.999: 1, 2.001: 0])
  }

  func test_opacity_overlapping_notAdditive_laterChangeWins() throws {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 4))),
      layer.sequence(.opacity(to: 1).timing(.linear(duration: 1))).delay(2)
    )
    .additive(false)
    .play()

    // then: it starts from what the layer shows, and the earlier change doesn't come back when it ends
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 1: 0.75, 2: 0.5, 2.5: 0.75, 3: 1, 3.5: 1, 4: 1])
  }

  func test_opacity_overlapping_notAdditive_latestOfManyWins() throws {
    // when: the third change runs past the end of the second one, while the first one would still run
    AnimationTimeline.parallel(
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 4))),
      layer.sequence(.opacity(to: 1).timing(.linear(duration: 1))).delay(1),
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 1))).delay(1.5)
    )
    .additive(false)
    .play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 1: 0.75, 1.499: 0.87, 1.501: 0.87, 2.25: 0.22, 2.5: 0, 3: 0, 5: 0])
  }

  func test_opacity_notAdditive_takesOverRunningAnimation() throws {
    // given: an animation of the property at its middle
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0
    animation.toValue = 1
    animation.duration = 10
    animation.beginTime = Constants.startTime - 5
    layer.add(animation, forKey: "running")

    // when:
    layer.sequence(.opacity(to: 0).timing(.linear(duration: 1))).delay(1).additive(false).play()

    // then:
    expect(self.layer.animation(forKey: "running")) == nil
    try expectShown({ CGFloat($0.opacity) }, [0: 0.5, 0.999: 0.5, 1.5: 0.25, 2: 0, 5: 0])
  }

  func test_backgroundColor_takesOverAnimationThatWaits_withoutColor() throws {
    // given: a group, which stays, and an animation that doesn't show yet
    layer.add(CAAnimationGroup(), forKey: "group")
    let animation = CABasicAnimation(keyPath: "backgroundColor")
    animation.fromValue = Color.blue.cgColor
    animation.toValue = Color.blue.cgColor
    animation.duration = 4
    animation.beginTime = Constants.startTime + 1
    layer.add(animation, forKey: "backgroundColor")

    // when:
    layer.play(.color(to: .red).timing(.linear(duration: 2)))

    // then:
    expect(self.layer.animation(forKey: "backgroundColor")) == nil
    try expectShown({ $0.backgroundColor?.alpha ?? 0 }, [0: 0, 1: 0.5, 1.5: 0.75, 2: 1, 3: 1])
  }

  func test_backgroundColor_fadesInFromNoColor() throws {
    // when:
    layer.sequence(.color(to: .red).timing(.linear(duration: 1))).delay(1).play()

    // then:
    try expectShown({ $0.backgroundColor?.alpha ?? 0 }, [0: 0, 1: 0, 1.5: 0.5, 2: 1])
  }

  func test_shadowPath_withoutPath_showsTheFinalPath() throws {
    // given: Core Animation can't animate from no path
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 50, height: 50), transform: nil)

    // when:
    layer.play(.shadow(path: path).timing(.linear(duration: 1)))

    // then:
    expect(self.layer.shadowPath) == path
    try expect(self.shown(\.shadowPath, at: 0.5)[0]?.boundingBoxOfPath) == path.boundingBoxOfPath
  }

  func test_layerTimeOfZero_beginsAtZero() throws {
    // given: Core Animation takes a begin time of zero as unset
    layer.timeOffset = 0

    // when:
    layer.play(.opacity(to: 0).timing(.linear(duration: 1)))

    // then:
    let key = try layer.animationKeys().unwrap().first.unwrap()
    let beginTime = try layer.animation(forKey: key).unwrap().beginTime
    expect(beginTime > 0) == true
    expect(beginTime < 1e-6) == true
  }

  // MARK: - Transform

  func test_scale_thenTransform() throws {
    // when:
    layer.play(.sequence(.scale(to: 2), .transform(to: Constants.movedTransform)).timing(.linear(duration: 1)))

    // then:
    try expectShown(\.transform.m11, [0: 1, 0.5: 1.5, 1: 2, 1.5: 2.5, 2: 3])
    try expectShown(\.transform.m41, [0: 0, 1: 0, 1.5: 50, 2: 100])
  }

  func test_transform_thenScale() throws {
    // when:
    layer.play(.sequence(.transform(to: Constants.movedTransform), .scale(to: 1)).timing(.linear(duration: 1)).autoreversed())

    // then:
    try expectShown(\.transform.m11, [0: 1, 0.5: 2, 1: 3, 1.5: 2, 2: 1, 2.5: 2, 3: 3, 3.5: 2, 4: 1])
    try expectShown(\.transform.m41, [0: 0, 0.5: 50, 1: 100, 3: 100, 3.5: 50, 4: 0])
  }

  func test_scale_duringTransform() throws {
    // when:
    layer.parallel(
      .transform(to: Constants.movedTransform).timing(.linear(duration: 4)),
      .scale(to: 1).timing(.linear(duration: 1)).delay(2)
    )
    .play()

    // then: the scale starts from the transform's, and stays while the rest of the transform changes
    try expectShown(\.transform.m11, [0: 1, 2: 2, 2.5: 1.5, 3: 1, 3.5: 1, 5: 1])
    try expectShown(\.transform.m41, [0: 0, 2: 50, 3: 75, 4: 100, 5: 100])
  }

  func test_rotate_duringTransform() throws {
    // when:
    layer.parallel(
      .transform(to: Constants.movedTransform).timing(.linear(duration: 4)),
      .rotate(to: 1).timing(.linear(duration: 1)).delay(2)
    )
    .play()

    // then:
    try expectShown(value("transform.rotation.z"), [0: 0, 2: 0, 2.5: 0.5, 3: 1, 3.5: 1, 5: 1])
    try expectShown(\.transform.m41, [0: 0, 2: 50, 3: 75, 4: 100, 5: 100])
  }

  func test_transform_duringScale() throws {
    // when:
    layer.parallel(
      .scale(to: 3).timing(.linear(duration: 4)),
      .transform(to: CATransform3DMakeTranslation(100, 0, 0)).timing(.linear(duration: 1)).delay(2)
    )
    .play()

    // then: the transform starts from the scale, and replaces it
    try expectShown(\.transform.m11, [0: 1, 1: 1.5, 2: 2, 2.5: 1.5, 3: 1, 3.5: 1, 5: 1])
    try expectShown(\.transform.m41, [0: 0, 2: 0, 2.5: 50, 3: 100, 5: 100])
  }

  func test_scale_duringTransformOfAnotherPlayback() throws {
    // given:
    layer.play(.transform(to: Constants.movedTransform).timing(.linear(duration: 4)))
    _ = try shown(\.transform, at: 2)

    // when:
    layer.play(.scale(to: 1).timing(.linear(duration: 1)))

    // then:
    try expectShown(\.transform.m11, [2: 2, 2.5: 1.5, 3: 1, 3.5: 1, 5: 1])
    try expectShown(\.transform.m41, [2: 50, 3: 75, 4: 100, 5: 100])
  }

  func test_scale_waitingDuringTransformOfAnotherPlayback() throws {
    // given:
    layer.play(.transform(to: Constants.movedTransform).timing(.linear(duration: 4)))
    _ = try shown(\.transform, at: 1)

    // when:
    layer.play(.scale(to: 1).timing(.linear(duration: 1)).delay(1))

    // then: the scale stays while it waits, and the rest of the transform goes on
    try expectShown(\.transform.m11, [1: 1.5, 1.9: 1.5, 2.5: 1.25, 3: 1, 5: 1])
    try expectShown(\.transform.m41, [1: 25, 2: 50, 3: 75, 4: 100, 5: 100])
  }

  func test_rotateAndTransform_replaceAnotherPlayback() throws {
    // given:
    layer.play(.sequence(.rotate(to: 1), .transform(to: Constants.movedTransform)).timing(.linear(duration: 1)))
    _ = try shown(\.transform, at: 0.5)

    // when:
    layer.play(.sequence(.rotate(to: 0), .transform(to: CATransform3DMakeTranslation(-100, 0, 0))).timing(.linear(duration: 1)).delay(1))

    // then: the layer keeps its rotation until the first change begins
    try expectShown(value("transform.rotation.z"), [0.5: 0.5, 1.4: 0.5, 2: 0.25, 2.5: 0, 4: 0])
    try expectShown(\.transform.m41, [0.5: 0, 2.5: 0, 3: -50, 3.5: -100, 4: -100])
  }

  func test_scale_duringOtherTransformAnimations() throws {
    // given: two animations, the longer one first
    let delegate = AnimationDelegate()
    for duration in [4, 2] as [TimeInterval] {
      let animation = CABasicAnimation(keyPath: "transform")
      animation.fromValue = CATransform3DMakeScale(3, 3, 3)
      animation.toValue = CATransform3DMakeScale(3, 3, 3)
      animation.duration = duration
      animation.beginTime = Constants.startTime
      animation.delegate = delegate
      layer.add(animation, forKey: "transform-\(duration)")
    }

    // when:
    layer.play(.scale(to: 1).timing(.linear(duration: 1)))

    // then: the scale stays until both end, and they go on
    try expectShown(\.transform.m11, [0: 3, 0.5: 2, 1.5: 1, 2.5: 1, 3.5: 1, 4.5: 1])
    wait(timeout: 0.05)
    expect(delegate.stopCount) == 0
  }

  func test_scales_duringTransformOfAnotherPlayback() throws {
    // given:
    layer.play(.transform(to: Constants.movedTransform).timing(.linear(duration: 4)))
    _ = try shown(\.transform, at: 1)

    // when:
    layer.play(.sequence(.scale(to: 1), .scale(to: 2)).timing(.linear(duration: 1)))

    // then:
    try expectShown(\.transform.m11, [1: 1.5, 1.5: 1.25, 2: 1, 2.5: 1.5, 3: 2, 5: 2])
    try expectShown(\.transform.m41, [1: 25, 2: 50, 3: 75, 4: 100, 5: 100])
  }

  func test_scale_duringTransform_inTransactionWithTiming() throws {
    // when:
    CATransaction.begin()
    CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeIn))
    layer.parallel(
      .transform(to: Constants.movedTransform).timing(.linear(duration: 4)),
      .scale(to: 1).timing(.linear(duration: 1)).delay(2)
    )
    .play()
    CATransaction.commit()

    // then: the scale starts from what the layer shows
    try expectShown(\.transform.m11, [1.999: 2, 2.001: 2, 2.5: 1.5])
  }

  func test_scale_startsFromTheScaleOf2DTransform() throws {
    for (scale, angle) in [(0.5, 0), (3, 0), (0.5, 1)] as [(CGFloat, CGFloat)] {
      // given: a transform that doesn't scale the z axis
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.transform = CATransform3DMakeAffineTransform(CGAffineTransform(rotationAngle: angle).scaledBy(x: scale, y: scale))

      // when:
      layer.play(.scale(to: 1).timing(.linear(duration: 1)).delay(1).autoreversed())

      // then:
      let middle = (scale + 1) / 2
      try expectShown(value("transform.scale.x"), [0: scale, 1: scale, 1.5: middle, 2: 1, 2.5: middle, 3: scale])
      try expectShown(value("transform.rotation.z"), [0: angle, 1.5: angle, 3: angle])
    }
  }

  func test_scale_after2DTransform() throws {
    // when:
    layer.play(.sequence(.transform(to: CATransform3DMakeScale(0.5, 0.5, 1)), .scale(to: 1)).timing(.linear(duration: 1)))

    // then:
    try expectShown(value("transform.scale.x"), [0: 1, 0.5: 0.75, 1: 0.5, 1.5: 0.75, 2: 1])
  }

  func test_scale_duringScaleFrom2DTransform() throws {
    // given:
    layer.transform = CATransform3DMakeScale(0.5, 0.5, 1)

    // when:
    layer.parallel(
      .scale(to: 1).timing(.linear(duration: 2)),
      .scale(to: 0.25).timing(.linear(duration: 1)).delay(1)
    )
    .play()

    // then:
    try expectShown(value("transform.scale.x"), [0: 0.5, 1: 0.75, 1.5: 0.5, 2: 0.25, 3: 0.25])
  }

  func test_scaleAndRotation_keepEachOther() throws {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.scale(to: 2).timing(.linear(duration: 1))),
      layer.sequence(.rotate(to: .pi / 2).timing(.linear(duration: 1)))
    )
    .play()

    // then:
    try expectShown(value("transform.scale"), [0: 1, 0.5: 1.5, 1: 2])
    try expectShown(value("transform.rotation.z"), [0: 0, 0.5: .pi / 4, 1: .pi / 2])
  }

  func test_scaleToZero_keepsTheRotation() throws {
    // given: a transform that is scaled to 0 has no rotation
    layer.setValue(0.5, forKeyPath: "transform.rotation.z")

    // when:
    AnimationTimeline.sequence(
      layer.parallel(
        .rotate(to: 1),
        .scale(to: 0)
      ),
      layer.sequence(.scale(from: 0, to: 1))
    )
    .timing(.linear(duration: 1))
    .play()

    // then:
    try expectShown(value("transform.rotation.z"), [0: 0.5, 0.5: 0.75, 1.5: 1, 2: 1])
    try expectShown(value("transform.scale"), [0: 1, 0.5: 0.5, 1: 0, 1.5: 0.5, 2: 1])
  }

  // MARK: - Repeat

  func test_repeated_startsFromWhereTheLastOneEnded() throws {
    // when:
    AnimationTimeline.sequence(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0))),
      layer.sequence(.opacity(to: 0.5)),
      layer.sequence(.opacity(to: 0))
    )
    .timing(.linear(duration: 1))
    .repeated(2)
    .play()

    // then:
    try expectShown({ $0.position.x }, [0: 50, 1: 150, 3: 150, 3.5: 200, 4: 250])
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 1: 1, 2: 0.5, 3: 0, 4: 0, 4.5: 0.25, 5: 0.5, 6: 0])
  }

  func test_autoreversed_returnsToTheStart() throws {
    // when:
    AnimationTimeline.sequence(
      layer.parallel(
        .move(by: CGVector(dx: 100, dy: 0)),
        .opacity(to: 0)
      ),
      layer.parallel(
        .move(by: CGVector(dx: 100, dy: 0)),
        .opacity(to: 0.5)
      )
    )
    .timing(.linear(duration: 1))
    .autoreversed()
    .play()

    // then:
    expect(self.layer.position.x) == 50
    expect(self.layer.opacity) == 1
    try expectShown({ $0.position.x }, [0: 50, 1: 150, 2: 250, 2.5: 200, 3: 150, 4: 50])
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 1: 0, 2: 0.5, 2.5: 0.25, 3: 0, 3.5: 0.5, 4: 1])
  }

  func test_autoreversed_rotation_turnsBack() throws {
    // when: the layer's transform doesn't tell the angle
    layer.sequence(.rotate(from: 0, to: 2 * .pi).timing(.linear(duration: 4))).autoreversed().play()

    // then: it turns back the same way
    try expectShown({ $0.transform.m12 }, [1: 1, 3: -1, 5: -1, 7: 1, 9: 0])
  }

  func test_autoreversed_rotationAfterDelay_turnsBack() throws {
    // when: the times of the two turns differ by a rounding error
    layer.play(.sequence(.delay(0.3), .rotate(from: 0, to: 2 * .pi).timing(.linear(duration: 0.6))).autoreversed())

    // then:
    try expectShown({ $0.transform.m12 }, [0.45: 1, 1.05: -1, 1.35: 1])
  }

  func test_autoreversed_jumpAfterAnimation_returnsToTheStart() throws {
    // given:
    layer.opacity = 0

    // when: the times of the two changes back differ by a rounding error
    layer.play(
      .sequence(
        .delay(0.3),
        .opacity(to: 0.5).timing(.linear(duration: 0.4)),
        .opacity(to: 1).timing(.linear(duration: 0)),
        .delay(0.2)
      )
      .autoreversed()
    )

    // then:
    expect(self.layer.opacity) == 0
    try expectShown({ CGFloat($0.opacity) }, [0.2: 0, 0.5: 0.25, 0.8: 1, 1: 1, 1.3: 0.25, 1.6: 0])
  }

  func test_play_inTransactionWithTiming_keepsItsTiming() throws {
    // when:
    CATransaction.begin()
    CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeIn))
    layer.play(.opacity(to: 0).timing(.linear(duration: 1)))
    CATransaction.commit()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0.25: 0.75, 0.5: 0.5, 0.75: 0.25])
  }

  func test_autoreversed_explicitFrom_returnsToTheFromValue() throws {
    // when:
    layer.sequence(.opacity(from: 0, to: 0.5).timing(.linear(duration: 1))).autoreversed().play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 0, 1: 0.5, 1.5: 0.25, 2: 0])
  }

  func test_explicitFrom_rightAfterAnotherTimeline_jumps() throws {
    for property in RangedProperty.all {
      // given: a timeline that begins at the same time
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      property.set(layer, 1)
      layer.play(property.change(0.4).timing(.linear(duration: 2)))

      // when: a value starts from another one
      layer.play(.sequence(property.change(0.2).timing(.linear(duration: 0)), property.change(0.6).timing(.linear(duration: 1))))

      // then: it jumps right away, from where the other timeline goes, and both add up
      try expectShown(property.value, [0: 0.8, 1: 0.9, 2: 0.6, 3: 0.6])
    }
  }

  func test_autoreversed_explicitFromThatJumps_jumpsBack() throws {
    // when: each second animation jumps to another start
    layer.parallel(
      .sequence(.opacity(from: 0, to: 1), .opacity(from: 0.5, to: 0)),
      .sequence(.move(to: CGPoint(x: 100, y: 50)), .move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50))),
      .sequence(
        .resize(to: CGSize(width: 110, height: 100)),
        .resize(from: CGSize(width: 104, height: 100), to: CGSize(width: 106, height: 100)).additive(false)
      ),
      .sequence(.rotate(from: 0, to: 2 * .pi), .rotate(from: 1, to: 0))
    )
    .timing(.linear(duration: 1))
    .autoreversed()
    .play()

    // then: the way back is a mirror
    try expectShown({ CGFloat($0.opacity) }, [0.5: 0.5, 0.999: 0.999, 1.001: 0.4995, 2: 0, 2.999: 0.4995, 3.001: 0.999, 3.5: 0.5, 4: 0, 5: 0])
    try expectShown({ $0.position.x }, [0: 50, 0.5: 75, 0.999: 99.95, 1.001: 200.1, 2: 300, 2.999: 200.1, 3.001: 99.95, 3.5: 75, 4: 50, 5: 50])
    try expectShown({ $0.bounds.width }, [0: 100, 0.5: 105, 0.999: 109.99, 1.001: 104, 2: 106, 2.999: 104, 3.001: 109.99, 3.5: 105, 4: 100, 5: 100])
    try expectShown({ $0.transform.m12 }, [0.25: 1, 1.5: sin(0.5), 2.5: sin(0.5), 3.25: -1, 3.75: 1, 5: 0])
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 50, within: 1e-9))
  }

  func test_autoreversed_repeatedMoveThatJumps_jumpsBackEveryTime() throws {
    // when: every pass but the first one begins with a jump
    layer.play(.move(from: .zero, to: CGPoint(x: 100, y: 0)).timing(.linear(duration: 1)).repeated(3).autoreversed())

    // then:
    try expectShown({ $0.position.x }, [0.5: 50, 0.999: 99.9, 1.001: 0.1, 2.5: 50, 3: 100, 3.999: 0.1, 4.001: 99.9, 4.5: 50, 5.001: 99.9, 6: 0, 7: 0])
  }

  func test_autoreversed_explicitFromAfterMoveWithoutDuration_jumpsBack() throws {
    // when: the first move doesn't take time
    layer.play(
      .sequence(
        .move(to: CGPoint(x: 100, y: 50)).timing(.linear(duration: 0)),
        .move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50)).timing(.linear(duration: 1))
      )
      .autoreversed()
    )

    // then:
    try expectShown({ $0.position.x }, [0.5: 250, 1: 300, 1.5: 250, 1.999: 200.1, 2.001: 50, 3: 50])
  }

  func test_autoreversed_twice_explicitFromThatJumps_jumpsEveryTime() throws {
    // when:
    layer.parallel(
      .sequence(.move(from: .zero, to: CGPoint(x: 10, y: 0)), .move(from: CGPoint(x: 20, y: 0), to: CGPoint(x: 30, y: 0))),
      .sequence(.opacity(from: 0, to: 1), .opacity(from: 0.5, to: 0))
    )
    .timing(.linear(duration: 1))
    .autoreversed()
    .autoreversed()
    .play()

    // then:
    try expectShown({ $0.position.x }, [0.5: 5, 1.5: 25, 2.5: 25, 3.5: 5, 4: 0, 4.5: 5, 5.5: 25, 6.5: 25, 7.5: 5, 8: 0, 9: 0])
    try expectShown({ CGFloat($0.opacity) }, [0.5: 0.5, 1.5: 0.25, 2.5: 0.25, 3.5: 0.5, 4: 0, 4.5: 0.5, 5.5: 0.25, 6.5: 0.25, 7.5: 0.5, 8: 0, 9: 0])
  }

  func test_autoreversed_explicitFromWhereTheLastOneEnded_returnsToTheStart() throws {
    // when: each animation starts explicitly where the one before it ended
    layer.parallel(
      .sequence(
        .move(from: .zero, to: CGPoint(x: 0.1 + 0.2, y: 0)),
        .move(from: CGPoint(x: 0.3, y: 0), to: CGPoint(x: 30, y: 0))
      ),
      .sequence(
        .opacity(from: 0, to: 0.3),
        .opacity(from: 0.3, to: 0.5)
      ),
      .sequence(
        .rotate(from: 0, to: 2 * .pi),
        .rotate(from: 2 * .pi, to: 0)
      )
    )
    .timing(.linear(duration: 1))
    .autoreversed()
    .play()

    // then:
    try expectShown({ $0.position.x }, [0: 0, 1: 0.3, 2: 30, 3: 0.3, 4: 0])
    try expectShown({ CGFloat($0.opacity) }, [0: 0, 1: 0.3, 2: 0.5, 3: 0.3, 4: 0])
    try expectShown({ $0.transform.m12 }, [0.25: 1, 1.25: -1, 2.75: -1, 3.75: 1])
  }

  func test_autoreversed_explicitFromDuringALongerChange_returnsToTheStart() throws {
    // given:
    layer.opacity = 0.2
    layer.position.x = 20

    // when: a change starts from a value while a longer one runs
    layer.play(
      .parallel(
        .parallel(.opacity(to: 0.6), .move(to: CGPoint(x: 60, y: 50))).timing(.linear(duration: 4)),
        .parallel(.opacity(from: 0.3, to: 0.5), .move(from: CGPoint(x: 30, y: 50), to: CGPoint(x: 50, y: 50))).timing(.linear(duration: 2)).delay(1)
      )
      .autoreversed()
    )

    // then: the way back jumps back once, and looks the same as the way there
    for time in [0.5, 0.9, 1.1, 2, 2.9, 3.1, 3.9] as [TimeInterval] {
      let (opacity, x) = try shown({ (CGFloat($0.opacity), $0.position.x) }, at: time)[0]
      try expectShown({ CGFloat($0.opacity) }, [8 - time: opacity])
      try expectShown({ $0.position.x }, [8 - time: x])
    }
    try expectShown({ CGFloat($0.opacity) }, [8: 0.2, 9: 0.2])
    try expectShown({ $0.position.x }, [8: 20, 9: 20])
  }

  func test_autoreversed_explicitFromDuringAChangeOutsideOfIt_returnsToTheFromValue() throws {
    let long = AnimationTimeline.move(to: CGPoint(x: 100, y: 50)).timing(.linear(duration: 4))
    let pulse = AnimationTimeline.move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50)).timing(.linear(duration: 1)).autoreversed().delay(1)
    for timeline in [.parallel(long, pulse), .parallel(pulse, long)] as [AnimationTimeline] {
      // given:
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.position.x = 50

      // when:
      layer.play(timeline)

      // then: the order of the two doesn't matter
      try expectShown({ $0.position.x }, [0.5: 56.25, 1.5: 218.75, 2.5: 231.25, 3.5: 193.75, 5: 200])
    }
  }

  func test_autoreversed_explicitFromAfterAChangeOutsideOfIt_returnsToTheStart() throws {
    // when: another change, which only moves down, begins between the first move and the one with a start value
    layer.position.x = 50
    layer.play(
      .parallel(
        .sequence(
          .move(to: CGPoint(x: 100, y: 50)),
          .move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50))
        )
        .timing(.linear(duration: 1))
        .autoreversed(),
        .move(by: CGVector(dx: 0, dy: 10)).timing(.linear(duration: 0.2)).delay(0.5)
      )
    )

    // then:
    try expectShown({ $0.position.x }, [0.5: 75, 1.5: 250, 2.5: 250, 3.5: 75, 5: 50])
  }

  func test_autoreversed_explicitFromAfterOtherMoves_returnsToTheFromValue() throws {
    // when:
    layer.play(
      .sequence(
        .move(to: CGPoint(x: 50, y: 0)),
        .move(from: CGPoint(x: 20, y: 0), to: CGPoint(x: 100, y: 0)).autoreversed()
      )
      .timing(.linear(duration: 1))
    )

    // then: the reversed part starts there
    try expectShown({ $0.position.x }, [1: 50, 1.001: 20.08, 1.5: 60, 2: 100, 2.5: 60, 3: 20, 4: 20])
  }

  func test_autoreversed_explicitFromAfterMoveOfAnotherLayer_returnsToTheFromValue() throws {
    // given: another layer with the same time
    let otherLayer = CALayer()
    layer.addSublayer(otherLayer)

    // when: it moves first
    layer.parallel(
      otherLayer.sequence(.move(by: CGVector(dx: 100, dy: 0))),
      .move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50)).delay(1)
    )
    .timing(.linear(duration: 1))
    .autoreversed()
    .play()

    // then:
    try expectShown({ $0.position.x }, [1.001: 200.1, 1.5: 250, 2: 300, 2.5: 250, 3: 200, 5: 200])
  }

  func test_autoreversed_explicitFromAfterChangeThatNeverShows_returnsToTheFromValue() throws {
    // when: the second change replaces the first one right away
    layer.parallel(
      .opacity(to: 0).timing(.linear(duration: 4)),
      .opacity(from: 0.2, to: 0.3).additive(false).timing(.linear(duration: 1))
    )
    .autoreversed()
    .play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 0.2, 1: 0.3, 4: 0.3, 7: 0.3, 8: 0.2, 9: 0.2])
  }

  func test_autoreversed_explicitFromOfTwoChangesAtTheStart_returnsToTheOneThatShows() throws {
    // when: the second change replaces the first one right away
    layer.parallel(
      .opacity(from: 0, to: 0.1).timing(.linear(duration: 4)),
      .opacity(from: 0.2, to: 0.3).timing(.linear(duration: 1))
    )
    .additive(false)
    .autoreversed()
    .play()

    // then:
    expect(self.layer.opacity) == 0.2
    try expectShown({ CGFloat($0.opacity) }, [0: 0.2, 1: 0.3, 7: 0.3, 8: 0.2, 9: 0.2])
  }

  func test_autoreversed_explicitFromAfterMoveThatNeverShows_returnsToTheStart() throws {
    // when: a move that begins with a hidden one, and has an explicit start, after another move
    layer.position.x = 25
    layer.sequence(
      .move(by: CGVector(dx: 50, dy: 0)),
      .parallel(
        .move(by: CGVector(dx: 100, dy: 0)),
        .move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50)).additive(false)
      )
    )
    .timing(.linear(duration: 1))
    .autoreversed()
    .play()

    // then: the way back jumps to where the first move ended
    try expectShown({ $0.position.x }, [0: 25, 0.5: 50, 0.99: 74.5, 1.01: 201, 1.5: 250, 2: 300, 2.5: 250, 2.99: 201, 3.01: 74.5, 3.5: 50, 4: 25, 5: 25])
  }

  func test_autoreversed_explicitFromInSequence_atOtherSpeeds_returnsToTheStart() throws {
    // the durations aren't whole nanoseconds at most of the speeds
    for speed in [0.7, 1, 1.5, 3] {
      // when:
      layer.removeAllAnimations()
      layer.opacity = 1
      layer.timeOffset = Constants.startTime
      layer.sequence(
        .opacity(to: 0).timing(.linear(duration: 0.3)),
        .opacity(from: 0, to: 1).timing(.linear(duration: 0.1))
      )
      .autoreversed()
      .speed(speed)
      .play()

      // then:
      expect(self.layer.opacity) == 1
      try expectShown({ CGFloat($0.opacity) }, [0.15 / speed: 0.5, 0.35 / speed: 0.5, 0.45 / speed: 0.5, 0.65 / speed: 0.5, 0.8 / speed: 1])
    }
  }

  func test_autoreversed_scaleDuringTransform_transformGoesBackAllTheWay() throws {
    // when:
    layer.parallel(
      .transform(to: Constants.movedTransform).timing(.linear(duration: 4)),
      .scale(to: 3).timing(.linear(duration: 1)).delay(1)
    )
    .autoreversed()
    .play()

    // then: the scale doesn't end the rest of the transform
    try expectShown(\.transform.m41, [1: 25, 2: 50, 4: 100, 5: 75, 6: 50, 7: 25, 8: 0, 9: 0])
  }

  func test_autoreversed_explicitFromOfTwoProperties_returnsToBoth() throws {
    // when: one of them begins first
    layer.parallel(
      .scale(from: 2, to: 1),
      .rotate(from: 1, to: 0).delay(1)
    )
    .timing(.linear(duration: 1))
    .autoreversed()
    .play()

    // then:
    try expectShown(value("transform.scale"), [0: 2, 1: 1, 3: 1, 4: 2, 5: 2])
    try expectShown(value("transform.rotation.z"), [0: 0, 1.001: 1, 2: 0, 3: 1, 5: 1])
  }

  func test_autoreversed_twice_repeatsBothWays() throws {
    // when:
    layer.play(
      .sequence(
        .move(from: .zero, to: CGPoint(x: 10, y: 0)),
        .move(to: CGPoint(x: 30, y: 0))
      )
      .timing(.linear(duration: 1))
      .autoreversed()
      .autoreversed()
    )

    // then:
    try expectShown({ $0.position.x }, [0.5: 5, 1.5: 20, 2.5: 20, 3.5: 5, 4: 0, 4.5: 5, 5.5: 20, 6.5: 20, 7.5: 5, 8: 0, 9: 0])
  }

  // MARK: - Playing Again

  func test_play_againWhileItPlays_returnsToTheStart() throws {
    // given: a timeline that goes back on its own, with a full turn
    let timeline = AnimationTimeline.parallel(
      .move(by: CGVector(dx: 100, dy: 0)),
      .resize(to: CGSize(width: 150, height: 100)),
      .rotate(from: 0, to: 2 * .pi)
    )
    .timing(.linear(duration: 2))
    .autoreversed()
    layer.play(timeline)

    /// Reads the position, the width and the sine of the angle.
    func shownValues(at time: TimeInterval) throws -> [CGFloat] {
      try shown({ [$0.position.x, $0.bounds.width, $0.transform.m12] }, at: time)[0]
    }
    expect(try shownValues(at: 0.5)[2]).to(beApproximatelyEqual(to: 1, within: 0.01))
    expect(try shownValues(at: 1)[0]).to(beApproximatelyEqual(to: 100, within: 0.01))

    // when: it's played again, as by a second tap
    layer.play(timeline)

    // then: they add up without a jump, and everything ends where it started
    for (time, expected) in [
      (1, [100, 125, 0]), (1.25, [125, 137.5, -1]), (2.5, [200, 175, 0]), (3.25, [175, 162.5, 1]), (4.5, [75, 112.5, 1]), (5, [50, 100, 0]), (9, [50, 100, 0]),
    ] as [(TimeInterval, [CGFloat])] {
      for (value, expectedValue) in try zip(shownValues(at: time), expected) {
        expect(value, "\(time)").to(beApproximatelyEqual(to: expectedValue, within: 0.01))
      }
    }
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 50, within: 1e-9))
    expect(self.layer.bounds.width).to(beApproximatelyEqual(to: 100, within: 1e-9))
  }

  func test_play_reversedAgain_endsAtTheOriginalValues() throws {
    // given:
    layer.opacity = 0.9
    let pulse = AnimationTimeline.parallel(.scale(to: 1.2), .opacity(to: 0.3)).timing(.linear(duration: 1)).autoreversed()
    layer.play(pulse)
    try expectShown(value("transform.scale.x"), [0.5: 1.1])
    try expectShown({ CGFloat($0.opacity) }, [0.5: 0.6])

    // when: it plays again while it plays
    layer.play(pulse)

    // then: both add up
    try expectShown(value("transform.scale.x"), [0.5: 1.1, 1: 1.3, 1.5: 1.3, 2: 1.1, 2.5: 1, 3: 1])
    try expectShown({ CGFloat($0.opacity) }, [0.5: 0.6, 1: 0, 1.5: 0, 2: 0.6, 2.5: 0.9, 3: 0.9])

    // when: it plays again after that
    layer.play(pulse)

    // then:
    try expectShown(value("transform.scale.x"), [3: 1, 4: 1.2, 5: 1, 6: 1])
    try expectShown({ CGFloat($0.opacity) }, [3: 0.9, 4: 0.3, 5: 0.9, 6: 0.9])
    expect(abs(self.layer.transform.m11 - 1) < 1e-6) == true
    expect(abs(self.layer.opacity - 0.9) < 1e-6) == true
  }

  func test_play_repeatedAgainWhileItPlays_endsAtTheEnd() throws {
    // given:
    let timeline = AnimationTimeline.sequence(.move(to: CGPoint(x: 150, y: 50)), .move(to: CGPoint(x: 50, y: 50))).timing(.linear(duration: 1)).repeated(2)
    layer.play(timeline)
    let positionBefore = try shown({ $0.position.x }, at: 0.5)[0]

    // when:
    layer.play(timeline)

    // then:
    try expectShown({ $0.position.x }, [0.5: positionBefore, 4.5: 50, 5: 50])
    expect(self.layer.position.x) == 50
  }

  func test_autoreversed_overlappingMoves_returnToTheStart() throws {
    // when: a move over 4 s, and one from 1 to 3 s
    for isAdditive in [true, false] {
      layer.removeAllAnimations()
      layer.position = CGPoint(x: 0, y: 50)
      layer.timeOffset = Constants.startTime
      layer.parallel(
        .move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)),
        .move(by: CGVector(dx: 50, dy: 0)).additive(isAdditive).timing(.linear(duration: 2)).delay(1)
      )
      .autoreversed()
      .play()

      // then: the way back mirrors the way forward, where the second move can end the first one
      expect(self.layer.position.x).to(beApproximatelyEqual(to: 0, within: 1e-9))
      if isAdditive {
        try expectShown({ $0.position.x }, [0.5: 12.5, 1: 25, 2: 75, 3: 125, 4: 150, 5: 125, 6: 75, 7: 25, 8: 0, 9: 0])
      } else {
        try expectShown({ $0.position.x }, [0.5: 12.5, 1: 25, 2: 50, 3: 75, 4: 75, 5: 75, 6: 50, 7: 25, 7.5: 12.5, 8: 0, 9: 0])
      }
    }
  }

  func test_autoreversed_overlappingOpacities_returnToTheStart() throws {
    // when: the second change begins while the first one runs, and ends before or after it
    for duration in [2, 4] as [TimeInterval] {
      layer.removeAllAnimations()
      layer.opacity = 1
      layer.timeOffset = Constants.startTime
      layer.parallel(
        .opacity(to: 0).timing(.linear(duration: 4)),
        .opacity(to: 0.25).timing(.linear(duration: duration)).delay(1)
      )
      .additive(false)
      .autoreversed()
      .play()

      // then:
      let end = max(4, 1 + duration)
      let middle = 1 + duration / 2
      expect(self.layer.opacity) == 1
      try expectShown({ CGFloat($0.opacity) }, [0.5: 0.875, 1: 0.75, middle: 0.5, 1 + duration: 0.25, end: 0.25])
      try expectShown({ CGFloat($0.opacity) }, [2 * end - middle: 0.5, 2 * end - 1: 0.75, 2 * end - 0.5: 0.875, 2 * end: 1, 2 * end + 1: 1])
    }
  }

  func test_autoreversed_overlappingChanges_ofAnyValues_returnToTheStart() {
    for property in RangedProperty.all {
      for (start, first, second) in [0.2, 1].flatMap({ start in [0, 0.5, 1].flatMap { first in [0, 0.5, 1].map { (start, first, $0) } } }) as [(CGFloat, CGFloat, CGFloat)] {
        for (firstDuration, secondDuration, delay) in [(1, 3, 0), (3, 1, 0), (1, 3, 0.5), (3, 1, 0.5), (1, 1, 0.5)] as [(TimeInterval, TimeInterval, TimeInterval)] {
          // given:
          layer.removeAllAnimations()
          property.set(layer, start)

          // when:
          layer.parallel(
            property.change(first).timing(.linear(duration: firstDuration)),
            property.change(second).timing(.linear(duration: secondDuration)).delay(delay)
          )
          .autoreversed()
          .play()

          // then:
          expect(property.value(self.layer), "\(property.name) from \(start) to \(first) in \(firstDuration) s, and to \(second) in \(secondDuration) s after \(delay) s")
            .to(beApproximatelyEqual(to: start, within: 1e-4))
        }
      }
    }
  }

  func test_autoreversed_pastTheRange_endsAtTheStart() throws {
    for property in RangedProperty.all {
      // the way back undoes the longer change first, which goes past what the layer can hold
      let there = AnimationTimeline.parallel(
        property.change(0).timing(.linear(duration: 2)),
        property.change(1).timing(.linear(duration: 1))
      )
      let timelines: KeyValuePairs<String, AnimationTimeline> = [
        "once": there.autoreversed(),
        "three times": there.autoreversed().repeated(3),
        "of two passes": there.repeated(2).autoreversed(),
        "reversed again": there.autoreversed().autoreversed(),
      ]
      for (name, timeline) in timelines {
        // given:
        layer.removeAllAnimations()
        layer.timeOffset = Constants.startTime
        property.set(layer, 0.2)

        // when:
        layer.play(timeline)

        // then:
        expect(property.value(self.layer), "\(property.name) \(name)").to(beApproximatelyEqual(to: 0.2, within: 1e-4))
        let end = try shown(property.value, at: timeline.duration + 0.1)[0]
        expect(end, "\(property.name) \(name)").to(beApproximatelyEqual(to: 0.2, within: 1e-4))
      }
    }
  }

  func test_autoreversed_pastTheRange_withAnotherPlayback() {
    for property in RangedProperty.all {
      // given: a change of another playback that runs
      let back = AnimationTimeline.parallel(
        property.change(0).timing(.linear(duration: 2)),
        property.change(1).timing(.linear(duration: 1))
      )
      .autoreversed()
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      property.set(layer, 0.2)
      layer.play(property.change(0.6).timing(.linear(duration: 4)))

      // when: it plays, and again while it plays
      layer.timeOffset = Constants.startTime + 1
      let playbacks = [layer.play(back), layer.play(back)]

      // then: it returns to where the other one ends
      expect(property.value(self.layer), property.name).to(beApproximatelyEqual(to: 0.6, within: 1e-4))

      // when: it stops
      playbacks.forEach { $0.stop() }

      // then: the value stays
      expect(property.value(self.layer), property.name).to(beApproximatelyEqual(to: 0.6, within: 1e-4))
    }
  }

  func test_autoreversed_changeThatNeverShows_isNotUndone() throws {
    // when: another change begins with it
    layer.parallel(
      .opacity(to: 0).timing(.linear(duration: 4)),
      .opacity(to: 0.5).additive(false).timing(.linear(duration: 1)),
      .move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)),
      .move(by: CGVector(dx: 50, dy: 0)).additive(false).timing(.linear(duration: 1))
    )
    .autoreversed()
    .play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 0.5: 0.75, 1: 0.5, 7: 0.5, 7.5: 0.75, 8: 1, 9: 1])
    try expectShown({ $0.position.x }, [0: 50, 0.5: 75, 1: 100, 7: 100, 7.5: 75, 8: 50, 9: 50])
  }

  func test_autoreversed_repeatedRotation_turnsBackEveryTime() throws {
    // when:
    layer.play(.rotate(from: 0, to: 2 * .pi).timing(.linear(duration: 4)).repeated(2).autoreversed())

    // then:
    try expectShown({ $0.transform.m12 }, [1: 1, 5: 1, 9: -1, 11: 1, 13: -1, 15: 1])
  }

  func test_autoreversed_rotationDuringAnotherOne_startsFromWhereItEnded() throws {
    // when: another rotation begins between the way forward and the way back
    layer.parallel(
      .sequence(.rotate(to: 1), .delay(1)).autoreversed(),
      .rotate(to: 3).delay(1)
    )
    .timing(.linear(duration: 1))
    .play()

    // then: the way back starts from what the layer shows, and keeps the other rotation
    try expectShown(value("transform.rotation.z"), [0.5: 0.5, 1: 1, 1.5: 2, 2: 3, 2.999: 3, 3.001: 2.999, 3.5: 2.5, 4: 2])
  }

  func test_rotate_withoutFrom_startsFromTheAngleOfTheTransform() throws {
    // when: the first turn ends where it starts
    layer.play(.rotate(to: 2 * .pi).timing(.linear(duration: 4)).repeated(2))

    // then: the second one turns again
    try expectShown({ $0.transform.m12 }, [1: 1, 3: -1, 5: 1, 7: -1])
  }

  func test_repeatedForever_afterAnIntro() throws {
    // when: the passes that begin in the next second are added
    AnimationTimeline.sequence(
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 0.25))),
      layer.sequence(.opacity(to: 1).timing(.linear(duration: 0.25))).autoreversed().repeated()
    )
    .play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 0.125: 0.5, 0.25: 0, 0.375: 0.5, 0.5: 1, 0.75: 0, 0.875: 0.5, 1: 1, 1.2: 0.2])
  }

  func test_repeatedForever_notAdditiveMovesThatOverlap() throws {
    // when: the second move of a pass replaces the first one at its middle
    layer.parallel(
      .move(to: CGPoint(x: 100, y: 50)).additive(false).timing(.linear(duration: 0.4)),
      .move(to: CGPoint(x: 0, y: 50)).additive(false).timing(.linear(duration: 0.2)).delay(0.2)
    )
    .repeated()
    .play()

    // then: the next pass starts from where the last one ended
    try expectShown({ $0.position.x }, [0: 50, 0.1: 62.5, 0.199: 74.875, 0.201: 74.625, 0.3: 37.5, 0.4: 0, 0.5: 25, 0.599: 49.75, 0.601: 49.75, 0.7: 25, 0.8: 0, 0.9: 25])
  }

  func test_repeatedForever_goesOnAfterNotAdditiveMove() throws {
    // when: the passes after the second move are already added when it replaces the one that runs
    layer.parallel(
      .move(by: CGVector(dx: 10, dy: 0)).timing(.linear(duration: 0.2)).repeated(),
      .move(by: CGVector(dx: 100, dy: 0)).additive(false).timing(.linear(duration: 0.2)).delay(0.5)
    )
    .play()

    // then: the passes that are already added go on from where they would have been
    try expectShown({ $0.position.x }, [0: 50, 0.4: 70, 0.499: 74.95, 0.501: 75.5, 0.599: 124.5, 0.601: 80.05, 0.7: 85, 0.8: 90, 0.9: 95])
  }

  func test_repeatedForever_beginsWithTheOthers() {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0))),
      layer.sequence(.opacity(to: 0)).repeated()
    )
    .timing(.linear(duration: 2))
    .play()

    // then:
    let beginTimes = layer.animationKeys()?.compactMap { layer.animation(forKey: $0)?.beginTime }
    expect(beginTimes) == [Constants.startTime, Constants.startTime]
  }

  // MARK: - Animations Without a Layer

  func test_sharedTimeline_playsOnManyLayers() throws {
    // given:
    let otherLayer = CALayer()
    otherLayer.position = CGPoint(x: 10, y: 10)
    let moves = AnimationTimeline.sequence(
      .move(by: CGVector(dx: 100, dy: 0)),
      .parallel(
        .move(by: CGVector(dx: 100, dy: 0)),
        .opacity(to: 0)
      )
    )
    .timing(.linear(duration: 1))

    // when:
    AnimationTimeline.parallel(
      layer.sequence(moves),
      otherLayer.sequence(moves)
    )
    .play()

    // then: each layer moves from its own position
    expect(self.layer.position.x) == 250
    expect(otherLayer.position.x) == 210
    expect(otherLayer.opacity) == 0
    try expectShown({ $0.position.x }, [0: 50, 0.5: 100, 1.5: 200, 2: 250])
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 1: 1, 1.5: 0.5, 2: 0])
  }

  func test_play_timeline_animatesTheLayer() throws {
    // when:
    layer.play(.opacity(to: 0).timing(.linear(duration: 1)))

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 0.5: 0.5, 1: 0])
  }

  func test_play_closure_animatesTheLayer() throws {
    // when:
    layer.play {
      $0.opacity(to: 0)
      $0.parallel {
        $0.opacity(to: 1)
        $0.move(by: CGVector(dx: 100, dy: 0))
      }
    }
    .stop()
    AnimationTimeline.parallel(
      layer.sequence {
        $0.opacity(to: 0)
        $0.opacity(to: 1)
      },
      layer.parallel {
        $0.move(by: CGVector(dx: 100, dy: 0))
        $0.move(by: CGVector(dx: 0, dy: 100))
      }
    )
    .timing(.linear(duration: 1))
    .play()

    // then: it starts from where the stopped timeline would have ended
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 0.5: 0.5, 1.5: 0.5, 2: 1])
    try expectShown({ $0.position.x }, [0: 150, 0.5: 200, 1: 250])
    try expectShown({ $0.position.y }, [0: 50, 0.5: 100, 1: 150])
  }

  // MARK: - Stop

  func test_stop_showsTheModelValues() throws {
    // given:
    let playback = AnimationTimeline.sequence(
      layer.parallel(
        .move(by: CGVector(dx: 100, dy: 0)),
        .opacity(to: 0),
        .scale(to: 3)
      ),
      layer.parallel(
        .move(by: CGVector(dx: 100, dy: 0)),
        .opacity(to: 1)
      )
    )
    .timing(.linear(duration: 1))
    .play()

    // when:
    _ = try shown(\.position, at: 0.25)
    playback.stop()

    // then: the layer shows the ends of all changes, also of the ones that hadn't begun
    expect(playback.isPlaying) == false
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 250, within: 0.01))
    expect(self.layer.opacity).to(beApproximatelyEqual(to: 1, within: 0.01))
    expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 3, within: 0.01))
  }

  func test_stop_notAdditiveMove_showsTheModelValue() throws {
    // given: an additive move on top of one that isn't
    let playback = AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4))),
      layer.sequence(.move(by: CGVector(dx: 0, dy: 100)).additive(false).timing(.linear(duration: 1))).delay(1),
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 1))).delay(1.5)
    )
    .play()

    // when:
    _ = try shown(\.position, at: 1.75)
    playback.stop()

    // then:
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 175, within: 0.01))
    expect(self.layer.position.y).to(beApproximatelyEqual(to: 100, within: 0.01))
  }

  func test_stop_afterALayout_leavesTheLayerInItsPlace() throws {
    // given: a shake, and a layout by ComposeUI that puts the layer in its place while it shakes
    let playback = layer.play(
      .sequence(.move(by: CGVector(dx: 80, dy: 0)), .move(by: CGVector(dx: -160, dy: 0)), .move(by: CGVector(dx: 80, dy: 0)))
        .timing(.linear(duration: 1))
    )
    _ = try shown(\.position, at: 1.25)
    layer.animateFrame(to: CGRect(x: 5, y: 0, width: 100, height: 100), timing: .linear(duration: 0))

    // when:
    playback.stop()

    // then:
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.position) == CGPoint(x: 55, y: 50)
  }

  func test_stop_rightAfterPlay_showsTheModelValues() {
    // when: it stops before Core Animation shows anything
    layer.parallel(
      .move(by: CGVector(dx: 100, dy: 0)),
      .opacity(to: 0),
      .scale(to: 3),
      .rotate(to: 1)
    )
    .timing(.linear(duration: 1))
    .play()
    .stop()

    // then:
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.position.x) == 150
    expect(self.layer.opacity) == 0
    expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 3 * cos(1), within: 1e-9))
    expect(self.layer.transform.m12).to(beApproximatelyEqual(to: 3 * sin(1), within: 1e-9))
  }

  func test_stop_atLayerTimeOfZero_removesTheAnimation() {
    // given:
    layer.timeOffset = 0
    let playback = layer.play(.opacity(to: 0).timing(.linear(duration: 1)))

    // when:
    playback.stop()

    // then:
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.opacity) == 0
  }

  func test_stop_scaleToZero_keepsTheRotation() throws {
    // given:
    let playback = layer.parallel(
      .rotate(to: 1),
      .scale(to: 0)
    )
    .timing(.linear(duration: 1)).play()

    // when:
    _ = try shown(\.transform, at: 0.5)
    playback.stop()

    // then: the scale isn't quite 0, as a transform scaled to 0 has no rotation
    expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 0, within: 0.001))
    expect(self.value("transform.rotation.z")(self.layer)).to(beApproximatelyEqual(to: 1, within: 0.001))
  }

  func test_stop_scaleDuringTransform_showsTheModelValue() throws {
    // given:
    let playback = layer.parallel(
      .transform(to: Constants.movedTransform).timing(.linear(duration: 4)),
      .scale(to: 1).timing(.linear(duration: 1)).delay(2)
    )
    .play()

    // when:
    _ = try shown(\.transform, at: 2.5)
    playback.stop()

    // then:
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 1, within: 0.001))
    expect(self.layer.transform.m41).to(beApproximatelyEqual(to: 100, within: 0.01))
  }

  func test_stop_transformBeforeScale_showsTheModelValue() throws {
    // given: the stop comes before Core Animation shows anything, or while the scale waits for the transform
    for time in [0, 0.5] as [TimeInterval] {
      layer.timeOffset = Constants.startTime
      layer.transform = CATransform3DIdentity
      let playback = layer.play(.sequence(.transform(to: CATransform3DMakeScale(0.5, 0.5, 1)), .scale(to: 1)).timing(.linear(duration: 1)))
      if time > 0 {
        _ = try shown(\.transform, at: time)
      }

      // when:
      playback.stop()

      // then:
      expect(self.layer.animationKeys()) == nil
      expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 1, within: 0.001))
    }
  }

  func test_stop_transformsThatOverlap_showsTheModelValue() throws {
    // given: a transform with different scales before a scale, and one on top of a scale
    let transform = AnimationTimeline.transform(to: CATransform3DMakeScale(2, 3, 1))
    for (timeline, expected) in [
      (.sequence(transform, .scale(to: 1)), (1, 1)),
      (.parallel(.scale(to: 4), transform), (2, 3)),
    ] as [(AnimationTimeline, (CGFloat, CGFloat))] {
      layer.timeOffset = Constants.startTime
      layer.transform = CATransform3DIdentity
      let playback = layer.play(timeline.timing(.linear(duration: 1)))
      _ = try shown(\.transform, at: 0.5)

      // when:
      playback.stop()

      // then:
      expect(self.layer.transform.m11).to(beApproximatelyEqual(to: expected.0, within: 0.001))
      expect(self.layer.transform.m22).to(beApproximatelyEqual(to: expected.1, within: 0.001))
      expect(self.layer.transform.m33).to(beApproximatelyEqual(to: 1, within: 0.001))
    }
  }

  func test_stop_moveBeforeAnotherPlayback_leavesTheOtherChange() throws {
    for timeline in [.move(to: CGPoint(x: 200, y: 0)), .move(by: CGVector(dx: 100, dy: 0))] as [AnimationTimeline] {
      // given: a move over 4 s, and one of another playback from 1 to 3 s
      layer.removeAllAnimations()
      layer.position = .zero
      layer.timeOffset = Constants.startTime
      let playback = layer.play(.move(to: CGPoint(x: 100, y: 0)).timing(.linear(duration: 4)))
      let otherPlayback = layer.play(timeline.timing(.linear(duration: 2)).delay(1))

      // when: the first one stops halfway
      let positionBefore = try shown({ $0.position.x }, at: 2)[0]
      playback.stop()

      // then: the layer jumps by the 50 that were left, and the other one goes on to its end
      expect(positionBefore).to(beApproximatelyEqual(to: 100, within: 0.01))
      try expectShown({ $0.position.x }, [2: 150, 2.5: 175, 3: 200, 5: 200])

      // when: the other one stops too
      _ = try shown({ $0.position.x }, at: 2.5)
      otherPlayback.stop()

      // then:
      expect(self.layer.animationKeys()) == nil
      expect(self.layer.position.x).to(beApproximatelyEqual(to: 200, within: 0.01))
    }
  }

  func test_stop_moveAfterAnotherPlaybackEnded_showsTheModelValue() throws {
    // given: the other move, to a fixed value, ended before the stop
    let playback = layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)))
    layer.play(.move(to: CGPoint(x: 250, y: 50)).timing(.linear(duration: 1)))

    // when:
    let positionBefore = try shown({ $0.position.x }, at: 2)[0]
    playback.stop()

    // then:
    expect(positionBefore).to(beApproximatelyEqual(to: 200, within: 0.01))
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 250, within: 0.01))
  }

  func test_stop_transformBeforeScaleOfAnotherPlayback_keepsTheScale() throws {
    // given: the scale begins while the transform runs
    let playback = layer.play(.transform(to: Constants.movedTransform).timing(.linear(duration: 4)))
    _ = try shown(\.transform, at: 1)
    layer.play(.scale(to: 5).timing(.linear(duration: 2)))
    try expect(self.shown(\.transform.m11, at: 2)[0]).to(beApproximatelyEqual(to: 3.25, within: 0.01))

    // when:
    playback.stop()

    // then: the transform jumps to its end, and the scale goes on to its own
    try expectShown(\.transform.m11, [2: 3.25, 2.9: 4.825, 3.1: 5, 5: 5])
    try expectShown(\.transform.m41, [2: 100, 5: 100])
  }

  func test_ended_forgetsItsChanges() throws {
    // given: a timeline that ended, one that waits, and one that stopped
    layer.play(.parallel(.move(by: CGVector(dx: 100, dy: 0)), .opacity(to: 0)).timing(.linear(duration: 1)))
    _ = try shown(\.position, at: 2)
    let playback = layer.play(.cornerRadius(to: 10).timing(.linear(duration: 1)).delay(1))

    // then: only what can still show stays
    expect(self.layer.timelineChanges.changes.map(\.keyPath)) == ["cornerRadius"]
    playback.stop()
    expect(self.layer.timelineChanges.changes.count) == 0
  }

  func test_stop_afterItsAnimationsWereRemoved_leavesTheLayer() throws {
    // given: a timeline whose animations the app removed
    let playback = layer.play(.parallel(.move(by: CGVector(dx: 100, dy: 0)), .opacity(to: 0.5)).timing(.linear(duration: 4)))
    _ = try shown(\.position, at: 1)
    layer.removeAllAnimations()

    // when:
    playback.stop()

    // then:
    expect(self.layer.position) == CGPoint(x: 150, y: 50)
    expect(self.layer.opacity) == 0.5
  }

  func test_stop_duringAnimationOfComposeUI_removesOnlyItsOwnPart() throws {
    // given: a timeline whose property ComposeUI animates too
    let playback = layer.play(.cornerRadius(to: 10).timing(.linear(duration: 4)))
    _ = try shown(\.cornerRadius, at: 1)
    layer.animate(keyPath: "cornerRadius", to: 20, timing: .linear(duration: 4))

    // when:
    playback.stop()

    // then: the layer jumps by the 7.5 that the timeline had left, and the other animation goes on
    try expectShown(\.cornerRadius, [1: 10, 2: 12.5, 3: 15, 5: 20, 6: 20])
  }

  func test_stop_moveBeforeAutoreversedMoveOfAnotherPlayback_goesBackToTheModelValue() throws {
    // given:
    let playback = layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)))
    layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 2)).autoreversed().repeated(2))

    // when:
    try expectShown({ $0.position.x }, [1: 125])
    playback.stop()

    // then: every pass goes back to where the first move would have ended
    try expectShown({ $0.position.x }, [1: 200, 2: 250, 3: 200, 4: 150, 5: 200, 6: 250, 8: 150, 9: 150])
  }

  func test_stop_moveBeforeExplicitFromOfAnotherPlayback_leavesTheOtherChange() throws {
    // given:
    let playback = layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)))
    layer.play(.move(from: CGPoint(x: 250, y: 50), to: CGPoint(x: 350, y: 50)).timing(.linear(duration: 1)).delay(3))
    try expectShown({ $0.position.x }, [2: 100])

    // when:
    playback.stop()

    // then: the layer shows the end of the first move until the other one begins
    try expectShown({ $0.position.x }, [2: 150, 2.999: 150, 3.001: 250.1, 3.5: 300, 4: 350, 5: 350])
  }

  func test_stop_rotation_keepsScaleWithoutDurationThatWaits() throws {
    // given:
    layer.play(.sequence(.scale(to: 2).timing(.linear(duration: 2)), .scale(to: 5).timing(.linear(duration: 0))))
    let playback = layer.play(.rotate(to: 2).timing(.linear(duration: 4)))
    try expectShown(value("transform.scale.x"), [1: 1.5])

    // when:
    playback.stop()

    // then:
    try expectShown(value("transform.scale.x"), [1.5: 1.75, 1.999: 2, 2.001: 5, 3: 5])
  }

  func test_stop_withALayerThatIsGone() throws {
    // given:
    var playback: AnimationTimeline.Playback?
    weak var weakLayer: CALayer?
    autoreleasepool {
      let otherLayer = CALayer()
      weakLayer = otherLayer
      playback = AnimationTimeline.parallel(
        otherLayer.sequence(.opacity(to: 0)),
        layer.sequence(.opacity(to: 0))
      )
      .timing(.linear(duration: 1))
      .play()
    }
    CATransaction.flush()
    expect(weakLayer) == nil

    // when:
    _ = try shown(\.opacity, at: 0.5)
    playback?.stop()

    // then: it removes the animation of the other layer
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.opacity) == 0
  }

  func test_stop_duringAnotherAnimationOfOneAxis() throws {
    // given:
    let otherAnimation = CABasicAnimation(keyPath: "position.x")
    otherAnimation.fromValue = CGFloat(-80)
    otherAnimation.toValue = CGFloat(0)
    otherAnimation.isAdditive = true
    otherAnimation.duration = 1
    otherAnimation.beginTime = Constants.startTime
    layer.add(otherAnimation, forKey: "other")
    let playback = layer.play(.move(by: CGVector(dx: 0, dy: 100)).timing(.linear(duration: 1)))

    // when:
    try expect(self.shown(\.position, at: 0.5)[0]) == CGPoint(x: 10, y: 100)
    playback.stop()

    // then: the other one goes on
    try expect(self.shown(\.position, at: 0.5)[0]) == CGPoint(x: 10, y: 150)
  }

  func test_stop_animationOfNamedSublayer_leavesTheSublayer() {
    // given: another animation of the same key path
    let sublayer = CALayer()
    sublayer.name = "badge"
    layer.addSublayer(sublayer)
    let otherAnimation = CABasicAnimation(keyPath: "sublayers.badge.opacity")
    otherAnimation.fromValue = 0
    otherAnimation.toValue = 1
    otherAnimation.duration = 4
    let playback = layer.play(.keyPath("sublayers.badge.opacity", to: Float(0)).timing(.linear(duration: 1)))
    layer.add(otherAnimation, forKey: "other")

    // when:
    playback.stop()

    // then:
    expect(sublayer.superlayer) === layer
    expect(self.layer.animationKeys()) == ["other"]
  }

  func test_stop_leavesOtherAnimations() throws {
    // given: another additive move that has 40 left at 0.5
    let otherAnimation = CABasicAnimation(keyPath: "position")
    otherAnimation.fromValue = CGPoint(x: -80, y: 0)
    otherAnimation.toValue = CGPoint.zero
    otherAnimation.isAdditive = true
    otherAnimation.duration = 1
    otherAnimation.beginTime = Constants.startTime
    layer.add(otherAnimation, forKey: "other")
    let playback = layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 1)))

    // when:
    try expectShown({ $0.position.x }, [0.5: 60])
    playback.stop()

    // then:
    expect(self.layer.animationKeys()) == ["other"]
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 150, within: 0.01))
    try expectShown({ $0.position.x }, [0.5: 110, 1: 150])
  }

  // MARK: - View

  func test_viewLayer_updatesView() {
    // given:
    let view = View(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    #if canImport(AppKit)
    view.wantsLayer = true
    #endif
    window.contentView().addSubview(view)

    // when:
    view.unsafeLayer.parallel(
      .frame(to: CGRect(x: 10, y: 20, width: 30, height: 40)),
      .opacity(to: 0.5)
    )
    .play()

    // then:
    expect(view.frame) == CGRect(x: 10, y: 20, width: 30, height: 40)
  }

  func test_viewLayer_opacityPastTheRange_returnsToTheStart() {
    // given:
    let view = View()
    #if canImport(AppKit)
    view.wantsLayer = true
    #endif
    window.contentView().addSubview(view)
    view.unsafeLayer.animate(keyPath: "opacity", to: Float(0.2), timing: .linear(duration: 0))

    // when: the longer fade is undone first, which takes the sum past 1
    view.unsafeLayer.play(.parallel(.opacity(to: 0).timing(.linear(duration: 2)), .opacity(to: 1).timing(.linear(duration: 1))).autoreversed())

    // then:
    #if canImport(AppKit)
    expect(view.alphaValue).to(beApproximatelyEqual(to: 0.2, within: 1e-6))
    #else
    expect(view.alpha).to(beApproximatelyEqual(to: 0.2, within: 1e-6))
    #endif
    expect(view.unsafeLayer.opacity).to(beApproximatelyEqual(to: 0.2, within: 1e-6))
  }

  // MARK: - Additive

  func test_additive_numbers_addUp() throws {
    // given: changes that begin while others of the same property run
    let timelines: [(AnimationTimeline, AnimationTimeline, (CALayer) -> CGFloat, start: CGFloat, middle: CGFloat, end: CGFloat)] = [
      (.anchorPoint(to: CGPoint(x: 4, y: 0)), .anchorPoint(to: CGPoint(x: 8, y: 0)), { $0.anchorPoint.x }, 0, 4, 8),
      (.borderWidth(to: 4), .borderWidth(to: 8), \.borderWidth, 0, 4, 8),
      (.cornerRadius(to: 4), .cornerRadius(to: 8), \.cornerRadius, 0, 4, 8),
      (.shadow(opacity: 0.4), .shadow(opacity: 0.8), { CGFloat($0.shadowOpacity) }, 0, 0.4, 0.8),
      (.shadow(radius: 4), .shadow(radius: 8), \.shadowRadius, 0, 4, 8),
      (.shadow(offset: CGSize(width: 4, height: 0)), .shadow(offset: CGSize(width: 8, height: 0)), \.shadowOffset.width, 0, 4, 8),
      (.rotate(to: 0.4), .rotate(to: 0.8), value("transform.rotation.z"), 0, 0.4, 0.8),
      (.scale(to: 5), .scale(to: 9), value("transform.scale.x"), 1, 5, 9),
    ]
    layer.anchorPoint = .zero
    layer.shadowRadius = 0
    layer.shadowOffset = .zero

    for (first, second, value, start, middle, end) in timelines {
      // when:
      layer.timeOffset = Constants.startTime
      layer.play(.parallel(first.timing(.linear(duration: 4)), second.timing(.linear(duration: 4)).delay(2)))

      // then: the first one goes on under the second one
      let half = (middle - start) / 2
      try expectShown(value, [0: start, 2: start + half, 3: start + half * 1.5 + (end - middle) / 4, 4: middle + (end - middle) / 2, 6: end, 7: end])
    }
  }

  func test_additive_opacity_beginsInThePast() throws {
    // when: a change is made two seconds late
    let animator = AnimationTimeline.LayerAnimator(startTime: CACurrentMediaTime())
    let change = AnimationTimeline.PropertyChange(keyPath: "opacity", to: 0.0)
    _ = animator.animate(change, on: layer, timing: .timingFunction(4, CAMediaTimingFunction(name: .linear)), at: -2)
    animator.addMoves()

    // then: it's as far as if it had begun on time
    try expectShown({ CGFloat($0.opacity) }, [0: 0.5, 1: 0.25, 2: 0])
  }

  func test_additive_opacity_staysInRange() throws {
    // when: a layer that fades out comes back
    layer.play(
      .parallel(
        .opacity(to: 0).timing(.linear(duration: 4)),
        .opacity(to: 1).timing(.linear(duration: 1)).delay(2)
      )
    )

    // then: both fades add up
    try expectShown(drawnOpacity, [0: 1, 2: 0.5, 2.25: 0.6875, 2.5: 0.875, 3: 1, 3.5: 1, 4: 1, 5: 1])
    expect(self.layer.opacity) == 1
  }

  func test_additive_opacity_afterOneOfTwoEnds_theOtherGoesOn() throws {
    // given: two fades that add up, one of which has ended
    layer.play(
      .parallel(
        .opacity(to: 0).timing(.linear(duration: 4)),
        .opacity(to: 0.5).timing(.linear(duration: 1))
      )
    )
    _ = try shown(\.opacity, at: 2)

    // when: another timeline plays, which forgets the changes that ended
    layer.play(.move(by: CGVector(dx: 100, dy: 0)))

    // then: the other fade doesn't jump to its end
    try expectShown(drawnOpacity, [2: 1, 3: 0.75, 4: 0.5, 5: 0.5])
  }

  func test_additive_opacity_ofTwoPlaybacks() throws {
    // given: a fade, and one that waits
    layer.play(.sequence(.opacity(to: 0.5).timing(.linear(duration: 2)), .delay(2), .opacity(to: 1).timing(.linear(duration: 2))))
    try expectShown({ CGFloat($0.opacity) }, [1: 0.75])

    // when:
    layer.play(.opacity(to: 0.6).timing(.linear(duration: 4)))

    // then: all three add up
    try expectShown({ CGFloat($0.opacity) }, [1: 0.75, 2: 0.4, 3: 0.3, 4: 0.2, 5: 0.35, 6: 0.6, 7: 0.6])
  }

  func test_additive_opacity_addsToAnimationsOfOthers() throws {
    // given: an app's animation that adds to a fade of ComposeUI, both at their middle
    layer.opacity = 0
    layer.animate(keyPath: "opacity", to: Float(1), timing: .linear(duration: 4))
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = -0.4
    animation.toValue = 0
    animation.isAdditive = true
    animation.duration = 4
    animation.beginTime = Constants.startTime
    layer.add(animation, forKey: "additive")
    try expectShown({ CGFloat($0.opacity) }, [2: 0.3])

    // when:
    let playback = layer.play(.opacity(to: 0.1).timing(.linear(duration: 4)))

    // then: it starts from what the layer shows, and the others go on under it
    try expectShown({ CGFloat($0.opacity) }, [2: 0.3, 3: 0.425, 4: 0.55, 5: 0.325, 6: 0.1, 7: 0.1])

    // when:
    _ = try shown(\.opacity, at: 4)
    playback.stop()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [4: 0.1, 6: 0.1])
  }

  func test_additive_cornerRadius_takesOverAnimationThatDoesNotEndAtTheValue() throws {
    // given: an app's endless animation at its middle
    let animation = CABasicAnimation(keyPath: "cornerRadius")
    animation.fromValue = 0
    animation.toValue = 10
    animation.duration = 4
    animation.repeatCount = .infinity
    animation.beginTime = Constants.startTime - 2
    layer.add(animation, forKey: "loop")

    // when:
    layer.play(.cornerRadius(to: 20).timing(.linear(duration: 2)))

    // then: it can't add up, so the change starts from what the layer shows
    expect(self.layer.animation(forKey: "loop")) == nil
    try expectShown(\.cornerRadius, [0: 5, 1: 12.5, 2: 20, 3: 20])
  }

  func test_additive_borderWidth_takesOverAnimationThatReplaces() throws {
    // given: two of an app's animations at their middle, one of which adds to the other
    for (from, to, isAdditive) in [(0, 10, false), (4, 0, true)] {
      let animation = CABasicAnimation(keyPath: "borderWidth")
      animation.fromValue = from
      animation.toValue = to
      animation.isAdditive = isAdditive
      animation.duration = 4
      animation.beginTime = Constants.startTime - 2
      layer.add(animation, forKey: "borderWidth-\(isAdditive)")
    }

    // when:
    layer.play(.borderWidth(to: 20).timing(.linear(duration: 2)))

    // then:
    try expectShown(\.borderWidth, [0: 7, 1: 13.5, 2: 20, 3: 20])
  }

  func test_additive_sumPastTheRange_endsInRange() throws {
    // when: the way back of a change adds to another change, to an opacity of 2 and a radius of -10
    layer.play(
      .parallel(
        .parallel(.opacity(to: 0), .cornerRadius(to: 10)).timing(.linear(duration: 1)).autoreversed(),
        .parallel(.opacity(to: 1), .cornerRadius(to: 0)).timing(.linear(duration: 1)).delay(0.5)
      )
    )

    // then:
    expect(self.layer.opacity) == 1
    expect(self.layer.cornerRadius) == 0
    try expectShown({ CGFloat($0.opacity) }, [0.5: 0.5, 1: 0.5, 1.25: 0.75, 1.5: 1, 2: 1, 3: 1])
    try expectShown(\.cornerRadius, [0.5: 5, 1: 5, 1.25: 2.5, 1.5: 0, 2: 0, 3: 0])

    // when: it changes again
    layer.play(.opacity(to: 0).timing(.linear(duration: 1)))

    // then: it starts from the value that the layer shows
    try expectShown({ CGFloat($0.opacity) }, [3: 1, 3.5: 0.5, 4: 0])
  }

  func test_additive_sumBelowZero_endsAtZero() {
    layer.borderWidth = 0
    layer.shadowRadius = 0
    layer.bounds.size = .zero

    // when: the way back of a change adds to another change, to -10
    layer.play(
      .parallel(
        .parallel(.borderWidth(to: 10), .shadow(radius: 10), .resize(to: CGSize(width: 10, height: 10))).timing(.linear(duration: 1)).autoreversed(),
        .parallel(.borderWidth(to: 0), .shadow(radius: 0), .resize(to: .zero)).timing(.linear(duration: 1)).delay(0.5)
      )
    )

    // then:
    expect(self.layer.borderWidth) == 0
    expect(self.layer.shadowRadius) == 0
    expect(self.layer.bounds.size) == .zero
  }

  func test_repeated_sumPastTheRange_looksTheSameEachTime() throws {
    // the way back of a change adds to another change, to an opacity of 2, each time
    let pulse = AnimationTimeline.parallel(
      .opacity(to: 0).timing(.linear(duration: 1)).autoreversed(),
      .opacity(to: 1).timing(.linear(duration: 1)).delay(0.5)
    )

    for isOtherRunning in [false, true] {
      // given: another timeline can animate the opacity at the same time
      layer.timeOffset = Constants.startTime
      let other = isOtherRunning ? layer.play(.opacity(to: 1).timing(.linear(duration: 20))) : nil

      // when:
      let playback = layer.play(pulse.repeated(3))

      // then: each time starts from the 1 that the layer shows, and ends there
      for start in [0, 2, 4] as [TimeInterval] {
        for (time, expected) in [(0.25, 0.75), (0.5, 0.5), (1, 0.5), (1.25, 0.75), (1.5, 1), (1.75, 1)] as [(TimeInterval, CGFloat)] {
          let opacity = try drawnOpacity(shown({ $0 }, at: start + time)[0])
          expect(opacity, "\(time) from \(start)").to(beApproximatelyEqual(to: expected, within: 0.01))
        }
      }
      expect(self.layer.opacity) == 1
      playback.stop()
      other?.stop()
    }
  }

  func test_repeatedForever_besideAChangeThatWaits_goesToItsOwnValue() throws {
    for property in RangedProperty.all {
      // given:
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      property.set(layer, 0.2)

      // when: the third pulse is added later than the change that waits
      let playback = layer.play(
        .parallel(
          property.change(0.4).timing(.linear(duration: 0.3)).autoreversed().repeated(),
          property.change(0.9).timing(.linear(duration: 1)).delay(5)
        )
      )
      let thirdPulseTime = Constants.startTime + 1.2
      expect(self.layer.timelineChanges.changes.contains { abs($0.beginTime - thirdPulseTime) < 0.01 }).toEventually(beTrue(), timeout: 5)

      // then: it's like the first one
      try expectShown(property.value, [0.15: 0.3, 0.3: 0.4, 1.2: 0.2, 1.35: 0.3, 1.5: 0.4])
      playback.stop()
    }
  }

  func test_repeatedForever_besideChangesThatWaitAndPassTheRange_goesToItsOwnValue() throws {
    // given:
    layer.opacity = 1

    // when: the changes that wait add up to an opacity of 2
    let playback = layer.play(
      .parallel(
        .opacity(to: 0.5).timing(.linear(duration: 0.3)).autoreversed().repeated(),
        .parallel(
          .opacity(to: 0).timing(.linear(duration: 1)).autoreversed(),
          .opacity(to: 1).timing(.linear(duration: 1)).delay(0.5)
        )
        .delay(6)
      )
    )
    let thirdPulseTime = Constants.startTime + 1.2
    expect(self.layer.timelineChanges.changes.contains { abs($0.beginTime - thirdPulseTime) < 0.01 }).toEventually(beTrue(), timeout: 5)

    // then: the third pulse is like the first one
    try expectShown({ CGFloat($0.opacity) }, [0.15: 0.75, 0.3: 0.5, 1.2: 1, 1.35: 0.75, 1.5: 0.5])
    playback.stop()
  }

  func test_repeatedForever_toOtherSizes_besideAChangeThatWaits_looksLikeACountedRepeat() throws {
    // when: the layer gets smaller in each round, and a change to nothing waits
    let playback = layer.play(
      .parallel(
        .resize(by: CGSize(width: -10, height: 0)).timing(.linear(duration: 0.5)).repeated(),
        .resize(to: CGSize(width: 0, height: 100)).timing(.linear(duration: 1)).delay(6)
      )
    )
    let fourthRoundTime = Constants.startTime + 1.5
    expect(self.layer.timelineChanges.changes.contains { abs($0.beginTime - fourthRoundTime) < 0.01 }).toEventually(beTrue(), timeout: 5)

    // then:
    try expectShown(\.bounds.width, [0.5: 90, 1: 80, 1.5: 70, 2: 60])
    playback.stop()
  }

  func test_additive_stop_overlappingOpacities() throws {
    // given: two playbacks that overlap
    layer.opacity = 0
    let first = layer.play(.opacity(to: 1).timing(.linear(duration: 4)))
    let second = layer.play(.opacity(to: 0.5).timing(.linear(duration: 4)).delay(1))
    try expectShown({ CGFloat($0.opacity) }, [2: 0.375])

    // when: the first one stops
    first.stop()

    // then: the opacity jumps by what the first one had left, and the second one goes on to its end
    try expectShown({ CGFloat($0.opacity) }, [2: 0.875, 3.5: 0.6875, 5: 0.5, 6: 0.5])

    // when:
    _ = try shown(\.opacity, at: 3.5)
    second.stop()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [3.5: 0.5, 5: 0.5])
  }

  func test_additive_stop_removesOnlyItsOwnPart() throws {
    // given: changes that go up, and ones of another playback that go back down
    layer.opacity = 0
    layer.shadowOpacity = 0
    let up = layer.play(.parallel(.opacity(to: 1), .shadow(opacity: 1), .cornerRadius(to: 20)).timing(.linear(duration: 4)))
    layer.play(.parallel(.opacity(to: 0), .shadow(opacity: 0), .cornerRadius(to: 0)).timing(.linear(duration: 4)).delay(2))
    let values: [(CALayer) -> CGFloat] = [{ CGFloat($0.opacity) }, { CGFloat($0.shadowOpacity) }, { $0.cornerRadius / 20 }]
    for value in values {
      try expectShown(value, [2: 0.5, 3: 0.5])
    }

    // when: the changes up stop
    up.stop()

    // then: the values jump by what the changes up had left, and the changes down go on
    for value in values {
      expect(value(self.layer)) == 0
      try expectShown(value, [3: 0.75, 4: 0.5, 5: 0.25, 6: 0, 7: 0])
    }

    // when: they change again before the changes down end
    _ = try shown(\.opacity, at: 4)
    layer.play(.parallel(.opacity(to: 1), .shadow(opacity: 1), .cornerRadius(to: 20)).timing(.linear(duration: 4)))

    // then: they end at the new values
    for value in values {
      expect(value(self.layer)) == 1
      try expectShown(value, [4: 0.5, 5: 0.5, 5.999: 0.5, 6.001: 0.5, 8: 1, 9: 1])
    }
  }

  func test_additive_stop_leavesOpacityAtMostOne() throws {
    // given: a fade out, and a fade in of another playback
    let fadeOut = layer.play(.opacity(to: 0).timing(.linear(duration: 4)))
    layer.play(.opacity(to: 1).timing(.linear(duration: 4)).delay(2))

    // when:
    try expectShown({ CGFloat($0.opacity) }, [3: 0.5])
    fadeOut.stop()

    // then: the fade in goes on to 1
    expect(self.layer.opacity) == 1
    try expectShown({ CGFloat($0.opacity) }, [3: 0.25, 4: 0.5, 5: 0.75, 6: 1, 7: 1])
  }

  func test_additive_stop_afterAnotherPlaybackTookOver_leavesTheLayer() throws {
    // given: fades with one that isn't additive, which another playback takes over
    let first = layer.play(
      .parallel(
        .opacity(to: 0.2).timing(.linear(duration: 4)),
        .opacity(to: 0.8).additive(false).timing(.linear(duration: 1)).delay(2)
      )
    )
    layer.play(.opacity(to: 0.7).timing(.linear(duration: 4)))
    try expectShown({ CGFloat($0.opacity) }, [1: 0.925, 2: 0.85, 3: 0.775, 4: 0.7, 5: 0.7])

    // when:
    _ = try shown(\.opacity, at: 1)
    first.stop()

    // then: the other fade goes on
    try expectShown({ CGFloat($0.opacity) }, [1: 0.925, 2: 0.85, 4: 0.7, 5: 0.7])
  }

  func test_additive_stop_pastTheRange() throws {
    // given: fades that add up to more than 1
    let playback = layer.play(
      .parallel(
        .opacity(to: 0).timing(.linear(duration: 4)),
        .opacity(to: 1).timing(.linear(duration: 1)).delay(2)
      )
    )
    try expectShown(drawnOpacity, [3: 1])

    // when:
    playback.stop()

    // then:
    expect(self.layer.opacity) == 1
  }

  func test_additive_opacity_jumpDuringFade() throws {
    // when: a change without a duration, and one with an explicit start, during another one
    layer.opacity = 0
    layer.play(
      .parallel(
        .opacity(to: 0.4).timing(.linear(duration: 4)),
        .opacity(to: 0.6).timing(.linear(duration: 0)).delay(1),
        .opacity(from: 0.4, to: 0.8).timing(.linear(duration: 1)).delay(2)
      )
    )

    // then: they add up
    try expectShown({ CGFloat($0.opacity) }, [0.999: 0.1, 1.001: 0.3, 1.999: 0.4, 2.001: 0.2, 2.5: 0.45, 3: 0.7, 4: 0.8, 5: 0.8])
  }

  func test_additive_opacity_notAdditiveOneInBetween() throws {
    // given: a fade of another playback that goes on
    layer.play(.opacity(to: 0.6).timing(.linear(duration: 4)))
    layer.play(
      .parallel(
        .opacity(to: 0.2).timing(.linear(duration: 4)),
        .opacity(to: 0.4).timing(.linear(duration: 1)).delay(1).additive(false)
      )
    )

    // then: the change that replaces takes over all animations of the property at the start
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 1: 0.8, 1.5: 0.6, 2: 0.4, 4: 0.4])
  }

  func test_additive_opacity_duringNotAdditiveOne_replacesIt() throws {
    // given: a change that replaces the playback's first one while a change of another playback runs
    layer.play(
      .parallel(
        .opacity(to: 0.6).timing(.linear(duration: 4)),
        .opacity(to: 0.8).additive(false).timing(.linear(duration: 1)).delay(2)
      )
    )
    try expectShown({ CGFloat($0.opacity) }, [1: 0.9])

    // when:
    layer.play(.opacity(to: 0.4).timing(.linear(duration: 4)))

    // then: it starts from what the layer shows, and the first playback's changes don't go on
    try expectShown({ CGFloat($0.opacity) }, [1: 0.9, 2: 0.775, 2.5: 0.7125, 3: 0.65, 4: 0.525, 5: 0.4, 6: 0.4])
  }

  func test_additive_opacity_repeatedForever_overlapsItself() throws {
    // when: each pass overlaps the next one of another loop
    layer.opacity = 0
    layer.play(.opacity(to: 0.5).timing(.linear(duration: 1)).autoreversed().repeated())
    layer.play(.sequence(.opacity(to: 0.25), .opacity(to: 0)).timing(.linear(duration: 0.5)).repeated())

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 0, 0.5: 0.5, 1: 0.5])
  }

  func test_additive_doubledScale_keepsTheRotation() throws {
    // the first change alone takes the scale to 0 or below
    for scale in [2, 3] as [CGFloat] {
      // given:
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.setValue(0.5, forKeyPath: "transform.rotation.z")

      // when:
      layer.play(.sequence(.scale(to: scale), .scale(to: 1)).timing(.linear(duration: 1)).delay(1))

      // then:
      let middle = (1 + scale) / 2
      try expectShown(value("transform.scale.x"), [0: 1, 1: 1, 1.5: middle, 2: scale, 2.5: middle, 3: 1])
      try expectShown(value("transform.rotation.z"), [0: 0.5, 1: 0.5, 1.5: 0.5, 2: 0.5, 3: 0.5])
    }
  }

  func test_autoreversed_fullTurnDuringTransform_turnsBack() throws {
    // when: a rotation next to a whole transform, which replace each other
    layer.parallel(
      .transform(to: CATransform3DMakeTranslation(100, 0, 0)).timing(.linear(duration: 1)),
      .rotate(to: 2 * .pi).timing(.linear(duration: 4)).delay(1)
    )
    .autoreversed()
    .play()

    // then:
    try expectShown(value("transform.rotation.z"), [2: .pi / 2, 4: -.pi / 2, 6: -.pi / 2, 8: .pi / 2])
  }

  func test_additive_innermostWins() throws {
    // when:
    layer.play(.borderWidth(to: 4).timing(.linear(duration: 4)))
    layer.play(.borderWidth(to: 8).timing(.linear(duration: 4)).delay(2).additive().additive(false))

    // then: the second change adds up
    try expectShown(\.borderWidth, [2: 2, 4: 6, 6: 8])
  }

  func test_additive_color_replaces() throws {
    // when: a color can't add up
    layer.play(
      .parallel(
        .color(from: Color(white: 0, alpha: 1), to: Color(white: 1, alpha: 1)).timing(.linear(duration: 4)),
        .color(to: Color(white: 0, alpha: 1)).timing(.linear(duration: 1)).delay(2)
      )
      .additive()
    )

    // then:
    try expectShown({ $0.backgroundColor?.components?.first ?? .nan }, [2: 0.5, 2.5: 0.25, 3: 0, 4: 0])
  }

  func test_moveBy_withFrom() throws {
    // when:
    layer.play(.parallel(.move(from: CGPoint(x: 200, y: 50), by: CGVector(dx: 100, dy: 0)), .resize(from: CGSize(width: 50, height: 100), by: CGSize(width: 10, height: 0))).timing(.linear(duration: 1)))

    // then:
    try expectShown({ $0.position.x }, [0: 200, 0.5: 250, 1: 300])
    try expectShown({ $0.bounds.width }, [0: 50, 0.5: 55, 1: 60])
  }

  // MARK: - Steps Past the Limits

  func test_autoreversed_overlappingOpacities_goBackTheSameWay() throws {
    // when: the longer fade is undone first, which takes the sum past 1
    layer.opacity = 0.2
    layer.play(
      .parallel(
        .opacity(to: 0).timing(.linear(duration: 2)),
        .opacity(to: 1).timing(.linear(duration: 1))
      )
      .autoreversed()
    )

    // then: the way back mirrors the way forward
    try expectShown(drawnOpacity, [0.5: 0.65, 1: 1, 1.5: 1, 2: 1, 2.5: 1, 3: 1, 3.5: 0.65, 4: 0.2, 5: 0.2])
  }

  func test_autoreversed_overlappingScales_keepTheRotation() throws {
    for (first, second, delay) in [(2, 1, 0), (2, 1, 0.25), (1.5, 0.5, 0), (3, 0, 0)] as [(CGFloat, CGFloat, TimeInterval)] {
      // given:
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.transform = CATransform3DMakeRotation(0.5, 0, 0, 1)

      // when: the longer scale is undone first, which takes the sum to 0 or near it
      layer.play(
        .parallel(
          .scale(to: first).timing(.linear(duration: 2)),
          .scale(to: second).timing(.linear(duration: 1)).delay(delay)
        )
        .autoreversed()
      )

      // then: the transform is the one at the start
      let message = "\(first) and \(second) after \(delay)"
      expect(self.layer.transform.m11, message).to(beApproximatelyEqual(to: cos(0.5), within: 1e-4))
      expect(self.layer.transform.m12, message).to(beApproximatelyEqual(to: sin(0.5), within: 1e-4))
      try expectShown(value("transform.rotation.z"), [0.5: 0.5, 2: 0.5, 3.5: 0.5, 4: 0.5, 5: 0.5])
    }
  }

  func test_resizeBy_pastZero_growsFromZero() throws {
    // given:
    let steps = AnimationTimeline.sequence(.resize(by: CGSize(width: -40, height: 0)), .resize(by: CGSize(width: 10, height: 0))).timing(.linear(duration: 1))
    for (timeline, end) in [(steps, 10), (steps.autoreversed(), 20)] as [(AnimationTimeline, CGFloat)] {
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.bounds.size.width = 20

      // when:
      layer.play(timeline)

      // then: a width stops at 0, so the next step starts from there
      expect(self.layer.bounds.width) == end
      try expectShown({ $0.bounds.width }, [0.5: 10, 1: 0, 1.5: 5, 2: 10, 5: end])
    }
  }

  func test_resizeBy_pastZero_replacing_growsFromZero() throws {
    // given:
    layer.bounds = CGRect(x: 0, y: 0, width: 20, height: 20)

    // when:
    layer.play(
      .sequence(.resize(by: CGSize(width: -40, height: 0)), .resize(by: CGSize(width: 10, height: 0)))
        .additive(false)
        .timing(.linear(duration: 1))
    )

    // then:
    expect(self.layer.bounds) == CGRect(x: 0, y: 0, width: 10, height: 20)
    try expectShown({ $0.bounds.width }, [0.5: 10, 1: 0, 1.5: 5, 2: 10])
  }

  func test_autoreversed_sizeAndWidth_returnToTheStart() throws {
    let width = AnimationTimeline.keyPath("bounds.size.width", to: CGFloat(0)).additive().timing(.linear(duration: 1))
    let others: KeyValuePairs<String, AnimationTimeline> = [
      "size": .resize(to: CGSize(width: 100, height: 100)),
      "width": .keyPath("bounds.size.width", to: CGFloat(100)).additive(),
    ]
    for (name, other) in others {
      // given:
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.bounds.size.width = 20

      // when:
      layer.play(.parallel(other.timing(.linear(duration: 2)), width).autoreversed())

      // then:
      expect(self.layer.bounds.width, name) == 20
      try expectShown({ $0.bounds.width }, [5: 20])
    }
  }

  func test_keyPathOfAPart_duringAMoveThatReplaces_goesToItsValue() throws {
    // given: a whole position that runs
    layer.position = .zero
    layer.play(.move(to: CGPoint(x: 100, y: 100)).additive(false).timing(.linear(duration: 1)))
    try expectShown({ $0.position.x }, [0.5: 50])

    // when: its x changes
    layer.play(.keyPath("position.x", to: CGFloat(200)).additive().timing(.linear(duration: 0.2)))

    // then:
    try expectShown({ $0.position.x }, [0.5: 50, 0.6: 125, 0.7: 200, 0.9: 200, 2: 200])
    try expectShown({ $0.position.y }, [0.6: 60, 2: 100])
  }

  func test_rotate_backPastHalfATurn_turnsBack() throws {
    for angle in [0.5, 1, -1, 1.5, 2, -3].map({ $0 * .pi }) as [CGFloat] {
      // given: a rotation that has run for a quarter of its time
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.transform = CATransform3DIdentity
      layer.play(.rotate(to: angle).timing(.linear(duration: 4)))
      _ = try shown(\.zPosition, at: 1)

      // when: it goes back
      layer.play(.rotate(to: 0).timing(.linear(duration: 4)))

      // then: it turns as far as a move with the same numbers goes, and back the same way
      for (time, part) in [(1, 0.25), (2, 0.25), (3, 0.25), (4, 0.25), (4.5, 0.125), (5, 0), (6, 0)] as [(TimeInterval, CGFloat)] {
        let shownAngle = try shown(value("transform.rotation.z"), at: time)[0]
        expect((shownAngle - part * angle).remainder(dividingBy: 2 * .pi), "\(angle) at \(time)").to(beApproximatelyEqual(to: 0, within: 0.01))
      }
    }
  }

  func test_rotate_manyTimes_turnsLikeAMove() throws {
    layer.position.x = 0
    for (time, angle) in [(0, 1.5), (1, -1), (2, 2.5), (3, 0)] as [(TimeInterval, CGFloat)] {
      // when: a rotation past half a turn and a move with the same number begin while the others run
      _ = try shown(\.zPosition, at: time)
      layer.play(.parallel(.rotate(to: angle * .pi), .move(to: CGPoint(x: angle * .pi, y: 50))).timing(.linear(duration: 4)))

      // then: they go the same way
      for laterTime in [time, time + 0.5, time + 1, time + 3, time + 5] {
        let (shownAngle, x) = try shown({ ($0.value(forKeyPath: "transform.rotation.z") as? CGFloat ?? .nan, $0.position.x) }, at: laterTime)[0]
        expect((shownAngle - x).remainder(dividingBy: 2 * .pi), "\(angle) at \(laterTime)").to(beApproximatelyEqual(to: 0, within: 0.01))
      }
    }
  }

  func test_rotate_afterSomethingElseSetTheAngle_startsFromIt() throws {
    // given: a rotation past half a turn that runs
    layer.play(.rotate(to: 1.5 * .pi).timing(.linear(duration: 4)))
    _ = try shown(\.zPosition, at: 1)

    // when: the angle is set, and then it goes back
    layer.transform = CATransform3DMakeRotation(0.5, 0, 0, 1)
    layer.play(.rotate(to: 0).timing(.linear(duration: 1)))

    // then: it ends at 0
    expect(self.layer.transform.m12).to(beApproximatelyEqual(to: 0, within: 1e-6))
    try expectShown({ $0.transform.m12 }, [5: 0])
  }

  func test_rotate_backDuringTheLastOfManyTurns_turnsBackToTheStartOfThatTurn() throws {
    for timeline in [.rotate(from: 0, to: 2 * .pi), .rotate(to: 2 * .pi)] as [AnimationTimeline] {
      // given: three turns
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.transform = CATransform3DIdentity
      layer.play(timeline.timing(.linear(duration: 1)).repeated(3))

      // when: it goes back in the middle of the last one
      try expectTurned([2.5: 0.5])
      layer.play(.rotate(to: 0).timing(.linear(duration: 1)))

      // then: the rest of the turn adds to the way back, which is one turn
      try expectTurned([2.6: 0.5, 2.75: 0.5, 3: 0.5, 3.25: 0.25, 3.5: 0])
    }
  }

  func test_rotate_backDuringAScale_turnsBack() throws {
    for scale in [1.1, 2, 3] as [CGFloat] {
      // given: a rotation past half a turn, and a scale that changes the numbers of the transform
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.transform = CATransform3DIdentity
      layer.play(.rotate(to: 5.5).timing(.linear(duration: 4)))
      _ = try shown(\.zPosition, at: 1)
      layer.play(.scale(to: scale).timing(.linear(duration: 4)))

      // when: it goes back
      _ = try shown(\.zPosition, at: 2)
      layer.play(.rotate(to: 0).timing(.linear(duration: 2)))

      // then:
      try expectTurned([2: 0.5 * 5.5 / (2 * .pi), 3: 0.25 * 5.5 / (2 * .pi), 4: 0])
    }
  }

  func test_rotate_back_afterTheLastRotationEndedOrStopped_turnsBack() throws {
    for isStopped in [false, true] {
      // given: a rotation past half a turn, and a shorter one that begins later and is over first
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      layer.transform = CATransform3DIdentity
      layer.play(.rotate(to: 1.5 * .pi).timing(.linear(duration: 4)))
      _ = try shown(\.zPosition, at: 1)
      let playback = layer.play(.rotate(to: 1.2 * .pi).timing(.linear(duration: isStopped ? 4 : 0.5)))
      _ = try shown(\.zPosition, at: 2)
      if isStopped {
        playback.stop()
      }

      // when: it goes back
      layer.play(.rotate(to: 0).timing(.linear(duration: 2)))

      // then: it turns from 0.225 of a turn back to 0
      try expectTurned([2: 0.225, 3: 0.1125, 4: 0])
    }
  }

  func test_stop_manySteps_removesThemTogether() {
    for property in RangedProperty.all.prefix(3) {
      for count in [1, 20] {
        // given: a layer that counts the animations it gets, with a pulse
        let layer = CountingLayer()
        property.set(layer, 1)
        window.layer.addSublayer(layer)
        CATransaction.flush()
        let playback = layer.play(property.change(0.5).timing(.linear(duration: 1)).autoreversed().repeated(count))
        let addCount = layer.addCount
        expect(layer.animationKeys()?.count, "\(property.name) \(count)") == 1

        // when: it stops
        playback.stop()

        // then: no animation of the steps that are left is made in between
        expect(layer.addCount, "\(property.name) \(count)") == addCount
        expect(layer.animationKeys(), "\(property.name) \(count)") == nil
        expect(property.value(layer), "\(property.name) \(count)") == 1
      }
    }
  }

  func test_stop_oneOfTwoPlays_leavesTheOther() throws {
    for property in RangedProperty.all {
      for stopsTheFirst in [true, false] {
        // given: a pulse that plays twice, 1 s apart
        layer.removeAllAnimations()
        layer.timeOffset = Constants.startTime
        property.set(layer, 0.4)
        let pulse = property.change(0.8).timing(.linear(duration: 2)).autoreversed()
        let first = layer.play(pulse)
        _ = try shown(\.zPosition, at: 1)
        let second = layer.play(pulse)
        _ = try shown(\.zPosition, at: 1.5)

        // when: one stops
        (stopsTheFirst ? first : second).stop()

        // then: the other one goes on, where the second goes to 0.8 from 0.4 as well
        let peak: TimeInterval = stopsTheFirst ? 3 : 2
        try expectShown(property.value, [peak - 0.4: 0.72, peak: 0.8, peak + 1: 0.6, peak + 2: 0.4, 6: 0.4])
        expect(property.value(self.layer), property.name).to(beApproximatelyEqual(to: 0.4, within: 1e-4))
      }
    }
  }

  func test_stop_aPlayThatIsOver_leavesTheOther() throws {
    for property in RangedProperty.all {
      // given: a play that is over, and one that runs
      layer.removeAllAnimations()
      layer.timeOffset = Constants.startTime
      property.set(layer, 0.4)
      let first = layer.play(property.change(0.6).timing(.linear(duration: 1)))
      _ = try shown(\.zPosition, at: 2)
      layer.play(property.change(1).timing(.linear(duration: 2)))
      try expectShown(property.value, [3: 0.8])

      // when:
      first.stop()

      // then:
      try expectShown(property.value, [3: 0.8, 3.5: 0.9, 4: 1, 5: 1])
    }
  }

  /// A property with a value from 0 to 1, or from 0 to a greatest one. A position has no range, for comparison.
  private struct RangedProperty {

    let name: String

    let change: (CGFloat) -> AnimationTimeline

    let value: (CALayer) -> CGFloat

    let set: (CALayer, CGFloat) -> Void

    static let all = [
      RangedProperty(name: "opacity", change: { .opacity(to: $0) }, value: { CGFloat($0.opacity) }, set: { $0.opacity = Float($1) }),
      RangedProperty(name: "shadowOpacity", change: { .shadow(opacity: $0) }, value: { CGFloat($0.shadowOpacity) }, set: { $0.shadowOpacity = Float($1) }),
      RangedProperty(name: "cornerRadius", change: { .cornerRadius(to: $0) }, value: { $0.cornerRadius }, set: { $0.cornerRadius = $1 }),
      RangedProperty(name: "size", change: { .resize(to: CGSize(width: $0 * 100, height: 100)) }, value: { $0.bounds.width / 100 }, set: { $0.bounds.size.width = $1 * 100 }),
      RangedProperty(name: "position", change: { .move(to: CGPoint(x: $0 * 100, y: 50)) }, value: { $0.position.x / 100 }, set: { $0.position.x = $1 * 100 }),
    ]
  }

  /// Counts the animations that are added.
  private final class CountingLayer: CALayer {

    private(set) var addCount = 0

    override func add(_ animation: CAAnimation, forKey key: String?) {
      addCount += 1
      super.add(animation, forKey: key)
    }
  }

  /// Counts the animations that stop.
  private final class AnimationDelegate: NSObject, CAAnimationDelegate {

    private(set) var stopCount = 0

    func animationDidStop(_ animation: CAAnimation, finished: Bool) {
      stopCount += 1
    }
  }

  // MARK: - Constants

  private enum Constants {

    /// The layer's time when a test starts.
    static let startTime: TimeInterval = 1000

    /// A transform that moves by 100 and scales by 3.
    static let movedTransform = CATransform3DScale(CATransform3DMakeTranslation(100, 0, 0), 3, 3, 3)
  }
}
