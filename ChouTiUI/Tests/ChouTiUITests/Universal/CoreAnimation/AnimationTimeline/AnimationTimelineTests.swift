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

  func test_scaleAndRotation_keepEachOther() throws {
    // when:
    AnimationTimeline.parallel(
      layer.sequence(.scale(to: 2).timing(.linear(duration: 1))),
      layer.sequence(.rotate(to: .pi / 2).timing(.linear(duration: 1)))
    )
    .play()

    // then:
    func value(_ keyPath: String) -> (CALayer) -> CGFloat {
      { $0.value(forKeyPath: keyPath) as? CGFloat ?? .nan }
    }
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
    try expectShown({ $0.value(forKeyPath: "transform.rotation.z") as? CGFloat ?? .nan }, [0: 0.5, 0.5: 0.75, 1.5: 1, 2: 1])
    try expectShown({ $0.value(forKeyPath: "transform.scale") as? CGFloat ?? .nan }, [0: 1, 0.5: 0.5, 1: 0, 1.5: 0.5, 2: 1])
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

  func test_autoreversed_explicitFrom_returnsToTheFromValue() throws {
    // when:
    layer.sequence(.opacity(from: 0, to: 0.5).timing(.linear(duration: 1))).autoreversed().play()

    // then:
    try expectShown({ CGFloat($0.opacity) }, [0: 0, 1: 0.5, 1.5: 0.25, 2: 0])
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

  func test_stop_withALayerThatIsGone() throws {
    // given:
    var playback: AnimationTimelinePlayback?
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

  // MARK: - Constants

  private enum Constants {

    /// The layer's time when a test starts.
    static let startTime: TimeInterval = 1000
  }
}
