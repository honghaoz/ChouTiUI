//
//  FullSizeLayerTrackerTests.swift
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

class FullSizeLayerTrackerTests: XCTestCase {

  private let smallFrame = CGRect(x: 0, y: 0, width: 100, height: 100)
  private let largeFrame = CGRect(x: 0, y: 0, width: 200, height: 300)

  private var window: TestWindow!
  private var hostLayer: CALayer!
  private var sublayer: CALayer!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    hostLayer = CALayer()
    hostLayer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    hostLayer.frame = smallFrame
    window.layer.addSublayer(hostLayer)
    sublayer = CALayer()
    hostLayer.addFullSizeSublayer(sublayer)

    wait(timeout: 0.05)
  }

  override func tearDown() {
    window = nil
    hostLayer = nil
    sublayer = nil

    super.tearDown()
  }

  // MARK: - Match

  func test_trackedMidResize() {
    // given: a host layer in the middle of a resize
    startResize()

    // when: a layer is added
    let lateSublayer = CALayer()
    hostLayer.addFullSizeSublayer(lateSublayer)

    // then: it's at the bounds on screen for the rest of the resize
    expectMatch(lateSublayer)
  }

  func test_removedAndAddedBackMidResize() {
    // given: a sublayer that is removed in the middle of a resize
    startResize()
    sublayer.removeFromSuperlayer()
    wait(timeout: 0.05)

    // when: it's added back before the resize ends
    hostLayer.addFullSizeSublayer(sublayer)

    // then
    expectMatch(sublayer)
  }

  func test_resizedMidResize() {
    // given: a host layer in the middle of a resize
    startResize()

    // when: it resizes to somewhere else
    hostLayer.animateFrame(to: CGRect(x: 0, y: 0, width: 50, height: 400), timing: .easeInEaseOut(duration: Constants.resizeDuration))

    // then
    expectMatch(sublayer)
  }

  func test_boundsSetMidResize() {
    // given: a host layer in the middle of a resize
    startResize()

    // when: its bounds change without an animation
    hostLayer.frame = CGRect(x: 0, y: 0, width: 300, height: 150)

    // then
    expectMatch(sublayer)
  }

  func test_animationReplacedMidResize() {
    // given: a host layer in the middle of a resize
    hostLayer.bounds = largeFrame
    hostLayer.add(animation("bounds.size", from: smallFrame.size, to: largeFrame.size, duration: Constants.resizeDuration), forKey: "size")
    waitMidResize()

    // when: the animation is replaced after the bounds change
    hostLayer.bounds = smallFrame
    hostLayer.add(animation("bounds.size", from: CGSize(width: 150, height: 200), to: smallFrame.size), forKey: "size")

    // then: only the new animation is copied
    expect(sublayer.animationKeys()?.count) == 2
    expectMatch(sublayer)
  }

  func test_animationsRemovedMidResize() {
    // given: a host layer in the middle of a resize
    startResize()

    // when: its animations are removed
    hostLayer.removeAllAnimations()

    // then: the copies are removed too
    expect(sublayer.animationKeys()) == nil
    expectMatch(sublayer)
  }

  func test_widthAndHeightAnimateSeparately() {
    hostLayer.bounds = largeFrame
    hostLayer.add(animation("bounds.size.width", from: 100, to: 200, duration: 0.1), forKey: "width")
    hostLayer.add(animation("bounds.size.height", from: 100, to: 300, duration: 0.3), forKey: "height")

    expectMatch(sublayer)
  }

  func test_keyframes() {
    let animation = CAKeyframeAnimation(keyPath: "bounds")
    animation.values = [smallFrame, CGRect(x: 0, y: 0, width: 300, height: 50), largeFrame]
    animation.duration = 0.3
    hostLayer.add(animation, forKey: "keyframes")
    hostLayer.bounds = largeFrame

    expectMatch(sublayer)
  }

  func test_group() {
    let group = CAAnimationGroup()
    group.animations = [animation("bounds.size", from: smallFrame.size, to: largeFrame.size), animation("opacity", from: 0, to: 1)]
    group.duration = 0.3
    hostLayer.add(group, forKey: "group")
    hostLayer.bounds = largeFrame

    expectMatch(sublayer)
  }

  func test_animationWithoutBoundsChange() {
    hostLayer.add(animation("bounds.size", from: smallFrame.size, to: largeFrame.size), forKey: "pulse")

    expectMatch(sublayer)
  }

  func test_boundsOriginAnimates() {
    hostLayer.bounds.origin = CGPoint(x: 0, y: 80)
    hostLayer.add(animation("bounds.origin", from: CGPoint.zero, to: CGPoint(x: 0, y: 80)), forKey: "scroll")

    expectMatch(sublayer)
  }

  // MARK: - Animations

  func test_otherAnimationsAreKept() {
    // given: a sublayer with its own animation
    sublayer.add(animation("opacity", from: 0, to: 1), forKey: "opacity")

    // when: the host layer's animations change
    hostLayer.animateFrame(to: largeFrame, timing: .linear(duration: 0.3))
    hostLayer.removeAllAnimations()

    // then: the sublayer's own animation stays
    expect(sublayer.animationKeys()) == ["opacity"]
  }

  func test_removedMidResize_removesCopies() {
    // given: a tracked layer in the middle of a resize
    hostLayer.animateFrame(to: largeFrame, timing: .linear(duration: 0.3))
    expect(sublayer.animationKeys()) == ["position", "bounds.size"]

    // when: it's removed
    sublayer.removeFromSuperlayer()

    // then: it's at its size without animations
    expect(sublayer.animationKeys()) == nil
    expect(sublayer.frame) == largeFrame
  }

  func test_lastLayerRemoved_removesTracker() {
    // given: a host layer with a tracked sublayer and a tracked mask
    let maskLayer = CALayer()
    hostLayer.setFullSizeMask(maskLayer)

    // when: one of them is removed
    sublayer.removeFromSuperlayer()

    // then: the host layer is still observed
    expect(hostLayer.fullSizeLayerTracker) != nil
    expect(hostLayer.test.boundsKVOObservation) != nil

    // when: the other one is removed
    hostLayer.mask = nil

    // then: the host layer isn't observed anymore
    expect(hostLayer.fullSizeLayerTracker) == nil
    expect(hostLayer.test.boundsKVOObservation) == nil
  }

  func test_animationWithoutKey() {
    // given: a host layer with a full size layer
    let hostLayer = CALayer()
    hostLayer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    let layer = CALayer()
    hostLayer.addFullSizeSublayer(layer)

    // when: the size animates without a key, and another layer is added
    let animation = CABasicAnimation(keyPath: "bounds.size.width")
    animation.fromValue = 10
    animation.toValue = 200
    animation.duration = 1
    hostLayer.add(animation, forKey: nil)
    let otherLayer = CALayer()
    hostLayer.addFullSizeSublayer(otherLayer)

    // then: both have copies
    expect(layer.animationKeys()) == ["position.x", "bounds.size.width"]
    expect(otherLayer.animationKeys()) == ["position.x", "bounds.size.width"]

    // when: the animation is removed
    hostLayer.removeAllAnimations()

    // then: the copies are too
    expect(layer.animationKeys()) == nil
    expect(otherLayer.animationKeys()) == nil
  }

  func test_addedMidResize_transactionTimingFunction() throws {
    // given: a host layer in the middle of a linear resize
    let hostLayer = CALayer()
    hostLayer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    let animation = CABasicAnimation(keyPath: "bounds.size.width")
    animation.fromValue = 10
    animation.toValue = 200
    animation.duration = 1
    hostLayer.add(animation, forKey: "size")

    // when: a layer is added in a transaction that has a timing function
    let layer = CALayer()
    CATransaction.begin()
    CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeIn))
    hostLayer.addFullSizeSublayer(layer)
    let timingFunctions = layer.animations().map(\.timingFunction)
    CATransaction.commit()

    // then: the copies are linear too
    expect(timingFunctions) == [nil, nil]
  }

  func test_finishedAnimation_isReleased() {
    // given: a resize whose animation delegate retains the host layer
    weak var weakHostLayer: CALayer?
    autoreleasepool {
      let layer = CALayer()
      layer.frame = smallFrame
      window.layer.addSublayer(layer)
      layer.addFullSizeSublayer(CALayer())
      weakHostLayer = layer
      wait(timeout: 0.05)

      let animation = animation("bounds.size", from: smallFrame.size, to: largeFrame.size, duration: 0.1)
      let didStop = expectation(description: "the animation stops")
      animation.delegate = RetainingDelegate(layer) { didStop.fulfill() }
      layer.add(animation, forKey: "size")
      wait(for: [didStop], timeout: 5)

      // when: the host layer is removed after the resize
      layer.removeFromSuperlayer()
    }

    // then: the tracker doesn't keep the animation, so nothing keeps the host layer
    expect(weakHostLayer).toEventually(beNil())
  }

  func test_removedLayer_isReleased() {
    // given: a tracked layer that nothing else retains
    weak var weakLayer: CALayer?
    autoreleasepool {
      let layer = CALayer()
      hostLayer.addFullSizeSublayer(layer)
      weakLayer = layer

      // when: it's removed
      layer.removeFromSuperlayer()
    }
    CATransaction.flush()

    // then: the tracker doesn't keep it
    expect(weakLayer) == nil
  }

  // MARK: - Corners

  func test_corners() {
    // given: a host layer with round corners
    hostLayer.cornerRadius = 20
    hostLayer.cornerCurve = .continuous
    hostLayer.maskedCorners = [.layerMinXMinYCorner]

    // when: a background sublayer is added
    let backgroundLayer = CALayer()
    hostLayer.addBackgroundSublayer(backgroundLayer, at: 0)

    // then: it has the same corners
    expectSameCorners(backgroundLayer)

    // when: the corners change
    hostLayer.cornerRadius = 30
    hostLayer.cornerCurve = .circular
    hostLayer.maskedCorners = [.layerMaxXMaxYCorner]

    // then: it still has the same corners, without an animation
    expectSameCorners(backgroundLayer)
    expect(backgroundLayer.animationKeys()) == nil

    // then: other full size sublayers don't
    expect(sublayer.cornerRadius) == 0
    expect(sublayer.maskedCorners) == CALayer().maskedCorners
  }

  func test_corners_hostClips() {
    // given: a background sublayer in a host layer with round corners
    let backgroundLayer = CALayer()
    hostLayer.cornerRadius = 20
    hostLayer.addBackgroundSublayer(backgroundLayer, at: 0)
    hostLayer.add(animation("cornerRadius", from: 0, to: 20, duration: Constants.resizeDuration), forKey: "corner")
    hostLayer.add(animation("bounds.size", from: smallFrame.size, to: largeFrame.size, duration: Constants.resizeDuration), forKey: "size")
    expect(animatedKeyPaths(of: backgroundLayer)) == ["bounds.size", "cornerRadius", "position"]

    // when: the host layer clips
    hostLayer.masksToBounds = true

    // then: only the host layer rounds the corners
    expect(backgroundLayer.cornerRadius) == 0
    expect(animatedKeyPaths(of: backgroundLayer)) == ["bounds.size", "position"]

    // when: the host layer doesn't clip anymore
    hostLayer.masksToBounds = false

    // then: the background sublayer has the corners again
    expect(backgroundLayer.cornerRadius) == 20
    expect(animatedKeyPaths(of: backgroundLayer)) == ["bounds.size", "cornerRadius", "position"]
  }

  func test_corners_animated() {
    // given: a background sublayer and another full size sublayer
    let backgroundLayer = CALayer()
    hostLayer.addBackgroundSublayer(backgroundLayer, at: 0)
    CATransaction.flush()

    // when: the corner radius animates, and is sent somewhere else on the way
    hostLayer.cornerRadius = 40
    hostLayer.add(animation("cornerRadius", from: 0, to: 40, duration: Constants.resizeDuration), forKey: "first")
    wait(timeout: 0.1)
    hostLayer.cornerRadius = 10
    let second = animation("cornerRadius", from: 30, to: 0, duration: Constants.resizeDuration)
    second.isAdditive = true
    hostLayer.add(second, forKey: "second")

    // then: the background sublayer's corner radius is the same on screen
    for _ in 0 ..< 10 {
      wait(timeout: 0.01)
      expect(backgroundLayer.presentation()?.cornerRadius) == hostLayer.presentation()?.cornerRadius
    }
    expect(backgroundLayer.presentation()?.cornerRadius) != 10
    expect(sublayer.animationKeys()) == nil

    // when: the animations are removed
    hostLayer.removeAllAnimations()

    // then
    expect(backgroundLayer.animationKeys()) == nil
    expect(backgroundLayer.cornerRadius) == 10
  }

  func test_corners_host() {
    // given: a layer that has the host layer's corners and extends past its edges
    hostLayer.cornerRadius = 20
    hostLayer.maskedCorners = [.layerMinXMinYCorner]
    let borderLayer = CALayer()
    hostLayer.addFullSizeSublayer(borderLayer, expandedBy: 2, corners: .host)

    for masksToBounds in [false, true] {
      // when: the host layer clips or doesn't
      hostLayer.masksToBounds = masksToBounds

      // then: the layer has the corners, with a radius for its size
      expect(borderLayer.cornerRadius) == 22
      expect(borderLayer.maskedCorners) == [.layerMinXMinYCorner]
    }

    // when: the corners and the expansion change
    hostLayer.cornerRadius = 30
    hostLayer.addFullSizeSublayer(borderLayer, expandedBy: 1, corners: .host)

    // then
    expect(borderLayer.cornerRadius) == 31
  }

  func test_onCornersChange() {
    // given: a host layer whose corners are observed, without tracked layers
    let hostLayer = CALayer()
    let sublayer = CALayer()
    var cornerRadii: [CGFloat] = []
    var clips: [Bool] = []
    let tracker = hostLayer.makeFullSizeLayerTrackerIfNeeded()
    tracker.onCornersChange = {
      cornerRadii.append($0.cornerRadius)
      clips.append($0.masksToBounds)
    }

    // when: the corners change, and whether the layer clips
    hostLayer.cornerRadius = 10
    hostLayer.masksToBounds = true

    // then
    expect(cornerRadii) == [10, 10]
    expect(clips) == [false, true]

    // when: the last tracked layer leaves
    hostLayer.addFullSizeSublayer(sublayer)
    sublayer.removeFromSuperlayer()

    // then: the tracker stays
    expect(hostLayer.fullSizeLayerTracker) === tracker

    // when: nothing observes the corners
    hostLayer.addFullSizeSublayer(sublayer)
    tracker.onCornersChange = nil

    // then: the tracker stays for its tracked layer only
    expect(hostLayer.fullSizeLayerTracker) === tracker
    sublayer.removeFromSuperlayer()
    expect(hostLayer.fullSizeLayerTracker) == nil
  }

  // MARK: - Helpers

  private func animation(_ keyPath: String, from: Any, to: Any, duration: TimeInterval = 0.3) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = from
    animation.toValue = to
    animation.duration = duration
    return animation
  }

  private func animatedKeyPaths(of layer: CALayer) -> [String] {
    (layer.animationKeys() ?? []).compactMap { (layer.animation(forKey: $0) as? CAPropertyAnimation)?.keyPath }.sorted()
  }

  private func expectSameCorners(_ layer: CALayer, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(layer.cornerRadius, hostLayer.cornerRadius, file: file, line: line)
    XCTAssertEqual(layer.cornerCurve, hostLayer.cornerCurve, file: file, line: line)
    XCTAssertEqual(layer.maskedCorners, hostLayer.maskedCorners, file: file, line: line)
  }

  private func startResize() {
    hostLayer.animateFrame(to: largeFrame, timing: .linear(duration: Constants.resizeDuration))
    waitMidResize()
  }

  private func waitMidResize(file: StaticString = #filePath, line: UInt = #line) {
    wait(timeout: 0.1)
    XCTAssertNotNil(hostLayer.animationKeys(), "the resize should be running", file: file, line: line)
  }

  /// Expects a layer to be at the host layer's bounds on screen, while the animations run and after they end.
  private func expectMatch(_ layer: CALayer, file: StaticString = #filePath, line: UInt = #line) {
    var largestGap: CGFloat = 0
    for _ in 0 ..< 40 {
      wait(timeout: 0.01)
      let bounds = (hostLayer.presentation() ?? hostLayer).bounds
      let frame = (layer.presentation() ?? layer).frame
      largestGap = max(
        largestGap,
        abs(bounds.minX - frame.minX),
        abs(bounds.minY - frame.minY),
        abs(bounds.maxX - frame.maxX),
        abs(bounds.maxY - frame.maxY)
      )
    }
    XCTAssertLessThan(largestGap, 0.5, file: file, line: line)
    XCTAssertEqual(layer.frame, hostLayer.bounds, file: file, line: line)
  }

  // MARK: - Constants

  private enum Constants {

    /// Long enough that a resize can't finish before a test changes it, even on a stalled test machine.
    static let resizeDuration: TimeInterval = 5
  }
}

private final class RetainingDelegate: NSObject, CAAnimationDelegate {

  private let object: AnyObject
  private let onStop: () -> Void

  init(_ object: AnyObject, onStop: @escaping () -> Void) {
    self.object = object
    self.onStop = onStop
  }

  func animationDidStop(_ anim: CAAnimation, finished flag: Bool) {
    onStop()
  }
}
