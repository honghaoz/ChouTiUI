//
//  BorderRingTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/31/26.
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

class BorderRingTests: XCTestCase {

  private var window: TestWindow!

  override func setUp() {
    super.setUp()

    window = TestWindow()
  }

  override func tearDown() {
    window = nil

    super.tearDown()
  }

  func test_set() {
    // given: a ring of each style
    let borderLayer = makeLayer(CALayer())
    let strokeLayer = makeLayer(CAShapeLayer())

    // when: their width and color are set
    BorderRing(nativeBorderOf: borderLayer).set(width: 3, color: Color.red.cgColor)
    BorderRing(strokeOf: strokeLayer).set(width: 3, color: Color.red.cgColor)

    // then: the layers have them, without implicit animations. half of a stroke is cut off
    expect(borderLayer.borderWidth) == 3
    expect(borderLayer.borderColor) == Color.red.cgColor
    expect(strokeLayer.lineWidth) == 6
    expect(strokeLayer.strokeColor) == Color.red.cgColor
    expect(borderLayer.animationKeys()) == nil
    expect(strokeLayer.animationKeys()) == nil
  }

  func test_animateWidth_addsUp() throws {
    for (ring, keyPath, scale) in makeRings() {
      // when: two width animations overlap
      ring.animateWidth(to: 10, timing: .linear(duration: 10), completion: {})
      expect(ring.isAnimating) == true
      ring.animateWidth(to: 4, timing: .linear(duration: 10), completion: {})

      // then: both run, and add up to the width before them
      let animations = try [keyPath, "\(keyPath)-1"].map { try unwrap(ring.layer.animation(forKey: $0) as? CABasicAnimation) }
      expect(animations.map(\.isAdditive)) == [true, true]
      expect(animations.map { $0.fromValue as? CGFloat }) == [-8 * scale, 6 * scale]
      expect(ring.layer.value(forKeyPath: keyPath) as? CGFloat) == 4 * scale
    }
  }

  func test_animateWidth_completion() {
    for (ring, _, _) in makeRings() {
      // when: the width animates
      var completionCount = 0
      ring.animateWidth(to: 10, timing: .linear(duration: 0.05), completion: { completionCount += 1 })
      CATransaction.flush()

      // then: the completion is called once the animation is over
      expect(completionCount).toEventually(beEqual(to: 1))
      expect(ring.isAnimating) == false

      // when: another animation is removed
      ring.animateWidth(to: 2, timing: .linear(duration: 10), completion: { completionCount += 1 })
      CATransaction.flush()
      ring.removeAnimations()

      // then: the completion is called too
      expect(completionCount).toEventually(beEqual(to: 2))
    }
  }

  func test_animateColor() {
    for (ring, _, _) in makeRings() {
      // given: a ring whose color doesn't animate
      expect(ring.animatingColor) == nil

      // when: the color animates
      ring.animateColor(from: .red, to: .blue, timing: .linear(duration: 10))

      // then: it starts at the first color, also before the layer is on screen
      expect(ring.animatingColor?.cgColor.components ?? []).to(beApproximatelyEqual(to: [1, 0, 0, 1], within: 0.05))

      // when: the animation runs
      CATransaction.flush()
      wait(timeout: 0.05)

      // then: the color is on its way
      expect(ring.animatingColor) != nil
      expect(ring.animatingColor) != .red
      expect(ring.animatingColor) != .blue

      // when: another change has no duration
      ring.animateColor(from: .blue, to: .green, timing: .linear(duration: 0))

      // then: nothing is animating
      expect(ring.animatingColor) == nil
    }
  }

  func test_takeOverAnimations() throws {
    for includesColor in [true, false] {
      // given: a native border that animates its width and its color, on a layer that moves
      let oldRing = BorderRing(nativeBorderOf: makeLayer(CALayer()))
      oldRing.set(width: 2, color: Color.red.cgColor)
      oldRing.animateWidth(to: 10, timing: .linear(duration: 10), completion: {})
      oldRing.animateWidth(to: 4, timing: .linear(duration: 10), completion: {})
      oldRing.animateColor(from: .red, to: .blue, timing: .linear(duration: 10))
      oldRing.layer.animate(keyPath: "position", to: CGPoint(x: 50, y: 50), timing: .linear(duration: 10))
      let beginTime = try unwrap(oldRing.layer.animation(forKey: "borderWidth")).beginTime

      // when: a stroke takes over
      var completionCount = 0
      let ring = BorderRing(strokeOf: makeLayer(CAShapeLayer()))
      ring.set(width: 4, color: Color.blue.cgColor)
      ring.takeOverAnimations(from: oldRing, includesColor: includesColor, completion: { completionCount += 1 })

      // then: the stroke goes on with the same animations, at twice the width
      let animations = try ["lineWidth", "lineWidth-1"].map { try unwrap(ring.layer.animation(forKey: $0) as? CABasicAnimation) }
      expect(Set(animations.map { $0.fromValue as? CGFloat })) == [-16, 12]
      expect(animations.map(\.isAdditive)) == [true, true]
      expect(animations.map { $0.beginTime.isApproximatelyEqual(to: beginTime, absoluteTolerance: 0.1) }) == [true, true]
      expect(ring.animatingColor?.cgColor.components ?? []).to(beApproximatelyEqual(to: includesColor ? [1, 0, 0, 1] : [], within: 0.05))

      // then: the old ring only keeps what isn't the border's
      expect(oldRing.layer.animationKeys()) == ["position"]

      // when: the animations run and are removed
      CATransaction.flush()
      wait(timeout: 0.05)
      ring.removeAnimations()

      // then: the completion is called for each width animation
      expect(completionCount).toEventually(beEqual(to: 2))
    }
  }

  func test_removeAnimations() {
    for (ring, _, _) in makeRings() {
      // given: a ring that animates, on a layer that moves
      ring.animateWidth(to: 10, timing: .linear(duration: 10), completion: {})
      ring.animateColor(from: .red, to: .blue, timing: .linear(duration: 10))
      ring.layer.animate(keyPath: "position", to: CGPoint(x: 50, y: 50), timing: .linear(duration: 10))

      // when: its animations are removed
      ring.removeAnimations()

      // then: the layer still moves
      expect(ring.layer.animationKeys()) == ["position"]
      expect(ring.isAnimating) == false
    }
  }

  // MARK: - Helpers

  /// Makes a ring of each style with a width of 2, the key path of the width, and how much of the layer's width the ring is.
  private func makeRings() -> [(ring: BorderRing, widthKeyPath: String, scale: CGFloat)] {
    let rings = [
      (BorderRing(nativeBorderOf: makeLayer(CALayer())), "borderWidth", CGFloat(1)),
      (BorderRing(strokeOf: makeLayer(CAShapeLayer())), "lineWidth", CGFloat(2)),
    ]
    rings.forEach { $0.0.set(width: 2, color: Color.red.cgColor) }
    CATransaction.flush()
    return rings
  }

  private func makeLayer<T: CALayer>(_ layer: T) -> T {
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    window.layer.addSublayer(layer)
    CATransaction.flush()
    return layer
  }
}
