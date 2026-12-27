//
//  CALayer+AnimatedFrameTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/1/25.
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

import ChouTiTest

@testable import ChouTiUI

class CALayer_AnimatedFrameTests: XCTestCase {

  private var layer: CALayer!

  override func setUp() {
    super.setUp()

    layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 10, y: 20, width: 200, height: 100)
  }

  override func tearDown() {
    layer = nil
    super.tearDown()
  }

  // MARK: - Animations

  func test_frameAnimations() {
    // given: a layer with animations of its frame, in and out of a group, and of something else
    let groupOfFrame = group([basic("opacity", 0, 1), basic("position.x", 0, 1)])
    let groupOfOther = group([basic("opacity", 0, 1)])
    for (key, animation) in [("size", basic("bounds.size", CGSize.zero, CGSize.zero)), ("opacity", basic("opacity", 0, 1)), ("frame group", groupOfFrame), ("other group", groupOfOther), ("transition", CATransition())] {
      layer.add(animation, forKey: key)
    }

    // then: only the ones that animate its frame are returned
    expect(self.layer.frameAnimations().count) == 2
  }

  func test_sizeAnimations() {
    // given: a layer with animations of its size, in and out of a group, and of its position
    for (key, animation) in [("size", basic("bounds.size", CGSize.zero, CGSize.zero)), ("position", basic("position", CGPoint.zero, CGPoint.zero)), ("size group", group([basic("bounds", CGRect.zero, CGRect.zero)])), ("position group", group([basic("position.x", 0, 1)]))] {
      layer.add(animation, forKey: key)
    }

    // then: only the ones that animate its size are returned
    expect(self.layer.sizeAnimations().count) == 2
  }

  func test_currentMediaTime() {
    // given: a layer with a time space of its own
    layer.speed = 2
    layer.timeOffset = 5

    // when: its time is read between two reads of the media time
    let timeBefore = CACurrentMediaTime()
    let layerTime = layer.currentMediaTime
    let timeAfter = CACurrentMediaTime()

    // then: it's the media time in the layer's time space
    expect(layerTime) >= timeBefore * 2 + 5 - 1e-6
    expect(layerTime) <= timeAfter * 2 + 5 + 1e-6
  }

  func test_animatedSize_order() {
    // given: an animation that waits for the commit, one that waits with a delay, and one that already runs
    let uncommitted = basic("bounds.size.width", 100, 200)
    uncommitted.beginTime = 0
    let delayed = basic("bounds.size.width", 300, 400)
    delayed.beginTime = 0.5
    delayed.setValue("relative", forKey: "beginTimeMode")
    let running = basic("bounds.size.width", 500, 600)
    running.beginTime = 9.5
    running.duration = 2

    // then: the last one to begin shows, whatever the order they are in
    for animations in [[uncommitted, delayed, running], [running, delayed, uncommitted]] {
      expect(self.layer.animatedSize(at: 9.5, animations: animations, commitTime: 10)?.width) == 500
      expect(self.layer.animatedSize(at: 10.25, animations: animations, commitTime: 10)?.width) == 125
      expect(self.layer.animatedSize(at: 10.75, animations: animations, commitTime: 10)?.width) == 325
    }
  }

  func test_animatedSizes_negative() {
    // given: an animation that shrinks past zero
    let animation = basic("bounds.size.width", 100, -100)
    let time = Constants.beginTime + 0.75

    // then: the sizes over time have the negative size, and the size that shows is positive
    expect(self.layer.animatedSizes(animations: [animation], commitTime: 0)(time)) == CGSize(width: -50, height: 100)
    expect(self.layer.animatedSize(at: time, animations: [animation], commitTime: 0)) == CGSize(width: 50, height: 100)
    expect(self.frame([animation], at: 0.75)) == CGRect(x: 85, y: 20, width: 50, height: 100)
  }

  func test_animatedFrame_transformAnimated() {
    // given: a resize, and an animation of the transform to none, by itself and in a group
    let resize = basic("bounds.size.width", 100, 200)
    let scale = basic("transform.scale", 0.5, 1)
    for animation in [scale, group([scale])] {
      layer.add(animation, forKey: "scale")

      // then: the size is known, and the frame, which the transform changes, isn't
      let time = Constants.beginTime + 0.5
      expect(self.layer.animatedFrame(at: time, animations: [resize])) == nil
      expect(self.layer.animatedSize(at: time, animations: [resize], commitTime: time)?.width) == 150
    }
    layer.removeAllAnimations()
  }

  func test_animatedSize_otherAnimationInGroup() {
    // given: a group with a size animation, and one of the position that can't be evaluated
    let position = keyframes([0, 100, 50])
    position.calculationMode = .cubic
    let group = group([position, basic("bounds.size.width", 100, 200)])

    // then: the size is known, and the frame isn't
    let time = Constants.beginTime + 0.5
    expect(self.layer.animatedSize(at: time, animations: [group], commitTime: time)) == CGSize(width: 150, height: 100)
    expect(self.layer.animatedFrame(at: time, animations: [group])) == nil
  }

  func test_animatedSize() {
    // given: a transformed layer, and an animation that isn't committed yet
    layer.transform = CATransform3DMakeScale(2, 2, 1)
    let animation = basic("bounds.size.width", 100, 200)
    animation.beginTime = 0

    // then: the size is the one before the transform, and the animation begins at the commit time
    expect(self.layer.animatedSize(at: 10.5, animations: [animation], commitTime: 10)) == CGSize(width: 150, height: 100)
  }

  func test_lastChangeTime() {
    let animation = basic("bounds.size.width", 100, 200)
    animation.duration = 2
    animation.beginTime = 0
    animation.speed = 0.5

    // it ends after its duration at its speed, from the commit or from its begin time
    expect(animation.isUncommitted) == true
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 14
    animation.beginTime = 5
    expect(animation.isUncommitted) == false
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 9
    animation.repeatCount = 3
    animation.autoreverses = true
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 29
    // a paused one doesn't end
    animation.speed = 0
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 5
    // a delayed one begins at an offset from the commit
    animation.setValue("relative", forKey: "beginTimeMode")
    expect(animation.isUncommitted) == true
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 15
    animation.speed = 0.5
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 39
  }

  func test_noAnimations() {
    expect(self.frame([], at: 1)) == layer.frame
  }

  func test_keyPaths() {
    // x, y, width and height half way. the position stays when the size changes, so the origin moves by half as much
    let animations: [(CAAnimation, CGRect)] = [
      (basic("position", CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 50)), CGRect(x: -50, y: -25, width: 200, height: 100)),
      (basic("position.x", 0, 100), CGRect(x: -50, y: 20, width: 200, height: 100)),
      (basic("position.y", 0, 100), CGRect(x: 10, y: 0, width: 200, height: 100)),
      (basic("bounds", CGRect(x: 0, y: 0, width: 100, height: 100), CGRect(x: 0, y: 0, width: 200, height: 100)), CGRect(x: 35, y: 20, width: 150, height: 100)),
      (basic("bounds.size", CGSize(width: 100, height: 0), CGSize(width: 200, height: 100)), CGRect(x: 35, y: 45, width: 150, height: 50)),
      (basic("bounds.size.width", 100, 200), CGRect(x: 35, y: 20, width: 150, height: 100)),
      (basic("bounds.size.height", 0, 100), CGRect(x: 10, y: 45, width: 200, height: 50)),
    ]
    for (animation, expectedFrame) in animations {
      expect(self.frame([animation], at: 0.5), (animation as? CAPropertyAnimation)?.keyPath) == expectedFrame
    }
  }

  func test_order() {
    // given: an animation, an additive one, and one that replaces both
    let first = basic("position.x", 0, 100)
    let additive = basic("position.x", -20, 0)
    additive.isAdditive = true
    let last = basic("position.x", 300, 400)

    // then: each one applies to the result of the ones before it
    expect(self.frame([first], at: 0.5)?.midX) == 50
    expect(self.frame([first, additive], at: 0.5)?.midX) == 40
    expect(self.frame([first, additive, last], at: 0.5)?.midX) == 350
    expect(self.frame([last, additive], at: 0.5)?.midX) == 340
  }

  func test_additive_negativeSize() {
    // given: additive animations from a much smaller size, of the size and of the bounds
    let size = basic("bounds.size", CGSize(width: -150, height: 0), CGSize.zero)
    size.isAdditive = true
    let bounds = basic("bounds", CGRect(x: 0, y: 0, width: -150, height: 0), CGRect.zero)
    bounds.isAdditive = true

    // then: the size is smaller, and the bounds are bigger, since Core Animation draws a rect with a positive size
    expect(self.frame([size], at: 0)?.width) == 50
    expect(self.frame([bounds], at: 0)?.width) == 350
  }

  // MARK: - Timing

  func test_unresolvedBeginTime() {
    // given: an animation that isn't committed yet
    let animation = basic("position.x", 0, 100)
    animation.beginTime = 0

    // then: it's at its start, whatever the time
    expect(self.layer.animatedFrame(at: 5000, animations: [animation])?.midX) == 0
  }

  func test_relativeBeginTime() throws {
    // given: an uncommitted animation that begins at an offset from the commit
    let animation = basic("position.x", 0, 100)
    animation.beginTime = 0.5
    animation.setValue("relative", forKey: "beginTimeMode")

    // then: it hasn't begun, so the layer is at its own frame
    expect(self.layer.animatedFrame(at: 5000, animations: [animation])) == layer.frame

    // when: it's delayed the way UIKit does
    let delayed = basic("bounds.size.width", 0, 100)
    delayed.beginTime = 0.5
    delayed.fillMode = .both
    delayed.setValue("relative", forKey: "beginTimeMode")

    // then: it's at its start until the delay after the commit has passed, and then it runs
    let widths: [(time: TimeInterval, width: CGFloat)] = [(5000, 0), (5000.5, 0), (5001, 50), (5001.4, 90)]
    for (time, width) in widths {
      try expect(layer.animatedSize(at: time, animations: [delayed], commitTime: 5000).unwrap().width).to(beApproximatelyEqual(to: width, within: 1e-3))
    }
  }

  func test_isAtRest() {
    // given: a running animation
    let animation = basic("position.x", 0, 100)

    // then: it's not at rest, also after its end, when it's about to be removed
    expect(animation.isAtRest(at: Constants.beginTime + 0.5)) == false
    expect(animation.isAtRest(at: Constants.beginTime + 1.5)) == false

    // when: it isn't removed at its end
    animation.isRemovedOnCompletion = false

    // then: it's at rest after its end
    expect(animation.isAtRest(at: Constants.beginTime + 0.5)) == false
    expect(animation.isAtRest(at: Constants.beginTime + 1.5)) == true

    // when: it repeats, reversed
    animation.repeatCount = 2
    animation.autoreverses = true

    // then: it's at rest after its repeats
    expect(animation.isAtRest(at: Constants.beginTime + 3.5)) == false
    expect(animation.isAtRest(at: Constants.beginTime + 4)) == true

    // when: it repeats for a time
    animation.repeatDuration = 10

    // then: it's at rest after the time
    expect(animation.isAtRest(at: Constants.beginTime + 9)) == false
    expect(animation.isAtRest(at: Constants.beginTime + 10)) == true

    // when: it's paused
    animation.speed = 0

    // then: it's at rest
    expect(animation.isAtRest(at: Constants.beginTime)) == true
  }

  func test_finished() {
    // given: an animation that keeps its last value
    let animation = basic("bounds.size.width", 10, 20)
    animation.fillMode = .both

    // then: it doesn't change the layer after its end, when Core Animation removes it
    expect(self.frame([animation], at: 0.5)?.width) == 15
    expect(self.frame([animation], at: 1.5)) == layer.frame

    // then: in a group, it keeps the value until the group ends
    let group = group([animation])
    group.duration = 2
    expect(self.frame([group], at: 1.5)?.width) == 20
    expect(self.frame([group], at: 2.5)) == layer.frame

    // when: the animation isn't removed
    animation.beginTime = Constants.beginTime
    animation.isRemovedOnCompletion = false

    // then: it keeps the value
    expect(self.frame([animation], at: 1.5)?.width) == 20
  }

  func test_finished_rounding() {
    // given: an animation whose end time rounds down when the begin time is taken off it
    let animation = basic("bounds.size.width", 10, 20)
    animation.duration = 0.3
    expect((Constants.beginTime + 0.3) - Constants.beginTime) < 0.3

    // then: it's over at its end
    expect(self.frame([animation], at: 0.3)) == layer.frame
    animation.isRemovedOnCompletion = false
    expect(self.frame([animation], at: 0.3)) == layer.frame
    expect(animation.isAtRest(at: Constants.beginTime + 0.3)) == true
    animation.fillMode = .forwards
    expect(self.frame([animation], at: 0.3)?.width) == 20
  }

  func test_isAtRest_pausedBeforeBegin() {
    // given: a paused animation that begins later
    let animation = basic("bounds.size.width", 10, 20)
    animation.speed = 0

    // then: it's at rest once it has begun
    expect(animation.isAtRest(at: Constants.beginTime - 1)) == false
    expect(animation.isAtRest(at: Constants.beginTime + 1)) == true

    // then: one that begins at an offset from the commit is at rest when the offset has passed
    animation.setValue("relative", forKey: "beginTimeMode")
    animation.beginTime = 0.5
    expect(animation.isAtRest(at: 10)) == false
    animation.beginTime = 0
    expect(animation.isAtRest(at: 10)) == true
  }

  func test_finished_noDuration() {
    // given: an animation without a duration
    let animation = basic("bounds.size.width", 10, 20)
    animation.duration = 0

    // then: it's over at once
    expect(self.frame([animation], at: 0.1)) == layer.frame
    animation.isRemovedOnCompletion = false
    expect(animation.isAtRest(at: Constants.beginTime + 0.1)) == true
  }

  // MARK: - Not Supported

  func test_notSupported() {
    let path = keyframes([])
    path.values = nil
    path.path = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)
    let cubic = keyframes([0, 100, 50])
    cubic.calculationMode = .cubic
    let paced = keyframes([0, 100, 50])
    paced.calculationMode = .paced
    let missingKeyTime = keyframes([0, 100, 50])
    missingKeyTime.keyTimes = [0, 1]
    let wrongValue = keyframes([0, CGPoint.zero])
    let keyTimesInsideTheEnds = keyframes([0, 100, 50])
    keyTimesInsideTheEnds.keyTimes = [0.2, 0.5, 0.8]
    let cumulative = basic("position.x", 0, 100)
    cumulative.isCumulative = true
    cumulative.repeatCount = 2

    for (name, animation) in [("path", path), ("cubic", cubic), ("paced", paced), ("key time", missingKeyTime), ("value", wrongValue), ("key times inside the ends", keyTimesInsideTheEnds), ("cumulative", cumulative), ("in a group", group([path]))] as [(String, CAAnimation)] {
      expect(self.frame([animation], at: 0.5), name) == nil
    }
  }

  func test_transform() {
    // given: a scaled layer
    layer.transform = CATransform3DMakeScale(2, 2, 1)

    // then: its frame isn't evaluated, only Core Animation knows it
    expect(self.frame([basic("bounds.size.width", 100, 200)], at: 0.5)) == nil
  }

  // MARK: - Core Animation

  /// Compares the frames with Core Animation's own, for every kind of timing and value.
  func test_matchesCoreAnimation() throws {
    // given: a layer in a window, whose time is set by the test
    let window = TestWindow()
    let hostLayer = CALayer()
    hostLayer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    hostLayer.speed = 0
    window.layer.addSublayer(hostLayer)
    hostLayer.addSublayer(layer)

    let spring = CASpringAnimation(keyPath: "position.x")
    spring.fromValue = 0
    spring.toValue = 100
    spring.damping = 5
    spring.beginTime = Constants.beginTime
    spring.duration = 1

    var animations: [(name: String, animation: CAAnimation)] = [("linear", basic("position.x", 0, 100)), ("spring", spring)]
    func add(_ name: String, _ animation: CAAnimation, _ configure: (CAAnimation) -> Void) {
      configure(animation)
      animations.append((name, animation))
    }
    // UIKit's springs have a linear timing function
    for name in [.linear, .easeIn, .easeInEaseOut] as [CAMediaTimingFunctionName] {
      try add("spring, \(name.rawValue)", (spring.copy() as? CAAnimation).unwrap()) { $0.timingFunction = CAMediaTimingFunction(name: name) }
    }
    try add("spring, stays", (spring.copy() as? CAAnimation).unwrap()) { $0.fillMode = .forwards
      $0.isRemovedOnCompletion = false
    }
    add("ease", basic("position.x", 0, 100)) { $0.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut) }
    add("speed", basic("position.x", 0, 100)) { $0.speed = 0.5 }
    add("time offset", basic("position.x", 0, 100)) { $0.timeOffset = 0.25 }
    add("time offset, stays", basic("position.x", 0, 100)) { $0.timeOffset = 0.25
      $0.fillMode = .forwards
      $0.isRemovedOnCompletion = false
    }
    add("paused", basic("position.x", 0, 100)) { $0.speed = 0
      $0.timeOffset = 0.25
    }
    add("repeats", basic("position.x", 0, 100)) { $0.repeatCount = 1.5 }
    add("repeats, stays", basic("position.x", 0, 100)) { $0.repeatCount = 1.5
      $0.fillMode = .forwards
      $0.isRemovedOnCompletion = false
    }
    add("forever", basic("position.x", 30, 30)) { $0.duration = .infinity }
    add("reverses", basic("position.x", 0, 100)) { $0.autoreverses = true }
    add("reverses, stays", basic("position.x", 0, 100)) { $0.autoreverses = true
      $0.fillMode = .forwards
      $0.isRemovedOnCompletion = false
    }
    add("repeat duration", basic("position.x", 0, 100)) { $0.repeatDuration = 1.3 }
    add("stays", basic("position.x", 0, 100)) { $0.fillMode = .both
      $0.isRemovedOnCompletion = false
    }
    add("additive", basic("position.x", -50, 0)) { ($0 as? CAPropertyAnimation)?.isAdditive = true }
    for (name, from, to, by) in [("from", 30, nil, nil), ("to", nil, 30, nil), ("by", nil, nil, 30), ("from by", 30, nil, 40), ("to by", nil, 30, 40)] as [(String, CGFloat?, CGFloat?, CGFloat?)] {
      add(name, basic("position.x", 0, 0)) {
        let animation = $0 as? CABasicAnimation
        animation?.fromValue = from
        animation?.toValue = to
        animation?.byValue = by
      }
    }
    add("keyframes", keyframes([0, 100, 50])) { _ in }
    add("keyframes, key times", keyframes([0, 100, 50])) { ($0 as? CAKeyframeAnimation)?.keyTimes = [0, 0.2, 1] }
    add("keyframes, timing functions", keyframes([0, 100, 50])) {
      ($0 as? CAKeyframeAnimation)?.timingFunctions = [CAMediaTimingFunction(name: .easeIn), CAMediaTimingFunction(name: .easeOut)]
    }
    add("keyframes, ease", keyframes([0, 100, 50])) { $0.timingFunction = CAMediaTimingFunction(name: .easeIn) }
    add("keyframes, discrete", keyframes([0, 100, 50])) { ($0 as? CAKeyframeAnimation)?.calculationMode = .discrete }
    add("keyframes, timing function past the ends", keyframes([0, 100, 50])) { $0.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, -1, 0.5, 2) }
    add("keyframes, same key times", keyframes([0, 100, 50, 80])) { ($0 as? CAKeyframeAnimation)?.keyTimes = [0, 0.5, 0.5, 1] }
    add("keyframes, additive", keyframes([0, 100, 50])) { ($0 as? CAPropertyAnimation)?.isAdditive = true }
    add("group", group([basic("position.x", 0, 100), basic("bounds.size.width", 50, 150)])) { _ in }
    add("group, forever", group([basic("position.x", 0, 100)])) { $0.duration = .infinity }
    add("group, forever, child stays", group([basic("position.x", 0, 100)])) { $0.duration = .infinity
      ($0 as? CAAnimationGroup)?.animations?.first?.fillMode = .both
    }
    add("group, ease", group([basic("position.x", 0, 100)])) { $0.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut) }
    add("group, later child", group([basic("position.x", 0, 100)])) { ($0 as? CAAnimationGroup)?.animations?.first?.beginTime = 0.3 }
    add("group, short child", group([basic("position.x", 0, 100)])) { ($0 as? CAAnimationGroup)?.animations?.first?.duration = 0.4 }
    add("group, stays", group([basic("position.x", 0, 100)])) { $0.fillMode = .both
      $0.isRemovedOnCompletion = false
    }
    add("backwards", basic("position.x", 0, 100)) { $0.speed = -1 }
    add("reverses, before its start", basic("position.x", 0, 100)) { $0.autoreverses = true
      $0.speed = 0
      $0.timeOffset = -0.2
    }
    add("negative size", basic("bounds.size.width", -100, 50)) { _ in }
    for (name, from, to, by) in [("additive, from", 30, nil, nil), ("additive, to", nil, 30, nil), ("additive, by", nil, nil, 30)] as [(String, CGFloat?, CGFloat?, CGFloat?)] {
      add(name, basic("position.x", 0, 0)) {
        let animation = $0 as? CABasicAnimation
        animation?.isAdditive = true
        animation?.fromValue = from
        animation?.toValue = to
        animation?.byValue = by
      }
    }

    // on top of another animation
    let base = basic("position.x", 300, 200)
    base.beginTime = Constants.beginTime - 0.2
    base.duration = 5
    let cases = animations.map { ($0.name, [$0.animation]) } + animations.map { ("\($0.name), over another", [base, $0.animation]) }

    for (name, animations) in cases {
      layer.removeAllAnimations()
      for (index, animation) in animations.enumerated() {
        layer.add(animation, forKey: "\(index)")
      }
      let frameAnimations = layer.frameAnimations()
      for elapsedTime in [-0.1, 0.05, 0.3, 0.62, 0.95, 1.2, 1.45, 2.3] {
        // when: the time is set
        let time = Constants.beginTime + elapsedTime
        hostLayer.timeOffset = time
        CATransaction.flush()

        // then: the frame is the same as Core Animation's
        let expectedFrame = try layer.presentation().unwrap().frame
        guard let frame = layer.animatedFrame(at: time, animations: frameAnimations) else {
          fail("\(name) isn't evaluated")
          break
        }
        expect(frame.minX, "\(name) at \(elapsedTime)").to(beApproximatelyEqual(to: expectedFrame.minX, within: 0.05))
        expect(frame.width, "\(name) at \(elapsedTime)").to(beApproximatelyEqual(to: expectedFrame.width, within: 0.05))
      }
    }
  }

  /// Compares springs with a timing function with what Core Animation draws, since `presentation()` is off for them: it keeps
  /// them between their ends, and at their to value after the end.
  func test_springTimingFunction_matchesDrawnPixels() throws {
    // given: springs with timing functions that stay after their end, and the positions that `CARenderer` draws
    let springs: [(timingFunction: CAMediaTimingFunction, drawnPositions: [TimeInterval: CGFloat])] = [
      (CAMediaTimingFunction(name: .linear), [0.05: 11.348, 0.3: 143.057, 0.95: 108.521, 1.2: 108.478]),
      (CAMediaTimingFunction(name: .easeIn), [0.05: 0.1, 0.3: 59.36, 0.95: 107.247, 1.2: 108.478]),
      // it goes past both of its ends
      (CAMediaTimingFunction(controlPoints: 0.5, -1, 0.5, 2), [0.05: 43.146, 0.3: 78.211, 0.95: 104.393, 1.2: 108.478]),
    ]
    for (timingFunction, drawnPositions) in springs {
      let spring = CASpringAnimation(keyPath: "position.x")
      spring.fromValue = 0
      spring.toValue = 100
      spring.damping = 5
      spring.beginTime = Constants.beginTime
      spring.duration = 1
      spring.timingFunction = timingFunction
      spring.fillMode = .forwards
      spring.isRemovedOnCompletion = false

      for (elapsedTime, drawnPosition) in drawnPositions {
        // when: evaluating the frame
        let frame = try self.frame([spring], at: elapsedTime).unwrap()

        // then: it's where the spring is drawn. Core Animation solves the timing function a bit less exactly
        expect(frame.midX, "\(timingFunction) at \(elapsedTime)").to(beApproximatelyEqual(to: drawnPosition, within: 0.6))
      }
    }
  }

  // MARK: - Helpers

  /// Returns the frame at a time since the animations began.
  private func frame(_ animations: [CAAnimation], at elapsedTime: TimeInterval) -> CGRect? {
    layer.animatedFrame(at: Constants.beginTime + elapsedTime, animations: animations)
  }

  private func basic(_ keyPath: String, _ from: Any, _ to: Any) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = from
    animation.toValue = to
    animation.beginTime = Constants.beginTime
    animation.duration = 1
    return animation
  }

  private func keyframes(_ values: [Any]) -> CAKeyframeAnimation {
    let animation = CAKeyframeAnimation(keyPath: "position.x")
    animation.values = values
    animation.beginTime = Constants.beginTime
    animation.duration = 1
    return animation
  }

  /// Returns a group whose animations begin with it.
  private func group(_ animations: [CAAnimation]) -> CAAnimationGroup {
    let group = CAAnimationGroup()
    animations.forEach { $0.beginTime = 0 }
    group.animations = animations
    group.beginTime = Constants.beginTime
    group.duration = 1
    return group
  }

  // MARK: - Constants

  private enum Constants {

    /// The time that the animations begin at.
    static let beginTime: TimeInterval = 1000
  }
}
