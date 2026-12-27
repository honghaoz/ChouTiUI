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
    layer.play(.move(by: CGVector(dx: 0, dy: 100), isAdditive: false).timing(.linear(duration: 1)))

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
      layer.sequence(.move(by: CGVector(dx: 0, dy: 100), isAdditive: false).timing(.linear(duration: 1))).delay(1)
    )
    .play()

    // then: the first move stops where the second one begins
    expect(self.layer.position) == CGPoint(x: 75, y: 150)
    try expectShown({ $0.position.x }, [0: 50, 0.5: 62.5, 0.999: 74.98, 1.001: 75, 2: 75, 3: 75, 5: 75])
    try expectShown({ $0.position.y }, [0: 50, 0.999: 50, 1.5: 100, 2: 150, 3: 150, 5: 150])
  }

  func test_move_notAdditive_blendsWithLaterAdditiveMoves() throws {
    // when: additive moves begin while the second move runs, and while it covers the rest of the first one
    AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4))),
      layer.sequence(.move(by: CGVector(dx: 0, dy: 100), isAdditive: false).timing(.linear(duration: 1))).delay(1),
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 1))).delay(1.5),
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 2))).delay(3)
    )
    .play()

    // then:
    expect(self.layer.position) == CGPoint(x: 275, y: 150)
    try expectShown({ $0.position.x }, [0: 50, 0.5: 62.5, 1.25: 75, 1.5: 75, 2: 125, 2.5: 175, 2.9: 175, 3.5: 200, 4.5: 250, 5: 275, 6: 275])
    try expectShown({ $0.position.y }, [0: 50, 0.5: 50, 1.5: 100, 2: 150, 3.5: 150, 5: 150])
  }

  func test_move_notAdditive_replacesMoveThatBeginsWithIt() throws {
    // when:
    layer.parallel(
      .move(by: CGVector(dx: 100, dy: 0)).timing(.spring(dampingRatio: 0.3, response: 1)),
      .move(by: CGVector(dx: 0, dy: 100), isAdditive: false).timing(.linear(duration: 1))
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
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0), isAdditive: false).timing(.linear(duration: 4))),
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0), isAdditive: false).timing(.linear(duration: 1))).delay(2)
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
        .move(to: CGPoint(x: 0, y: 50), isAdditive: false)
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
        $0.move(by: CGVector(dx: 10, dy: 0), isAdditive: false).timing(.linear(duration: 1))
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
        $0.move(by: CGVector(dx: 10, dy: 0), isAdditive: false).timing(.linear(duration: 1)).delay(1)
      }
    }

    // then: each move needs one animation
    expect(self.layer.position.x) == 250
    expect(self.layer.animationKeys()?.count) == 20
    try expectShown({ $0.position.x }, [0: 50, 0.5: 50, 1.5: 55, 2.5: 60, 3.5: 65, 38.5: 240, 39.5: 245, 41: 250])
  }

  func test_move_duringNotAdditiveMoveOfAnotherPlayback_blends() throws {
    // given: a move that replaces a longer one, which would still run
    layer.parallel(
      .move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)),
      .move(by: CGVector(dx: 0, dy: 100), isAdditive: false).timing(.linear(duration: 2)).delay(1)
    )
    .play()
    _ = try shown(\.position, at: 2)

    // when:
    layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 2)))

    // then:
    expect(self.layer.position) == CGPoint(x: 175, y: 150)
    try expectShown({ $0.position.x }, [2: 75, 3: 125, 4: 175, 5: 175])
    try expectShown({ $0.position.y }, [2: 100, 3: 150, 5: 150])
  }

  func test_position_explicitFrom_afterNotAdditiveMove() throws {
    // when:
    layer.play(
      .delay(1),
      .move(by: CGVector(dx: 10, dy: 0), isAdditive: false).timing(.linear(duration: 1)),
      .move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50)).timing(.linear(duration: 1))
    )

    // then: the earlier parts don't move
    try expectShown({ $0.position.x }, [0: 50, 0.5: 50, 1.5: 55, 1.999: 59.99, 2.001: 200.1, 2.5: 250, 4: 300])
  }

  func test_position_notAdditive_withoutDuration_jumpsWhenItBegins() throws {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4))),
      layer.sequence(.move(to: CGPoint(x: 300, y: 50), isAdditive: false).timing(.linear(duration: 0))).delay(1)
    )
    .play()

    // then:
    try expectShown({ $0.position.x }, [0: 50, 0.999: 74.98, 1.001: 300, 3: 300, 5: 300])
  }

  func test_position_notAdditive_explicitFrom() throws {
    // when:
    layer.sequence(.move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50), isAdditive: false).timing(.linear(duration: 1))).delay(1).play()

    // then:
    try expectShown({ $0.position.x }, [0: 50, 0.999: 50, 1.001: 200.1, 1.5: 250, 2: 300, 3: 300])
  }

  func test_move_notAdditive_autoreversed_returnsToTheStart() throws {
    // when:
    layer.sequence(.move(by: CGVector(dx: 100, dy: 0), isAdditive: false).timing(.linear(duration: 1))).autoreversed().play()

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
    layer.play(.frame(to: CGRect(x: 0, y: 0, width: 400, height: 100), isAdditive: false).timing(.linear(duration: 1)))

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
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 0.999: 1, 1: 0.2, 1.5: 0.4, 2: 0.6])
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

  func test_opacity_overlapping_laterChangeWins() throws {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 4))),
      layer.sequence(.opacity(to: 1).timing(.linear(duration: 1))).delay(2)
    )
    .play()

    // then: it starts from what the layer shows, and the earlier change doesn't come back when it ends
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 1: 0.75, 2: 0.5, 2.5: 0.75, 3: 1, 3.5: 1, 4: 1])
  }

  func test_opacity_overlapping_manyChanges_latestWins() throws {
    // when: the third change runs past the end of the second one, while the first one would still run
    AnimationTimeline.parallel(
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 4))),
      layer.sequence(.opacity(to: 1).timing(.linear(duration: 1))).delay(1),
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 1))).delay(1.5)
    )
    .play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 1: 0.75, 1.499: 0.87, 1.501: 0.87, 2.25: 0.22, 2.5: 0, 3: 0, 5: 0])
  }

  func test_opacity_takesOverRunningAnimation() throws {
    // given: an animation of the property at its middle
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0
    animation.toValue = 1
    animation.duration = 10
    animation.beginTime = Constants.startTime - 5
    layer.add(animation, forKey: "opacity")

    // when:
    layer.sequence(.opacity(to: 0).timing(.linear(duration: 1))).delay(1).play()

    // then:
    expect(self.layer.animation(forKey: "opacity")) == nil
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

  func test_autoreversed_explicitFromThatJumps_jumpsBack() throws {
    // when: each second animation jumps to another start
    layer.parallel(
      .sequence(.opacity(from: 0, to: 1), .opacity(from: 0.5, to: 0)),
      .sequence(.move(to: CGPoint(x: 100, y: 50)), .move(from: CGPoint(x: 200, y: 50), to: CGPoint(x: 300, y: 50))),
      .sequence(
        .resize(to: CGSize(width: 110, height: 100)),
        .resize(from: CGSize(width: 104, height: 100), to: CGSize(width: 106, height: 100), isAdditive: false)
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
      .opacity(from: 0.2, to: 0.3).timing(.linear(duration: 1))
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
    .autoreversed()
    .play()

    // then:
    expect(self.layer.opacity) == 0.2
    try expectShown({ CGFloat($0.opacity) }, [0: 0.2, 1: 0.3, 7: 0.3, 8: 0.2, 9: 0.2])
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

    // then: the moves add up without a jump, and everything ends where it started
    for (time, expected) in [
      (1, [100, 125, 0]), (1.5, [150, 150, 1]), (2.5, [200, 175, -1]), (3.5, [150, 150, -1]), (4.5, [75, 112.5, 1]), (5, [50, 100, 0]), (9, [50, 100, 0]),
    ] as [(TimeInterval, [CGFloat])] {
      for (value, expectedValue) in try zip(shownValues(at: time), expected) {
        expect(value, "\(time)").to(beApproximatelyEqual(to: expectedValue, within: 0.01))
      }
    }
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 50, within: 1e-9))
    expect(self.layer.bounds.width).to(beApproximatelyEqual(to: 100, within: 1e-9))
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
        .move(by: CGVector(dx: 50, dy: 0), isAdditive: isAdditive).timing(.linear(duration: 2)).delay(1)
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

  func test_autoreversed_changeThatNeverShows_isNotUndone() throws {
    // when: another change begins with it
    layer.parallel(
      .opacity(to: 0).timing(.linear(duration: 4)),
      .opacity(to: 0.5).timing(.linear(duration: 1)),
      .move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)),
      .move(by: CGVector(dx: 50, dy: 0), isAdditive: false).timing(.linear(duration: 1))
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

    // then:
    try expectShown(value("transform.rotation.z"), [0.5: 0.5, 1: 1, 1.5: 2, 2: 3, 2.999: 3, 3.001: 0.999, 3.5: 0.5, 4: 0])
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
      .move(to: CGPoint(x: 100, y: 50), isAdditive: false).timing(.linear(duration: 0.4)),
      .move(to: CGPoint(x: 0, y: 50), isAdditive: false).timing(.linear(duration: 0.2)).delay(0.2)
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
      .move(by: CGVector(dx: 100, dy: 0), isAdditive: false).timing(.linear(duration: 0.2)).delay(0.5)
    )
    .play()

    // then:
    try expectShown({ $0.position.x }, [0: 50, 0.4: 70, 0.499: 74.95, 0.501: 75.5, 0.6: 125, 0.7: 180, 0.8: 185, 0.9: 190])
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

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 1, 0.5: 0.5, 1.5: 0.5, 2: 1])
    try expectShown({ $0.position.x }, [0: 50, 0.5: 100, 1: 150])
    try expectShown({ $0.position.y }, [0: 50, 0.5: 100, 1: 150])
  }

  // MARK: - Stop

  func test_stop_keepsWhatTheLayerShows() throws {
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

    // then:
    expect(playback.isPlaying) == false
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 75, within: 0.01))
    expect(self.layer.opacity).to(beApproximatelyEqual(to: 0.75, within: 0.01))
    expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 1.5, within: 0.01))
  }

  func test_stop_notAdditiveMove_keepsWhatTheLayerShows() throws {
    // given: an additive move on top of one that isn't
    let playback = AnimationTimeline.parallel(
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4))),
      layer.sequence(.move(by: CGVector(dx: 0, dy: 100), isAdditive: false).timing(.linear(duration: 1))).delay(1),
      layer.sequence(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 1))).delay(1.5)
    )
    .play()

    // when:
    _ = try shown(\.position, at: 1.75)
    playback.stop()

    // then:
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 100, within: 0.01))
    expect(self.layer.position.y).to(beApproximatelyEqual(to: 125, within: 0.01))
  }

  func test_stop_rightAfterPlay_keepsTheStart() {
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
    expect(self.layer.position.x) == 50
    expect(self.layer.opacity) == 1
    expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 1, within: 1e-9))
    expect(self.layer.transform.m12).to(beApproximatelyEqual(to: 0, within: 1e-9))
  }

  func test_stop_atLayerTimeOfZero_keepsTheStart() {
    // given:
    layer.timeOffset = 0
    let playback = layer.play(.opacity(to: 0).timing(.linear(duration: 1)))

    // when:
    playback.stop()

    // then:
    expect(self.layer.opacity) == 1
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

    // then:
    expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 0.5 * cos(0.5), within: 0.001))
    expect(self.layer.transform.m12).to(beApproximatelyEqual(to: 0.5 * sin(0.5), within: 0.001))
  }

  func test_stop_scaleDuringTransform_keepsWhatTheLayerShows() throws {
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
    expect(self.layer.transform.m11).to(beApproximatelyEqual(to: 1.5, within: 0.001))
    expect(self.layer.transform.m41).to(beApproximatelyEqual(to: 62.5, within: 0.01))
  }

  func test_stop_transformBeforeScale_keepsWhatTheLayerShows() throws {
    // given: the stop comes before Core Animation shows anything, or while the scale waits for the transform
    for (time, scale) in [(0, 1), (0.5, 0.75)] as [(TimeInterval, CGFloat)] {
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
      expect(self.layer.transform.m11).to(beApproximatelyEqual(to: scale, within: 0.001))
    }
  }

  func test_stop_transformsThatOverlap_keepsWhatTheLayerShows() throws {
    // given: a transform with different scales before a scale, and one on top of a scale
    let transform = AnimationTimeline.transform(to: CATransform3DMakeScale(2, 3, 1))
    for (timeline, expected) in [
      (.sequence(transform, .scale(to: 1)), (1.5, 2)),
      (.parallel(.scale(to: 4), transform), (1.5, 2)),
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
    for (timeline, end) in [(.move(to: CGPoint(x: 200, y: 0)), 150), (.move(by: CGVector(dx: 100, dy: 0)), 150)] as [(AnimationTimeline, CGFloat)] {
      // given: a move over 4 s, and one of another playback from 1 to 3 s
      layer.removeAllAnimations()
      layer.position = .zero
      layer.timeOffset = Constants.startTime
      let playback = layer.play(.move(to: CGPoint(x: 100, y: 0)).timing(.linear(duration: 4)))
      let otherPlayback = layer.play(timeline.timing(.linear(duration: 2)).delay(1))

      // when: the first one stops halfway
      let positionBefore = try shown({ $0.position.x }, at: 2)[0]
      playback.stop()

      // then: the layer doesn't jump, and the other one moves on as before, so it ends short by the 50 that were left
      expect(positionBefore).to(beApproximatelyEqual(to: 100, within: 0.01))
      try expectShown({ $0.position.x }, [2: 100, 2.5: 125, 3: end, 5: end])

      // when: the other one stops too
      _ = try shown({ $0.position.x }, at: 2.5)
      otherPlayback.stop()

      // then:
      expect(self.layer.animationKeys()) == nil
      expect(self.layer.position.x).to(beApproximatelyEqual(to: 125, within: 0.01))
    }
  }

  func test_stop_moveAfterAnotherPlaybackEnded_staysWhereItIs() throws {
    // given: the other move, to a fixed value, ended before the stop
    let playback = layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)))
    layer.play(.move(to: CGPoint(x: 250, y: 50)).timing(.linear(duration: 1)))

    // when:
    let positionBefore = try shown({ $0.position.x }, at: 2)[0]
    playback.stop()

    // then:
    expect(positionBefore).to(beApproximatelyEqual(to: 200, within: 0.01))
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 200, within: 0.01))
  }

  func test_stop_transformBeforeScaleOfAnotherPlayback_keepsTheScale() throws {
    // given: the scale begins while the transform runs
    let playback = layer.play(.transform(to: Constants.movedTransform).timing(.linear(duration: 4)))
    _ = try shown(\.transform, at: 1)
    layer.play(.scale(to: 5).timing(.linear(duration: 2)))
    try expect(self.shown(\.transform.m11, at: 2)[0]).to(beApproximatelyEqual(to: 3.25, within: 0.01))

    // when:
    playback.stop()

    // then: the scale goes on to its end
    try expectShown(\.transform.m11, [2: 3.25, 2.9: 4.825, 3.1: 5, 5: 5])
    try expectShown(\.transform.m41, [2: 50, 5: 50])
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

  func test_stop_afterAnotherAnimationTookOver_leavesTheLayer() throws {
    // given: a timeline whose property ComposeUI animates now
    let playback = layer.play(.cornerRadius(to: 10).timing(.linear(duration: 4)))
    _ = try shown(\.cornerRadius, at: 1)
    layer.animate(keyPath: "cornerRadius", to: 20, timing: .linear(duration: 4))

    // when:
    playback.stop()

    // then:
    try expectShown(\.cornerRadius, [1: 2.5, 3: 12.5, 5: 20])
  }

  func test_stop_moveBeforeAutoreversedMoveOfAnotherPlayback_goesBackToWhereItStopped() throws {
    // given:
    let playback = layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)))
    layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 2)).autoreversed().repeated(2))

    // when:
    try expectShown({ $0.position.x }, [1: 125])
    playback.stop()

    // then: every pass goes back to where the first move stopped
    try expectShown({ $0.position.x }, [1: 125, 2: 175, 3: 125, 4: 75, 5: 125, 6: 175, 8: 75, 9: 75])
  }

  func test_stop_moveBeforeExplicitFromOfAnotherPlayback_leavesTheOtherChange() throws {
    // given:
    let playback = layer.play(.move(by: CGVector(dx: 100, dy: 0)).timing(.linear(duration: 4)))
    layer.play(.move(from: CGPoint(x: 250, y: 50), to: CGPoint(x: 350, y: 50)).timing(.linear(duration: 1)).delay(3))
    try expectShown({ $0.position.x }, [2: 100])

    // when:
    playback.stop()

    // then: it doesn't jump at the stop, and the other move is as long as before, 50 short
    try expectShown({ $0.position.x }, [2: 100, 2.999: 100, 3.001: 200.1, 3.5: 250, 4: 300, 5: 300])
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

    // then: the other layer stays as it looks
    expect(self.layer.opacity).to(beApproximatelyEqual(to: 0.5, within: 0.01))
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

    // then:
    try expect(self.shown(\.position, at: 0.5)[0]) == CGPoint(x: 10, y: 100)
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
    let positionBefore = try shown(\.position, at: 0.5)[0]
    playback.stop()

    // then:
    expect(self.layer.animationKeys()) == ["other"]
    expect(self.layer.position.x).to(beApproximatelyEqual(to: 100, within: 0.01))
    try expect(self.shown(\.position, at: 0.5)[0].x).to(beApproximatelyEqual(to: positionBefore.x, within: 0.01))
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
