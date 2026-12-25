//
//  CALayer+FullSizeLayerTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 7/12/25.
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

class CALayer_FullSizeLayerTests: XCTestCase {

  func test_expansion() {
    // given: a host layer
    let hostLayer = CALayer()
    hostLayer.frame = CGRect(x: 0, y: 0, width: 100, height: 50)

    for (expansion, expectedFrame) in [(8.0, CGRect(x: -8, y: -8, width: 116, height: 66)), (-8, CGRect(x: 8, y: 8, width: 84, height: 34))] {
      // when: a sublayer and a mask are added with an expansion
      let sublayer = CALayer()
      hostLayer.addFullSizeSublayer(sublayer, expandedBy: expansion)
      let maskLayer = CALayer()
      hostLayer.setFullSizeMask(maskLayer, expandedBy: expansion)

      // then: they extend past the edges, or stay inside of them
      expect(sublayer.frame) == expectedFrame
      expect(maskLayer.frame) == expectedFrame
    }
  }

  func test_expansion_hostTooSmall() {
    // given: a sublayer that stays inside of its host's edges
    let hostLayer = CALayer()
    let sublayer = CALayer()
    hostLayer.addFullSizeSublayer(sublayer, expandedBy: -8)

    // then: it's empty while the host has no size
    expect(sublayer.frame) == .zero

    // when: the host is only wide enough
    hostLayer.bounds.size = CGSize(width: 100, height: 10)

    // then: it has the width, in the middle of the host
    expect(sublayer.frame) == CGRect(x: 8, y: 5, width: 84, height: 0)
  }

  func test_addFullSizeSublayerAt() throws {
    do {
      let layer = CALayer()
      let sublayer1 = CALayer()
      let sublayer2 = CALayer()
      layer.addFullSizeSublayer(sublayer1)
      layer.addFullSizeSublayer(sublayer2)

      expect(layer.sublayers) == [sublayer1, sublayer2]
    }

    do {
      let layer = CALayer()
      let sublayer1 = CALayer()
      let sublayer2 = CALayer()
      layer.addFullSizeSublayer(sublayer1, at: 0)
      layer.addFullSizeSublayer(sublayer2, at: 0)

      expect(layer.sublayers) == [sublayer2, sublayer1]
    }
  }

  func test_sublayerRemovedFromSuperlayer() {
    // given: a full size sublayer that is removed from its superlayer
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)
    sublayer.removeFromSuperlayer()

    // when: the layer resizes
    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 100)

    // then: the sublayer doesn't follow, and the layer isn't observed anymore
    expect(sublayer.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(layer.fullSizeLayerTracker) == nil
    expect(layer.test.boundsKVOObservation) == nil
  }

  func test_sublayerMoved_withAddSublayer() {
    // given: a full size sublayer that is moved to another layer
    let window = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.layer.addSublayer(layer)
    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)

    let anotherLayer = CALayer()
    window.layer.addSublayer(anotherLayer)
    anotherLayer.addSublayer(sublayer)
    sublayer.removeAllAnimations()
    let frame = CGRect(x: 1, y: 2, width: 3, height: 4)
    sublayer.disableActions(for: "position", "bounds") {
      sublayer.frame = frame
    }

    // when: the original layer resizes with an animation
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 300), timing: .linear(duration: 1))

    // then: the sublayer doesn't follow
    expect(sublayer.frame) == frame
    expect(sublayer.animationKeys()) == nil
    expect(layer.fullSizeLayerTracker) == nil
  }

  func test_sublayerMoved_withAddFullSizeSublayer() {
    // given: a full size sublayer that is moved to another layer in the middle of a resize
    let window = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.layer.addSublayer(layer)
    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 300), timing: .linear(duration: 1))

    let anotherLayer = CALayer()
    anotherLayer.frame = CGRect(x: 0, y: 0, width: 50, height: 60)
    window.layer.addSublayer(anotherLayer)
    anotherLayer.addFullSizeSublayer(sublayer)

    // then: it leaves the original layer's resize
    expect(sublayer.superlayer) === anotherLayer
    expect(sublayer.frame) == anotherLayer.bounds
    expect(sublayer.animationKeys()) == nil
    expect(layer.fullSizeLayerTracker) == nil

    // when: both layers resize
    layer.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
    anotherLayer.frame = CGRect(x: 0, y: 0, width: 70, height: 80)

    // then: it follows the other layer
    expect(sublayer.frame) == CGRect(x: 0, y: 0, width: 70, height: 80)
  }

  func test_sublayerRemoved_othersStay() {
    // given: a layer with two full size sublayers
    let layer = CALayer()
    let sublayer1 = CALayer()
    let sublayer2 = CALayer()
    layer.addFullSizeSublayer(sublayer1)
    layer.addFullSizeSublayer(sublayer2)

    // when: one is removed, and the layer resizes
    sublayer1.removeFromSuperlayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    // then: only the other one follows
    expect(sublayer1.frame) == .zero
    expect(sublayer2.frame) == layer.bounds
  }

  func test_sublayerRemoved_midResize() {
    // given: a full size sublayer in the middle of a resize
    let window = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.layer.addSublayer(layer)
    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)
    wait(timeout: 0.05)
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 300), timing: .linear(duration: 1))
    wait(timeout: 0.05)
    expect(sublayer.animationKeys()) == ["position", "bounds.size"]

    // when: it's removed
    sublayer.removeFromSuperlayer()
    wait(timeout: 0.05)

    // then: it's at its size without animations
    expect(sublayer.animationKeys()) == nil
    expect(sublayer.frame) == CGRect(x: 0, y: 0, width: 200, height: 300)
  }

  func test_nestedSublayers() {
    // given: a full size sublayer in a full size sublayer
    let window = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.layer.addSublayer(layer)
    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)
    let nestedSublayer = CALayer()
    sublayer.addFullSizeSublayer(nestedSublayer)

    // when: the layer's size animates twice
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 150, height: 200), timing: .easeInEaseOut(duration: 1.5))
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 300), timing: .easeInEaseOut(duration: 1.5))

    // then: both follow with the same animations
    for follower in [sublayer, nestedSublayer] {
      expect(follower.frame) == layer.bounds
      expect(follower.animationKeys()?.sorted()) == ["bounds.size", "bounds.size-1", "position", "position-1"]
      expect(follower.animation(forKey: "bounds.size-1")?.duration) == 1.5
    }
  }

  func test_setFullSizeMask() {
    // given: a layer with a full size mask
    let window = TestWindow()
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.layer.addSublayer(layer)
    let maskLayer = CALayer()
    layer.setFullSizeMask(maskLayer)
    expect(layer.mask) === maskLayer
    expect(maskLayer.frame) == layer.bounds

    // when: the layer's size animates
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 300), timing: .linear(duration: 1))

    // then: the mask follows
    expect(maskLayer.frame) == layer.bounds
    expect(maskLayer.animationKeys()) == ["position", "bounds.size"]
  }

  func test_setFullSizeMask_removed() {
    // given: a layer whose full size mask is removed
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    let maskLayer = CALayer()
    layer.setFullSizeMask(maskLayer)
    layer.mask = nil

    // when: the layer resizes
    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 100)

    // then: the mask doesn't follow, and the layer isn't observed anymore
    expect(maskLayer.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(layer.fullSizeLayerTracker) == nil
    expect(layer.test.boundsKVOObservation) == nil
  }

  func test_setFullSizeMask_replaced() {
    // given: a layer whose full size mask is replaced with another one
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    let maskLayer = CALayer()
    layer.setFullSizeMask(maskLayer)
    let anotherMaskLayer = CALayer()
    layer.setFullSizeMask(anotherMaskLayer)

    // when: the layer resizes
    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 100)

    // then: only the new mask follows
    expect(maskLayer.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(anotherMaskLayer.frame) == layer.bounds
  }

  func test_sublayerMoved_midResize_withAddSublayer() {
    // given: a full size sublayer in the middle of a resize
    let (window, layer, sublayer) = makeResizingLayer()
    expect(sublayer.animationKeys()) == ["position", "bounds.size"]

    // when: it's moved to another layer
    let anotherLayer = CALayer()
    window.layer.addSublayer(anotherLayer)
    anotherLayer.addSublayer(sublayer)

    // then: it leaves the resize right away
    expect(sublayer.animationKeys()) == nil
    expect(layer.fullSizeLayerTracker) == nil
  }

  func test_sublayerMoved_midResize_removedFirst() {
    // given: a full size sublayer in the middle of a resize
    let (window, layer, sublayer) = makeResizingLayer()

    // when: it's removed, and added to another layer in the same run loop turn
    let anotherLayer = CALayer()
    anotherLayer.frame = CGRect(x: 0, y: 0, width: 50, height: 60)
    window.layer.addSublayer(anotherLayer)
    sublayer.removeFromSuperlayer()
    anotherLayer.addFullSizeSublayer(sublayer)

    // then: it's at the other layer's size, without the resize
    expect(sublayer.frame) == anotherLayer.bounds
    expect(sublayer.animationKeys()) == nil
    expect(layer.fullSizeLayerTracker) == nil
  }

  func test_setFullSizeMask_replaced_midResize() {
    // given: a full size mask in the middle of a resize
    let (_, layer, _) = makeResizingLayer()
    let maskLayer = CALayer()
    layer.setFullSizeMask(maskLayer)
    expect(maskLayer.animationKeys()) == ["position", "bounds.size"]

    // when: it's replaced
    let anotherMaskLayer = CALayer()
    layer.setFullSizeMask(anotherMaskLayer)

    // then: only the new mask is in the resize
    expect(maskLayer.animationKeys()) == nil
    expect(anotherMaskLayer.animationKeys()) == ["position", "bounds.size"]
  }

  func test_nonAdditiveAnimation_beforeBoundsChange() throws {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)

    // non additive animation, animation added before the bounds change
    layer.add(
      {
        let animation = CABasicAnimation(keyPath: "bounds.size")
        animation.fromValue = CGSize(width: 100, height: 100)
        animation.toValue = CGSize(width: 200, height: 200)
        return animation
      }(),
      forKey: "bounds.size"
    )
    layer.bounds.size = CGSize(width: 200, height: 200)

    let waitExpectation = expectation(description: "wait")

    RunLoop.main.perform {
      let animationKeys = sublayer.animationKeys()
      expect(animationKeys) == ["position", "bounds.size"]
      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])
  }

  func test_boundsChange_nonAdditiveAnimation_afterBoundsChange() throws {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)

    // non additive animation, animation added after the bounds change
    layer.bounds.size = CGSize(width: 200, height: 200)
    layer.add(
      {
        let animation = CABasicAnimation(keyPath: "bounds.size")
        animation.fromValue = CGSize(width: 100, height: 100)
        animation.toValue = CGSize(width: 200, height: 200)
        return animation
      }(),
      forKey: "bounds.size"
    )

    let waitExpectation = expectation(description: "wait")

    RunLoop.main.perform {
      let animationKeys = sublayer.animationKeys()
      expect(animationKeys) == ["position", "bounds.size"]
      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])
  }

  func test_boundsChange_additiveAnimation() throws {
    let window = TestWindow()

    let layer = CALayer()
    window.layer.addSublayer(layer)
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)

    // additive animation, animation added before the bounds change
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 150, height: 200), timing: .spring())

    // additive animation, animation added before the bounds change
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 150, height: 200), timing: .spring())

    let waitExpectation = expectation(description: "wait")

    RunLoop.main.perform {
      let animationKeys = sublayer.animationKeys()
      expect(animationKeys) == ["position", "bounds.size", "position-1", "bounds.size-1"]
      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])
  }

  func test_boundsChange_implicitAnimation() throws {
    let window = TestWindow()

    let layer = CALayer()
    window.layer.addSublayer(layer)
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 300)

    expect(layer.animationKeys()) == ["bounds"]
    expect(sublayer.animationKeys()) == ["position", "bounds.size"]
  }

  func test_boundsChange_noImplicitAnimation() throws {
    let window = TestWindow()

    let layer = CALayer()
    window.layer.addSublayer(layer)
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    CATransaction.disableAnimations {
      layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 300)
    }

    expect(layer.animationKeys()) == nil
    expect(sublayer.animationKeys()) == nil

    let waitExpectation = expectation(description: "wait")

    RunLoop.main.perform {
      let animationKeys = sublayer.animationKeys()
      expect(animationKeys) == nil
      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])
  }

  // MARK: - Helpers

  /// Makes a layer with a full size sublayer, in the middle of a resize.
  private func makeResizingLayer() -> (window: TestWindow, layer: CALayer, sublayer: CALayer) {
    let window = TestWindow()
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared // like the layer of a view
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.layer.addSublayer(layer)
    let sublayer = CALayer()
    layer.addFullSizeSublayer(sublayer)
    wait(timeout: 0.05)
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 300), timing: .linear(duration: 1))
    wait(timeout: 0.05)
    return (window, layer, sublayer)
  }
}
