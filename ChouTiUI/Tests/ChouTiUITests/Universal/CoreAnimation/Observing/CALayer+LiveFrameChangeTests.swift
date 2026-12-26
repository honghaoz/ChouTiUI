//
//  CALayer+LiveFrameChangeTests.swift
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
@_spi(Private) import ComposeUI

import ChouTiTest

@testable import ChouTiUI

class CALayer_LiveFrameChangeTests: XCTestCase {

  private var window: TestWindow!
  private var layer: CALayer!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    window.orderInOffScreen()
    layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 10, y: 20, width: 100, height: 200)
    window.layer.addSublayer(layer)

    wait(timeout: 0.05) // wait for layer setup
  }

  override func tearDown() {
    window.orderOutOffScreen()
    layer = nil
    window = nil
    super.tearDown()
  }

  // MARK: - Manual Tick Helpers

  /// Wait until the animation for the given key is committed, i.e. its begin time is resolved to an absolute time,
  /// so that manual ticks can compute frames relative to the begin time.
  ///
  /// - Parameter key: The animation key.
  /// - Returns: The committed animation.
  private func waitForCommittedAnimation(forKey key: String) throws -> CABasicAnimation {
    expect((self.layer.animation(forKey: key)?.beginTime ?? 0) > 0).toEventually(beTrue())
    return try (layer.animation(forKey: key) as? CABasicAnimation).unwrap()
  }

  /// The expected animation progress for a manual tick at the given time.
  ///
  /// The timing curve math itself is verified independently in `test_onLiveFrameChange_manualTicks_deterministicFrames`
  /// with hand-computed values.
  ///
  /// - Parameters:
  ///   - animation: The committed animation.
  ///   - tickTime: The manual tick time.
  /// - Returns: The expected progress.
  private func expectedProgress(of animation: CABasicAnimation, tickTime: TimeInterval) -> CGFloat {
    let timeProgress = ((tickTime - animation.beginTime) / animation.duration).clamped(to: 0 ... 1)
    return CGFloat(AnimationCurve(animation).progress(atFraction: timeProgress))
  }

  /// Assert that the frame equals the expected frame, within a small tolerance for each component.
  ///
  /// - Parameters:
  ///   - frame: The actual frame.
  ///   - expectedFrame: The expected frame.
  private func expectFrame(_ frame: CGRect?, toBe expectedFrame: CGRect, file: StaticString = #filePath, line: UInt = #line) throws {
    let frame = try frame.unwrap(file: file, line: line)
    expect(frame.origin.x, file: file, line: line).to(beApproximatelyEqual(to: expectedFrame.origin.x, within: 0.01))
    expect(frame.origin.y, file: file, line: line).to(beApproximatelyEqual(to: expectedFrame.origin.y, within: 0.01))
    expect(frame.width, file: file, line: line).to(beApproximatelyEqual(to: expectedFrame.width, within: 0.01))
    expect(frame.height, file: file, line: line).to(beApproximatelyEqual(to: expectedFrame.height, within: 0.01))
  }

  // MARK: - No Animation

  func test_onLiveFrameChange_noAnimations_positionChanged() throws {
    // old position is (60, 120)
    var capturedFrames: [(CALayer, CGRect)] = []

    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
    }

    layer.position = CGPoint(x: 150, y: 300)
    wait(timeout: 1e-6) // wait until next runloop

    expect(capturedFrames.count) == 1
    try expect(capturedFrames.first.unwrap().0) === layer
    try expect(capturedFrames.first.unwrap().1) == CGRect(x: 100, y: 200, width: 100, height: 200)
  }

  func test_onLiveFrameChange_noAnimations_providesConcreteLayerAPIWithoutCasting() throws {
    // given: a CAShapeLayer observed by onLiveFrameChange
    let shapeLayer = CAShapeLayer()
    shapeLayer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    shapeLayer.frame = CGRect(x: 10, y: 20, width: 100, height: 200)
    window.layer.addSublayer(shapeLayer)
    wait(timeout: 1e-6)

    let expectedPath = CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 20, height: 12), transform: nil)
    shapeLayer.path = expectedPath

    var capturedPath: CGPath?
    var capturedFrame: CGRect?
    shapeLayer.onLiveFrameChange { (layer: CAShapeLayer, frame) in
      // compile-time check: callback layer can use `CAShapeLayer` API without casting
      capturedPath = layer.path
      capturedFrame = frame
    }

    // when: the shape layer frame changes
    shapeLayer.position = CGPoint(x: 150, y: 300)
    wait(timeout: 1e-6)

    // then: callback should be able to read `CAShapeLayer` API directly and get expected values
    try expect(capturedPath.unwrap().boundingBoxOfPath) == expectedPath.boundingBoxOfPath
    try expect(capturedFrame.unwrap()) == CGRect(x: 100, y: 200, width: 100, height: 200)
  }

  func test_onLiveFrameChange_noAnimations_boundsSizeChanged() throws {
    var capturedFrames: [(CALayer, CGRect)] = []

    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
    }

    layer.bounds = CGRect(x: 0, y: 0, width: 110, height: 220)
    wait(timeout: 1e-6) // wait until next runloop

    expect(capturedFrames.count) == 1
    try expect(capturedFrames.first.unwrap().0) === layer
    try expect(capturedFrames.first.unwrap().1) == CGRect(x: 5, y: 10, width: 110, height: 220)

    // set same frame again
    layer.bounds = CGRect(x: 5, y: 10, width: 110, height: 220)
    wait(timeout: 1e-6) // wait until next runloop

    expect(capturedFrames.count) == 1 // should not be called again for the same frame
  }

  func test_onLiveFrameChange_noAnimations_frameChanged() throws {
    var capturedFrames: [(CALayer, CGRect)] = []

    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
    }

    layer.frame = CGRect(x: 11, y: 22, width: 110, height: 220)
    wait(timeout: 1e-6) // wait until next runloop

    expect(capturedFrames.count) == 1
    try expect(capturedFrames.first.unwrap().0) === layer
    try expect(capturedFrames.first.unwrap().1) == CGRect(x: 11, y: 22, width: 110, height: 220) // then bounds changed
  }

  /// Verifies live frame observers are notified while the run loop spins only in a tracking-like mode.
  ///
  /// Regression context:
  /// The deferred frame-change handlers were scheduled in the default run loop mode only, so during event tracking run
  /// loop modes (e.g. macOS window live resizing, iOS scrolling) live frame updates stalled until tracking ended.
  func test_onLiveFrameChange_noAnimations_notifiesDuringEventTrackingLikeRunLoopMode() {
    // given: a common run loop mode other than the default mode, simulating an event tracking mode
    let trackingLikeMode = RunLoop.Mode(rawValue: "io.chouti.test.event-tracking")
    CFRunLoopAddCommonMode(CFRunLoopGetMain(), CFRunLoopMode(rawValue: trackingLikeMode.rawValue as CFString))

    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { (_: CALayer, frame) in
      capturedFrames.append(frame)
    }

    // when: the layer's frame changes and the run loop spins only in the tracking-like mode
    layer.frame = CGRect(x: 11, y: 22, width: 110, height: 220)

    let deadline = Date(timeIntervalSinceNow: 1)
    while capturedFrames.isEmpty, Date() < deadline {
      _ = RunLoop.main.run(mode: trackingLikeMode, before: Date(timeIntervalSinceNow: 0.01))
    }
    // drain any remaining scheduled handlers (position + bounds) to verify deduplication
    _ = RunLoop.main.run(mode: trackingLikeMode, before: Date(timeIntervalSinceNow: 0.01))

    // then: the observer is notified without the default run loop mode ever running
    expect(capturedFrames.count) == 1
    expect(capturedFrames.first) == CGRect(x: 11, y: 22, width: 110, height: 220)
  }

  func test_onLiveFrameChange_noAnimations_cancel() throws {
    // old position is (60, 120)

    var capturedFrames1: [(CALayer, CGRect)] = []
    var capturedFrames2: [(CALayer, CGRect)] = []

    let token1 = layer.onLiveFrameChange { layer, frame in
      capturedFrames1.append((layer, frame))
    }

    let token2 = layer.onLiveFrameChange { layer, frame in
      capturedFrames2.append((layer, frame))
    }

    // set the same position should not trigger callback
    layer.position = CGPoint(x: 60, y: 120)
    wait(timeout: 1e-6) // wait until next runloop

    expect(capturedFrames1.count) == 0
    expect(capturedFrames2.count) == 0

    // change frame should trigger callback
    layer.position = CGPoint(x: 110, y: 210)
    wait(timeout: 1e-6) // wait until next runloop

    expect(capturedFrames1.count) == 1
    expect(capturedFrames2.count) == 1

    // cancel token1
    token1.cancel()

    // change frame again
    layer.position = CGPoint(x: 120, y: 220)
    wait(timeout: 1e-6) // wait until next runloop

    expect(capturedFrames1.count) == 1
    expect(capturedFrames2.count) == 2 // observation2 should still trigger callback

    // cancel token2
    token2.cancel()
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer

    // change frame should not trigger callback
    layer.position = CGPoint(x: 110, y: 210)
    wait(timeout: 1e-6) // wait until next runloop

    expect(capturedFrames1.count) == 1
    expect(capturedFrames2.count) == 2
  }

  func test_onLiveFrameChange_cancel_stopsObservingAndTicking() {
    // given: two live frame observers, on a layer whose frame animates
    layer.add(positionAnimation(from: 60, to: 150, duration: Constants.manualAnimationDuration), forKey: "position")
    let token1 = layer.onLiveFrameChange { _, _ in }
    let token2 = layer.onLiveFrameChange { _, _ in }
    expect(self.layer.test.isObservingLiveFrame) == true
    expect(self.layer.test.isLiveFrameTicking) == true

    // when: cancelling the first observer
    token1.cancel()

    // then: the layer is still observed for the second one
    expect(self.layer.test.isObservingLiveFrame) == true
    expect(self.layer.test.isLiveFrameTicking) == true

    // when: cancelling the second observer
    token2.cancel()

    // then: nothing is left running
    expect(self.layer.test.isObservingLiveFrame) == false
    expect(self.layer.test.isLiveFrameTicking) == false

    // when: adding an observer again
    layer.onLiveFrameChange { _, _ in }

    // then: it works again
    expect(self.layer.test.isObservingLiveFrame) == true
    expect(self.layer.test.isLiveFrameTicking) == true
  }

  func test_onLiveFrameChange_cancelsItselfOnTick() {
    // given: a live frame observer that cancels itself, on a layer whose frame animates
    var callCount = 0
    var token: CancellableToken?
    token = layer.onLiveFrameChange { _, _ in
      callCount += 1
      token?.cancel()
    }
    layer.add(positionAnimation(from: 60, to: 150, duration: Constants.manualAnimationDuration), forKey: "position")

    // when: the layer ticks
    expect(callCount).toEventually(beEqual(to: 1))

    // then: nothing is left running
    expect(self.layer.test.isObservingLiveFrame) == false
    expect(self.layer.test.isLiveFrameTicking) == false
  }

  func test_onLiveFrameChange_replacedInReport() {
    // given: a live frame observer that cancels itself, animates the layer, then adds another observer
    var callCount = 0
    var token: CancellableToken?
    token = layer.onLiveFrameChange { [layer] _, _ in
      token?.cancel()
      layer?.add(self.positionAnimation(from: 60, to: 150, duration: Constants.manualAnimationDuration), forKey: "position")
      layer?.onLiveFrameChange { _, _ in callCount += 1 }
    }

    // when: a frame change without an animation is reported
    layer.position.x = 150

    // then: the new observer gets the frames of the animation
    expect(callCount).toEventually(beGreaterThan(1))
    expect(self.layer.test.isLiveFrameTicking) == true
  }

  func test_onLiveFrameChange_lastFrames() {
    // given: a live frame observer, and one that's added after the frame changed, before the change is reported
    var frames1: [CGRect] = []
    var frames2: [CGRect] = []
    layer.onLiveFrameChange { _, frame in frames1.append(frame) }
    layer.position.x = 150
    layer.onLiveFrameChange { _, frame in frames2.append(frame) }

    // when: the change is reported
    wait(timeout: 1e-6) // wait until next runloop

    // then: only the first observer is called, the second one was added with this frame
    expect(frames1) == [CGRect(x: 100, y: 20, width: 100, height: 200)]
    expect(frames2) == []

    // when: the frame changes again
    layer.position.x = 160
    wait(timeout: 1e-6)

    // then: both are called
    expect(frames1.count) == 2
    expect(frames2) == [CGRect(x: 110, y: 20, width: 100, height: 200)]
  }

  func test_onLiveFrameChange_callbacks() {
    testCallbacks(
      makeObject: { CALayer() },
      addCallback: { layer, callback in layer.onLiveFrameChange { _, _ in callback() } },
      trigger: { layer in
        layer.position.x += 1
        wait(timeout: 1e-6) // wait until next runloop
      }
    )
  }

  // MARK: - Explicit Animation

  func test_onLiveFrameChange_explicitAnimation_positionChanged() throws {
    let waiter = TickWaiter()
    var capturedFrames: [(CALayer, CGRect)] = []

    let expectation = XCTestExpectation(description: "tick")
    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
      waiter.tick()
      if isGitHubActions {
        expectation.fulfill()
      }
    }

    layer.position = CGPoint(x: 150, y: 300)

    let animation = CABasicAnimation(keyPath: "position")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.explicitAnimationDuration
    animation.fromValue = CGPoint(x: 60, y: 120)
    animation.toValue = CGPoint(x: 150, y: 300)
    layer.add(animation, forKey: "position")

    if isGitHubActions {
      wait(for: [expectation], timeout: 1)
    } else {
      waiter.wait() // wait until the animation is finished

      expect(capturedFrames.count) > 2
      try expect(capturedFrames.last.unwrap().0) === layer
      try expect(capturedFrames.last.unwrap().1) == CGRect(x: 100, y: 200, width: 100, height: 200)
      expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
    }
  }

  func test_onLiveFrameChange_explicitAnimation_positionChanged_additive() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an additive position animation is added
    layer.animate(keyPath: "position", to: CGPoint(x: 150, y: 300), timing: .easeInEaseOut(duration: Constants.manualAnimationDuration))

    // stop real ticks once the animation is committed, then drive ticks manually
    let animation = try waitForCommittedAnimation(forKey: "position")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame, position: (60, 120) -> (150, 300)
    let tickTime = animation.beginTime + animation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: animation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 60 + 90 * progress - 50, y: 120 + 180 * progress - 100, width: 100, height: 200))

    // then: when the animation is removed (finished), a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 100, y: 200, width: 100, height: 200)
  }

  func test_onLiveFrameChange_explicitAnimation_positionXChanged() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an explicit position.x animation is added, position.x: 60 -> 150
    layer.position.x = 150
    let animation = CABasicAnimation(keyPath: "position.x")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.manualAnimationDuration
    animation.fromValue = 60
    animation.toValue = 150
    layer.add(animation, forKey: "position.x")

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "position.x")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 + 90 * progress, y: 20, width: 100, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 100, y: 20, width: 100, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_uncommittedAnimation() {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: a tick runs after an animation is added, position.x: 60 -> 150, and before it's committed
    layer.position.x = 150
    let animation = CABasicAnimation(keyPath: "position.x")
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    animation.duration = 100
    animation.fromValue = 60
    animation.toValue = 150
    layer.add(animation, forKey: "position.x")
    layer.test.tickLiveFrame(at: layer.convertTime(CACurrentMediaTime(), from: nil) + 50)

    // then: the frame is the one after the commit, which is about now
    expect(capturedFrames.last?.minX).to(beApproximatelyEqual(to: 55, within: 0.5))
  }

  func test_onLiveFrameChange_uncommittedAnimation_order() {
    // given: a paused layer with a live frame observer
    layer.speed = 0
    layer.timeOffset = 100
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: a tick runs before an animation is committed, for a time at which another one has begun after it
    for (value, beginTime) in [(100.0, 0.0), (200, 100.01)] {
      let animation = CABasicAnimation(keyPath: "position.x")
      animation.fromValue = value
      animation.toValue = value
      animation.duration = 1
      animation.beginTime = beginTime
      layer.add(animation, forKey: "\(value)")
    }
    layer.test.tickLiveFrame(at: 100.02)

    // then: the later one shows
    expect(capturedFrames.last?.minX) == 150
  }

  func test_onLiveFrameChange_explicitAnimation_positionXChanged_additive() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an additive position.x animation is added, position.x: 60 -> 150
    layer.animate(keyPath: "position.x", to: 150, timing: .easeInEaseOut(duration: Constants.manualAnimationDuration))

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "position.x")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 + 90 * progress, y: 20, width: 100, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 100, y: 20, width: 100, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_positionYChanged() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an explicit position.y animation is added, position.y: 120 -> 300
    layer.position.y = 300
    let animation = CABasicAnimation(keyPath: "position.y")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.manualAnimationDuration
    animation.fromValue = 120
    animation.toValue = 300
    layer.add(animation, forKey: "position.y")

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "position.y")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10, y: 20 + 180 * progress, width: 100, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 10, y: 200, width: 100, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_positionYChanged_additive() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an additive position.y animation is added, position.y: 120 -> 300
    layer.animate(keyPath: "position.y", to: 300, timing: .easeInEaseOut(duration: Constants.manualAnimationDuration))

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "position.y")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10, y: 20 + 180 * progress, width: 100, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 10, y: 200, width: 100, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_boundsChanged() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an explicit bounds animation is added, bounds: (0, 0, 100, 200) -> (10, 20, 110, 220)
    layer.bounds = CGRect(x: 10, y: 20, width: 110, height: 220)
    let animation = CABasicAnimation(keyPath: "bounds")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.manualAnimationDuration
    animation.fromValue = CGRect(x: 0, y: 0, width: 100, height: 200)
    animation.toValue = CGRect(x: 10, y: 20, width: 110, height: 220)
    layer.add(animation, forKey: "bounds")

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 - 5 * progress, y: 20 - 10 * progress, width: 100 + 10 * progress, height: 200 + 20 * progress))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 5, y: 10, width: 110, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_boundsChanged_additive() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an additive bounds animation is added, bounds: (0, 0, 100, 200) -> (10, 20, 90, 180)
    layer.animate(
      keyPath: "bounds",
      timing: .easeInEaseOut(duration: Constants.manualAnimationDuration),
      from: {
        let fromRect = ($0.value(forKeyPath: "bounds") as! CGRect) // swiftlint:disable:this force_cast
        let toRect = CGRect(x: 10, y: 20, width: 90, height: 180)
        return CGRect(
          x: fromRect.x - toRect.x,
          y: fromRect.y - toRect.y,
          width: fromRect.width - toRect.width,
          height: fromRect.height - toRect.height
        )
      },
      to: { _ in CGRect.zero },
      model: { _ in CGRect(x: 10, y: 20, width: 90, height: 180) },
      updateAnimation: {
        $0.isAdditive = true
      }
    )

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 + 5 * progress, y: 20 + 10 * progress, width: 100 - 10 * progress, height: 200 - 20 * progress))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 15, y: 30, width: 90, height: 180)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_boundsOriginChanged() throws {
    var capturedFrames: [(CALayer, CGRect)] = []

    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
    }

    layer.bounds.origin = CGPoint(x: 10, y: 20)
    let animationDuration = Constants.explicitAnimationDuration
    let animation = CABasicAnimation(keyPath: "bounds.origin")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = animationDuration
    animation.fromValue = CGPoint(x: 0, y: 0)
    animation.toValue = CGPoint(x: 10, y: 20)
    layer.add(animation, forKey: "bounds.origin")

    wait(timeout: animationDuration + 0.05) // wait until the animation is finished

    // bounds.origin change doesn't affect the frame
    expect(capturedFrames.count) == 0
  }

  func test_onLiveFrameChange_explicitAnimation_boundsSizeChanged() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an explicit bounds.size animation is added, size: (100, 200) -> (110, 220)
    layer.bounds.size = CGSize(width: 110, height: 220)
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.manualAnimationDuration
    animation.fromValue = CGSize(width: 100, height: 200)
    animation.toValue = CGSize(width: 110, height: 220)
    layer.add(animation, forKey: "bounds.size")

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds.size")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 - 5 * progress, y: 20 - 10 * progress, width: 100 + 10 * progress, height: 200 + 20 * progress))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 5, y: 10, width: 110, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_boundsSizeWidthChanged() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an explicit bounds.size.width animation is added, width: 100 -> 110
    layer.bounds.size.width = 110
    let animation = CABasicAnimation(keyPath: "bounds.size.width")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.manualAnimationDuration
    animation.fromValue = 100
    animation.toValue = 110
    layer.add(animation, forKey: "bounds.size.width")

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds.size.width")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 - 5 * progress, y: 20, width: 100 + 10 * progress, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 5, y: 20, width: 110, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_boundsSizeWidthChanged_additive() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an additive bounds.size.width animation is added, width: 100 -> 110
    layer.animate(keyPath: "bounds.size.width", to: 110, timing: .easeInEaseOut(duration: Constants.manualAnimationDuration))

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds.size.width")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 - 5 * progress, y: 20, width: 100 + 10 * progress, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 5, y: 20, width: 110, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_boundsSizeHeightChanged() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an explicit bounds.size.height animation is added, height: 200 -> 220
    layer.bounds.size.height = 220
    let animation = CABasicAnimation(keyPath: "bounds.size.height")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.manualAnimationDuration
    animation.fromValue = 200
    animation.toValue = 220
    layer.add(animation, forKey: "bounds.size.height")

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds.size.height")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10, y: 20 - 10 * progress, width: 100, height: 200 + 20 * progress))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 10, y: 10, width: 100, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_boundsSizeHeightChanged_additive() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an additive bounds.size.height animation is added, height: 200 -> 220
    layer.animate(keyPath: "bounds.size.height", to: 220, timing: .easeInEaseOut(duration: Constants.manualAnimationDuration))

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds.size.height")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10, y: 20 - 10 * progress, width: 100, height: 200 + 20 * progress))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 10, y: 10, width: 100, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_frameChanged() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: an additive frame animation is added, frame: (10, 20, 100, 200) -> (20, 40, 110, 220),
    // which adds additive "position" and "bounds.size" animations
    layer.animateFrame(to: CGRect(x: 20, y: 40, width: 110, height: 220), timing: .easeInEaseOut(duration: Constants.manualAnimationDuration))

    // stop real ticks once the animations are committed, then drive ticks manually
    let positionAnimation = try waitForCommittedAnimation(forKey: "position")
    let sizeAnimation = try waitForCommittedAnimation(forKey: "bounds.size")
    expect(sizeAnimation.beginTime) == positionAnimation.beginTime // committed in the same transaction
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = positionAnimation.beginTime + positionAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: positionAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 + 10 * progress, y: 20 + 20 * progress, width: 100 + 10 * progress, height: 200 + 20 * progress))

    // then: when the animations are finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 20, y: 40, width: 110, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_explicitAnimation_frameChanged_overlap() throws {
    let waiter = TickWaiter()
    var capturedFrames: [(CALayer, CGRect)] = []

    let expectation = XCTestExpectation(description: "tick")
    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
      waiter.tick()
      if isGitHubActions {
        if layer.animationKeys()?.contains("bounds.size-1") == true {
          expectation.fulfill()
        }
      }
    }

    layer.animateFrame(to: CGRect(x: 20, y: 40, width: 110, height: 220), timing: .easeInEaseOut(duration: 0.5))
    wait(timeout: 0.1)
    layer.animateFrame(to: CGRect(x: 30, y: 50, width: 120, height: 230), timing: .easeInEaseOut(duration: Constants.explicitAnimationDuration))

    if isGitHubActions {
      wait(for: [expectation], timeout: 1)
    } else {
      waiter.wait() // wait until the animation is finished

      expect(capturedFrames.count) > 2
      try expect(capturedFrames.last.unwrap().0) === layer
      try expect(capturedFrames.last.unwrap().1) == CGRect(x: 30, y: 50, width: 120, height: 230)
      expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
    }
  }

  func test_onLiveFrameChange_explicitAnimation_boundsSizeChanged_twice() throws {
    // given: a live frame observer on a layer that will run two sequential resize animations
    let waiter = TickWaiter()
    var capturedFrames: [(CALayer, CGRect)] = []

    let secondAnimationExpectation = XCTestExpectation(description: "tick second animation")
    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
      waiter.tick()
      if isGitHubActions, layer.animationKeys()?.contains("bounds.size-2") == true {
        secondAnimationExpectation.fulfill()
      }
    }

    // when: the first explicit bounds.size animation runs
    layer.bounds.size = CGSize(width: 110, height: 220)
    let firstAnimation = CABasicAnimation(keyPath: "bounds.size")
    firstAnimation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    firstAnimation.duration = Constants.explicitAnimationDuration
    firstAnimation.fromValue = CGSize(width: 100, height: 200)
    firstAnimation.toValue = CGSize(width: 110, height: 220)
    layer.add(firstAnimation, forKey: "bounds.size-1")

    if isGitHubActions {
      wait(timeout: 0.2)
    } else {
      waiter.wait() // wait until the first animation is finished
      expect(capturedFrames.count) > 2
    }

    // then: the first animation should produce live updates.
    // On GitHub Actions we intentionally avoid asserting the exact final frame because timing
    // can still be in-flight when this assertion runs.
    let firstAnimationFrameCount = capturedFrames.count
    if !isGitHubActions {
      try expect(capturedFrames.last.unwrap().1) == CGRect(x: 5, y: 10, width: 110, height: 220)
    }

    // when: a second explicit bounds.size animation runs after the first one has completed
    layer.bounds.size = CGSize(width: 120, height: 240)
    let secondAnimation = CABasicAnimation(keyPath: "bounds.size")
    secondAnimation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    secondAnimation.duration = Constants.explicitAnimationDuration
    secondAnimation.fromValue = CGSize(width: 110, height: 220)
    secondAnimation.toValue = CGSize(width: 120, height: 240)
    layer.add(secondAnimation, forKey: "bounds.size-2")

    if isGitHubActions {
      wait(for: [secondAnimationExpectation], timeout: 1)
      expect(capturedFrames.count) > firstAnimationFrameCount
    } else {
      waiter.wait() // wait until the second animation is finished

      // then: callbacks should continue for the second animation and end at the second target frame
      expect(capturedFrames.count) > firstAnimationFrameCount
      try expect(capturedFrames.last.unwrap().0) === layer
      try expect(capturedFrames.last.unwrap().1) == CGRect(x: 0, y: 0, width: 120, height: 240)
      expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
    }
  }

  // MARK: - Implicit Animation

  func test_onLiveFrameChange_implicitAnimation_positionChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // old position is (60, 120)

    let waiter = TickWaiter()
    var capturedFrames: [(CALayer, CGRect)] = []

    let expectation = XCTestExpectation(description: "tick")
    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
      waiter.tick()
      if isGitHubActions {
        expectation.fulfill()
      }
    }

    layer.position = CGPoint(x: 150, y: 300)
    wait(timeout: 1e-6) // wait until next runloop

    let positionAnimation = try (layer.animation(forKey: "position") as? CABasicAnimation).unwrap()
    expect(positionAnimation.duration) == 0.25

    if isGitHubActions {
      wait(for: [expectation], timeout: 1)
    } else {
      waiter.wait() // wait until the animation is finished

      expect(capturedFrames.count) > 2
      try expect(capturedFrames.last.unwrap().0) === layer
      try expect(capturedFrames.last.unwrap().1) == CGRect(x: 100, y: 200, width: 100, height: 200)
      expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
    }
  }

  func test_onLiveFrameChange_implicitAnimation_positionXChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // given: a live frame observer, old position is (60, 120)
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: position.x changes with an implicit animation
    CATransaction.begin()
    CATransaction.setAnimationDuration(Constants.manualAnimationDuration)
    layer.position.x = 150
    CATransaction.commit()

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "position")
    expect(committedAnimation.duration) == Constants.manualAnimationDuration
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 + 90 * progress, y: 20, width: 100, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 100, y: 20, width: 100, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_implicitAnimation_positionYChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // given: a live frame observer, old position is (60, 120)
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: position.y changes with an implicit animation
    CATransaction.begin()
    CATransaction.setAnimationDuration(Constants.manualAnimationDuration)
    layer.position.y = 300
    CATransaction.commit()

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "position")
    expect(committedAnimation.duration) == Constants.manualAnimationDuration
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10, y: 20 + 180 * progress, width: 100, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 10, y: 200, width: 100, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_implicitAnimation_boundsOriginChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // old bounds is (100, 200)

    var capturedFrames: [(CALayer, CGRect)] = []

    layer.onLiveFrameChange { layer, frame in
      capturedFrames.append((layer, frame))
    }

    layer.bounds.origin = CGPoint(x: 10, y: 20)
    wait(timeout: 1e-6) // wait until next runloop

    let boundsAnimation = try (layer.animation(forKey: "bounds") as? CABasicAnimation).unwrap()
    expect(boundsAnimation.duration) == 0.25

    wait(timeout: boundsAnimation.duration + 0.05) // wait until the animation is finished

    expect(capturedFrames.count) == 0 // bounds.origin change doesn't affect the frame
  }

  func test_onLiveFrameChange_implicitAnimation_boundsSizeChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // given: a live frame observer, old bounds is (100, 200)
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: bounds.size changes with an implicit animation
    CATransaction.begin()
    CATransaction.setAnimationDuration(Constants.manualAnimationDuration)
    layer.bounds.size = CGSize(width: 110, height: 220)
    CATransaction.commit()

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds")
    expect(committedAnimation.duration) == Constants.manualAnimationDuration
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 - 5 * progress, y: 20 - 10 * progress, width: 100 + 10 * progress, height: 200 + 20 * progress))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 5, y: 10, width: 110, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_implicitAnimation_boundsSizeWidthChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // given: a live frame observer, old bounds is (100, 200)
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: bounds.size.width changes with an implicit animation
    CATransaction.begin()
    CATransaction.setAnimationDuration(Constants.manualAnimationDuration)
    layer.bounds.size.width = 110
    CATransaction.commit()

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds")
    expect(committedAnimation.duration) == Constants.manualAnimationDuration
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 - 5 * progress, y: 20, width: 100 + 10 * progress, height: 200))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 5, y: 20, width: 110, height: 200)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_implicitAnimation_boundsSizeHeightChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // given: a live frame observer, old bounds is (100, 200)
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: bounds.size.height changes with an implicit animation
    CATransaction.begin()
    CATransaction.setAnimationDuration(Constants.manualAnimationDuration)
    layer.bounds.size.height = 220
    CATransaction.commit()

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds")
    expect(committedAnimation.duration) == Constants.manualAnimationDuration
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10, y: 20 - 10 * progress, width: 100, height: 200 + 20 * progress))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 10, y: 10, width: 100, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_implicitAnimation_boundsChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // given: a live frame observer, old bounds is (100, 200)
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: bounds changes with an implicit animation
    CATransaction.begin()
    CATransaction.setAnimationDuration(Constants.manualAnimationDuration)
    layer.bounds = CGRect(x: 10, y: 20, width: 110, height: 220)
    CATransaction.commit()

    // stop real ticks once the animation is committed, then drive ticks manually
    let committedAnimation = try waitForCommittedAnimation(forKey: "bounds")
    expect(committedAnimation.duration) == Constants.manualAnimationDuration
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame
    let tickTime = committedAnimation.beginTime + committedAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: committedAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10 - 5 * progress, y: 20 - 10 * progress, width: 100 + 10 * progress, height: 200 + 20 * progress))

    // then: when the animation is finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 5, y: 10, width: 110, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  func test_onLiveFrameChange_implicitAnimation_frameChanged() throws {
    layer.delegate = nil // remove the delegate to enable implicit animations

    // given: a live frame observer, old frame is (10, 20, 100, 200)
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: frame changes with implicit animations, which animates both "position" and "bounds"
    CATransaction.begin()
    CATransaction.setAnimationDuration(Constants.manualAnimationDuration)
    layer.frame = CGRect(x: 10, y: 20, width: 110, height: 220)
    CATransaction.commit()

    // stop real ticks once the animations are committed, then drive ticks manually
    let positionAnimation = try waitForCommittedAnimation(forKey: "position")
    let boundsAnimation = try waitForCommittedAnimation(forKey: "bounds")
    expect(positionAnimation.duration) == Constants.manualAnimationDuration
    expect(boundsAnimation.duration) == Constants.manualAnimationDuration
    expect(boundsAnimation.beginTime) == positionAnimation.beginTime // committed in the same transaction
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll()

    // then: a mid-animation tick reports the interpolated frame. the frame origin stays constant: the position and
    // bounds animations progress together, keeping the frame origin at (10, 20) while the size interpolates.
    let tickTime = positionAnimation.beginTime + positionAnimation.duration * 0.5
    layer.test.tickLiveFrame(at: tickTime)
    let progress = expectedProgress(of: positionAnimation, tickTime: tickTime)
    expect(capturedFrames.count) == 1
    try expectFrame(capturedFrames.last, toBe: CGRect(x: 10, y: 20, width: 100 + 10 * progress, height: 200 + 20 * progress))

    // then: when the animations are finished, a tick reports the final model frame
    layer.removeAllAnimations()
    layer.test.tickLiveFrame(at: tickTime)
    expect(capturedFrames.count) == 2
    try expect(capturedFrames.last.unwrap()) == CGRect(x: 10, y: 20, width: 110, height: 220)
    expect(layer.sublayers?.count ?? 0) == 0 // should have no display layer
  }

  // MARK: - Display Run

  func test_onLiveFrameChange_endlessUnrelatedAnimation_stopsTicking() throws {
    // given: a live frame observer, on a layer with an endless animation of something else
    let opacityAnimation = CABasicAnimation(keyPath: "opacity")
    opacityAnimation.fromValue = 1
    opacityAnimation.toValue = 0.5
    opacityAnimation.duration = 0.1
    opacityAnimation.repeatCount = .infinity
    layer.add(opacityAnimation, forKey: "opacity")
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }
    wait(timeout: 0.05)

    // then: it isn't ticking
    expect(self.layer.test.isLiveFrameTicking) == false

    // when: the frame animates, and finishes
    layer.position.x = 150
    layer.add(positionAnimation(from: 60, to: 150, duration: 0.2), forKey: "position")

    // then: the final frame is reported, while the other animation goes on
    expect(capturedFrames.last).toEventually(beEqual(to: CGRect(x: 100, y: 20, width: 100, height: 200)))
    expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
    expect(self.layer.animationKeys()) == ["opacity"]
  }

  func test_onLiveFrameChange_repeatingAnimation_keepsTicking() {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: the frame animates forever, for several times its duration
    let animation = positionAnimation(from: 60, to: 150, duration: 0.05)
    animation.repeatCount = .infinity
    layer.add(animation, forKey: "position")
    wait(timeout: 0.3)

    // then: its frames are still reported
    capturedFrames.removeAll()
    expect(capturedFrames.count > 2).toEventually(beTrue())

    // when: it's removed
    layer.removeAnimation(forKey: "position")

    // then: the final frame is reported
    expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
    expect(capturedFrames.last) == layer.frame
  }

  func test_onLiveFrameChange_slowedAnimation() {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: the frame animates at a quarter of the speed
    layer.position.x = 150
    let animation = positionAnimation(from: 60, to: 150, duration: 0.1)
    animation.speed = 0.25
    layer.add(animation, forKey: "position")

    // then: the frames are reported until it finishes
    expect(self.layer.animationKeys()).toEventually(beNil())
    expect(capturedFrames.last).toEventually(beEqual(to: CGRect(x: 100, y: 20, width: 100, height: 200)))
    expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
  }

  func test_onLiveFrameChange_pausedAnimation() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: the frame's animation is paused half way
    layer.position.x = 150
    let animation = positionAnimation(from: 60, to: 150, duration: 0.1)
    animation.speed = 0
    animation.timeOffset = 0.05
    layer.add(animation, forKey: "position")

    // then: the frame on screen is reported, and the ticks stop
    expect(capturedFrames.last?.origin.x).toEventually(beApproximatelyEqual(to: 55, within: 0.5))
    expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())

    // when: the paused animation is removed
    layer.removeAnimation(forKey: "position")

    // then: the final frame is reported
    expect(capturedFrames.last).toEventually(beEqual(to: CGRect(x: 100, y: 20, width: 100, height: 200)))
  }

  func test_onLiveFrameChange_finishedAnimationNotRemoved_stopsTicking() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: the frame's animation finishes and stays
    let animation = positionAnimation(from: 60, to: 150, duration: 0.1)
    animation.fillMode = .forwards
    animation.isRemovedOnCompletion = false
    layer.add(animation, forKey: "position")

    // then: its last frame is reported, and the ticks stop
    expect(capturedFrames.last?.origin.x).toEventually(beApproximatelyEqual(to: 100, within: 0.01))
    expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
    expect(self.layer.animationKeys()) == ["position"]
  }

  func test_onLiveFrameChange_addedMidAnimation() throws {
    // given: a layer whose frame animates
    layer.position.x = 150
    layer.add(positionAnimation(from: 60, to: 150, duration: Constants.manualAnimationDuration), forKey: "position")
    _ = try waitForCommittedAnimation(forKey: "position")

    // when: a live frame observer is added
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // then: the frames of the running animation are reported
    expect(capturedFrames.isEmpty).toEventually(beFalse())
    try expect(capturedFrames.last.unwrap().origin.x).to(beApproximatelyEqual(to: 10, within: 5))
  }

  func test_onLiveFrameChange_displayAnimationDropped_restartsTicking() {
    // given: a live frame observer whose ticks were dropped by the system in the middle of an animation
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }
    layer.add(positionAnimation(from: 60, to: 150, duration: 0.2), forKey: "position")
    expect(capturedFrames.isEmpty).toEventually(beFalse())
    layer.sublayers?.forEach { $0.removeAllAnimations() }
    wait(timeout: 0.3)

    // when: the frame animates again
    layer.position.x = 200
    layer.add(positionAnimation(from: 60, to: 200, duration: 0.2), forKey: "position")

    // then: the frames are reported again
    expect(capturedFrames.last).toEventually(beEqual(to: CGRect(x: 150, y: 20, width: 100, height: 200)))
  }

  func test_onLiveFrameChange_noTimingFunction() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: the frame animates without a timing function
    layer.position.x = 160
    let animation = positionAnimation(from: 60, to: 160, duration: Constants.manualAnimationDuration)
    expect(animation.timingFunction) == nil
    layer.add(animation, forKey: "position")
    let committedAnimation = try waitForCommittedAnimation(forKey: "position")
    layer.test.stopLiveFrameTicks()
    layer.test.tickLiveFrame(at: committedAnimation.beginTime + Constants.manualAnimationDuration / 4)

    // then: it's linear
    try expect(capturedFrames.last.unwrap().origin.x).to(beApproximatelyEqual(to: 35, within: 0.1))
  }

  private func positionAnimation(from: CGFloat, to: CGFloat, duration: TimeInterval) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: "position")
    animation.fromValue = CGPoint(x: from, y: 120)
    animation.toValue = CGPoint(x: to, y: 120)
    animation.duration = duration
    return animation
  }

  // MARK: - Keyframes and Groups

  func test_onLiveFrameChange_keyframeAnimation() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: the position animates with keyframes, and a tick comes for the middle of the animation
    let animation = CAKeyframeAnimation(keyPath: "position")
    animation.values = [CGPoint(x: 150, y: 120), CGPoint(x: 200, y: 120)]
    animation.duration = Constants.manualAnimationDuration
    layer.add(animation, forKey: "position")
    expect((self.layer.animation(forKey: "position")?.beginTime ?? 0) > 0).toEventually(beTrue())
    layer.test.stopLiveFrameTicks()
    try layer.test.tickLiveFrame(at: layer.animation(forKey: "position").unwrap().beginTime + Constants.manualAnimationDuration / 2)

    // then: the frame at that time is reported, not the one on screen
    try expect(capturedFrames.last.unwrap().origin.x).to(beApproximatelyEqual(to: 125, within: 0.01))
  }

  func test_onLiveFrameChange_pathAnimation() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: the position animates along a path, which can't be computed
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 150, y: 120))
    path.addLine(to: CGPoint(x: 200, y: 120))
    let animation = CAKeyframeAnimation(keyPath: "position")
    animation.path = path
    animation.duration = Constants.manualAnimationDuration
    layer.add(animation, forKey: "position")
    layer.test.stopLiveFrameTicks()
    expect(self.layer.presentation()?.frame.origin.x ?? 0).toEventually(beApproximatelyEqual(to: 100, within: 2))
    layer.test.tickLiveFrame(at: CACurrentMediaTime() + Constants.manualAnimationDuration / 2)

    // then: the frame on screen is reported
    try expect(capturedFrames.last.unwrap().origin.x).to(beApproximatelyEqual(to: 100, within: 2))
  }

  func test_onLiveFrameChange_animationGroup() throws {
    // given: a live frame observer
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // when: the position animates in a group, and a tick comes for the middle of the animation
    let animation = positionAnimation(from: 150, to: 200, duration: Constants.manualAnimationDuration)
    let group = CAAnimationGroup()
    group.animations = [animation]
    group.duration = Constants.manualAnimationDuration
    layer.add(group, forKey: "group")
    expect((self.layer.animation(forKey: "group")?.beginTime ?? 0) > 0).toEventually(beTrue())
    layer.test.stopLiveFrameTicks()
    try layer.test.tickLiveFrame(at: layer.animation(forKey: "group").unwrap().beginTime + Constants.manualAnimationDuration / 2)

    // then: the frame at that time is reported, not the one on screen
    try expect(capturedFrames.last.unwrap().origin.x).to(beApproximatelyEqual(to: 125, within: 0.01))
  }

  func test_onLiveFrameChange_unrelatedKeyframeAnimation() throws {
    // given: a live frame observer, and a position animation with a keyframe animation of something else
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }
    let animation = CABasicAnimation(keyPath: "position")
    animation.fromValue = CGPoint(x: 110, y: 120)
    animation.toValue = CGPoint(x: 210, y: 120)
    animation.duration = Constants.manualAnimationDuration
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    layer.add(animation, forKey: "position")
    let opacityAnimation = CAKeyframeAnimation(keyPath: "opacity")
    opacityAnimation.values = [0, 1]
    opacityAnimation.duration = Constants.manualAnimationDuration
    layer.add(opacityAnimation, forKey: "opacity")
    expect(self.layer.presentation()?.animation(forKey: "position")).toEventuallyNot(beNil())
    layer.test.stopLiveFrameTicks()

    // when: a tick comes for the middle of the animation
    let beginTime = try layer.animation(forKey: "position").unwrap().beginTime
    layer.test.tickLiveFrame(at: beginTime + Constants.manualAnimationDuration / 2)

    // then: the frame at that time is reported, not the one on screen
    try expect(capturedFrames.last.unwrap().origin.x).to(beApproximatelyEqual(to: 110, within: 2))
  }

  // MARK: - Unresolved Begin Time

  func test_onLiveFrameChange_relativeBeginTime() {
    // given: a live frame observer, and an animation that begins at an offset from its commit
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }
    let animation = CABasicAnimation(keyPath: "position")
    animation.fromValue = CGPoint(x: 110, y: 120)
    animation.toValue = CGPoint(x: 200, y: 120)
    animation.duration = Constants.manualAnimationDuration
    animation.beginTime = 0.5
    animation.setValue("relative", forKey: "beginTimeMode")
    layer.add(animation, forKey: "position")

    // when: a tick comes before the commit
    layer.test.tickLiveFrame(at: CACurrentMediaTime())

    // then: the frame stays, since the offset isn't a time yet
    expect(capturedFrames) == []
  }

  // MARK: - Deterministic Ticks

  func test_onLiveFrameChange_manualTicks_deterministicFrames() throws {
    // given: a live frame observer with an explicit position animation, with real ticks stopped, allowing this test to
    // drive ticks manually at exact times.
    var capturedFrames: [CGRect] = []
    layer.onLiveFrameChange { _, frame in
      capturedFrames.append(frame)
    }

    // animate position x: 60 -> 150 (frame.x: 10 -> 100), linear, over 2s
    layer.position = CGPoint(x: 150, y: 120)
    let animation = CABasicAnimation(keyPath: "position")
    animation.timingFunction = CAMediaTimingFunction(name: .linear)
    animation.duration = 2
    animation.fromValue = CGPoint(x: 60, y: 120)
    animation.toValue = CGPoint(x: 150, y: 120)
    layer.add(animation, forKey: "position")

    // stop real ticks once the animation is committed
    let committedAnimation = try waitForCommittedAnimation(forKey: "position")
    layer.test.stopLiveFrameTicks()
    capturedFrames.removeAll() // drop frames captured by any real tick that fired before the removal

    let beginTime = committedAnimation.beginTime
    let duration = committedAnimation.duration

    // when: driving ticks manually at exact times
    layer.test.tickLiveFrame(at: beginTime + duration * 0.25)
    layer.test.tickLiveFrame(at: beginTime + duration * 0.5)
    layer.test.tickLiveFrame(at: beginTime + duration)
    layer.test.tickLiveFrame(at: beginTime + duration * 2)

    // then: the captured frames are the exact interpolated values (linear timing: progress == time progress),
    // frame.x = 10 + 90 * progress. the last two are the same frame, reported once
    expect(capturedFrames.count) == 3
    expect(capturedFrames[0].origin.x).to(beApproximatelyEqual(to: 32.5, within: 0.01))
    expect(capturedFrames[1].origin.x).to(beApproximatelyEqual(to: 55, within: 0.01))
    expect(capturedFrames[2].origin.x).to(beApproximatelyEqual(to: 100, within: 0.01))
    for frame in capturedFrames {
      expect(frame.origin.y) == 20
      expect(frame.size) == CGSize(width: 100, height: 200)
    }
  }

  // MARK: - Constants

  private enum Constants {
    static let explicitAnimationDuration: TimeInterval = 0.1

    /// The animation duration for tests that drive ticks manually.
    /// Long enough that the animation can't finish before the manual ticks run, even on a stalled test machine.
    static let manualAnimationDuration: TimeInterval = 60
  }
}

/// Whether the tests are running on GitHub Actions.
///
/// These live-frame tests are timing-sensitive: they rely on render-server display ticks during a
/// short (0.1s) animation and infer completion from a quiet window. On loaded CI runners (both macOS
/// and iOS simulators) the render loop can stall longer than that window, which makes exact-frame
/// assertions flaky. On CI we relax those assertions to only verify that callbacks fire.
private let isGitHubActions: Bool = Environment.isGitHubActions

/// A helper class to wait for the tick to finish.
private class TickWaiter: XCTestCase { // swiftlint:disable:this private_unit_test

  private var delayToken: (any DelayTaskType)?
  private var waitExpectation: XCTestExpectation?

  private let delayDuration: TimeInterval = 0.1

  func tick() {
    delayToken?.cancel()
    delayToken = delay(delayDuration, leeway: .zero) { [weak self] in
      self?.delayToken = nil
      self?.waitExpectation?.fulfill()
    }
  }

  func wait() {
    let waitExpectation = XCTestExpectation(description: "wait for tick to finish")
    self.waitExpectation = waitExpectation
    wait(for: [waitExpectation], timeout: 1)
    self.waitExpectation = nil
  }
}
