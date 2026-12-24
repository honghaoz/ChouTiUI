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
    hostLayer.animateFrame(to: largeFrame, timing: .linear(duration: 0.3))
    wait(timeout: 0.1)

    // when: a layer is added
    let lateSublayer = CALayer()
    hostLayer.addFullSizeSublayer(lateSublayer)

    // then: it's at the bounds on screen for the rest of the resize
    expectMatch(lateSublayer)
  }

  func test_removedAndAddedBackMidResize() {
    // given: a sublayer that is removed in the middle of a resize
    hostLayer.animateFrame(to: largeFrame, timing: .linear(duration: 0.4))
    wait(timeout: 0.1)
    sublayer.removeFromSuperlayer()
    wait(timeout: 0.05)

    // when: it's added back before the resize ends
    hostLayer.addFullSizeSublayer(sublayer)

    // then
    expectMatch(sublayer)
  }

  func test_resizedMidResize() {
    // given: a host layer in the middle of a resize
    hostLayer.animateFrame(to: largeFrame, timing: .linear(duration: 0.3))
    wait(timeout: 0.1)

    // when: it resizes to somewhere else
    hostLayer.animateFrame(to: CGRect(x: 0, y: 0, width: 50, height: 400), timing: .easeInEaseOut(duration: 0.3))

    // then
    expectMatch(sublayer)
  }

  func test_boundsSetMidResize() {
    // given: a host layer in the middle of a resize
    hostLayer.animateFrame(to: largeFrame, timing: .linear(duration: 0.3))
    wait(timeout: 0.1)

    // when: its bounds change without an animation
    hostLayer.frame = CGRect(x: 0, y: 0, width: 300, height: 150)

    // then
    expectMatch(sublayer)
  }

  func test_animationReplacedMidResize() {
    // given: a host layer in the middle of a resize
    hostLayer.bounds = largeFrame
    hostLayer.add(animation("bounds.size", from: smallFrame.size, to: largeFrame.size), forKey: "size")
    wait(timeout: 0.1)

    // when: the animation is replaced after the bounds change
    hostLayer.bounds = smallFrame
    hostLayer.add(animation("bounds.size", from: CGSize(width: 150, height: 200), to: smallFrame.size), forKey: "size")

    // then: only the new animation is copied
    expect(sublayer.animationKeys()?.count) == 2
    expectMatch(sublayer)
  }

  func test_animationsRemovedMidResize() {
    // given: a host layer in the middle of a resize
    hostLayer.animateFrame(to: largeFrame, timing: .linear(duration: 0.3))
    wait(timeout: 0.1)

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

  // MARK: - Helpers

  private func animation(_ keyPath: String, from: Any, to: Any, duration: TimeInterval = 0.3) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = from
    animation.toValue = to
    animation.duration = duration
    return animation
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
}
