//
//  CALayer+BorderAnimationTests.swift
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

@_spi(Private) @testable import ChouTiUI

class CALayer_BorderAnimationTests: XCTestCase {

  private let solidBorder = Border(.red, 2)
  private let gradientBorder = Border(LinearGradientColor([.red, .blue]), 2)

  private let long: AnimationTiming = .linear(duration: 10)
  private let short: AnimationTiming = .linear(duration: 0.05)

  private var window: TestWindow!
  private var layer: CALayer!

  /// A layer whose native border does the same as the border of `layer`.
  private var nativeLayer: CALayer!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    layer = makeLayer()
    nativeLayer = makeLayer()
    CATransaction.flush()
  }

  override func tearDown() {
    window = nil
    layer = nil
    nativeLayer = nil

    super.tearDown()
  }

  // MARK: - Width and Color

  func test_solid_likeNativeBorder() throws {
    for edge in Edge.allCases {
      // given: a solid border, and a native one
      setUpLayer(edge)
      layer.border = solidBorder
      nativeLayer.borderWidth = 2
      nativeLayer.borderColor = Color.red.cgColor
      CATransaction.flush()

      // when: both animate, twice at the same time
      for border in [Border(.blue, 10), Border(.green, 4)] {
        layer.animateBorder(to: border, timing: long)
        animateNativeBorder(to: border, timing: long)
        expect(self.layer.border) == border
        CATransaction.flush()
        wait(timeout: 0.1)

        // then: they look the same
        try expectSameAsNativeBorder(edge)
      }

      // then: the border has no mask, and only a shape has a path
      let layers = allLayers(under: layer).filter { $0 !== layer.mask }
      expect(layers.count) == (edge == .corners ? 1 : 3)
      expect(layers.contains { $0 is CAShapeLayer }) == (edge == .shape)
      expect(layers.contains { ($0.animationKeys() ?? []).contains("sizedPath") }) == false
    }
  }

  func test_gradient() throws {
    for edge in Edge.allCases {
      // given: a solid border
      setUpLayer(edge)
      layer.border = solidBorder
      CATransaction.flush()

      // when: it animates to a gradient
      let border = Border(gradientBorder.color, 10)
      layer.animateBorder(to: border, timing: long)

      // then: the ring masks the gradient, which animates from the solid color
      let borderLayer = try unwrap(layer.borderLayer)
      let gradientLayer = try unwrap(borderLayer.sublayers?.first?.backgroundGradientLayer)
      let colors = try unwrap(gradientLayer.animation(forKey: "colors") as? CABasicAnimation)
      expect((colors.fromValue as? [CGColor])?.map { Color.from(cgColor: $0) }) == [.red, .red]
      expect(borderLayer.mask) != nil
      expect(self.layer.borderWidth) == 0

      // then: a layout pass doesn't end the animation
      borderLayer.setNeedsLayout()
      CATransaction.flush()
      expect(gradientLayer.animation(forKey: "colors")) != nil
      expect(borderLayer.isAnimating) == true

      // when: it animates back before that's over
      layer.animateBorder(to: solidBorder, timing: short)
      CATransaction.flush()

      // then: the gradient layer animates to the solid color
      expect(self.layer.borderLayer) === borderLayer
      expect(borderLayer.mask) != nil
      layer.border = nil
      expectNothing()
    }
  }

  func test_gradientToSolid_end() throws {
    for edge in Edge.allCases {
      // given: a gradient border
      setUpLayer(edge)
      layer.border = gradientBorder
      CATransaction.flush()

      // when: it animates to a solid color
      layer.animateBorder(to: Border(.blue, 4), timing: short)
      CATransaction.flush()
      expect(self.layer.borderLayer?.mask) != nil

      // then: in the end, it's drawn like a border that was set
      switch edge {
      case .corners:
        expect(self.layer.borderLayer).toEventually(beNil())
        expect(self.layer.borderWidth) == 4
        expect(self.layer.borderColor) == Color.blue.cgColor
        expect(self.layer.sublayers) == nil
      case .clippedCorners,
           .shape:
        expect(self.layer.borderLayer?.mask).toEventually(beNil())
        expect(self.layer.borderLayer?.sublayers?.count) == 1
      }
      expect(allLayers(under: self.layer).contains { $0.animationKeys() != nil }) == false
    }
  }

  func test_sameGradient_widthOnly() throws {
    // given: a gradient border
    layer.border = gradientBorder
    CATransaction.flush()

    // when: only its width animates
    layer.animateBorder(to: Border(gradientBorder.color, 10), timing: long)

    // then: the gradient has nothing to animate
    let borderLayer = try unwrap(layer.borderLayer)
    expect(borderLayer.isAnimating) == true
    expect(try unwrap(borderLayer.sublayers?.first?.backgroundGradientLayer).animationKeys()) == nil
  }

  func test_mismatchedGradients() {
    // given: a linear gradient border
    layer.border = gradientBorder
    CATransaction.flush()

    // when: it animates to a radial gradient
    var assertionCount = 0
    Assert.setTestAssertionFailureHandler { _, _, _, _, _ in assertionCount += 1 }
    let border = Border(RadialGradientColor(colors: [.red, .blue], centerPoint: .center, endPoint: .bottom), 10)
    layer.animateBorder(to: border, timing: long)
    Assert.resetTestAssertionFailureHandler()

    // then: only the width animates
    expect(assertionCount) == 1
    expect(self.layer.border) == border
    expect(self.layer.borderLayer?.isAnimating) == true
  }

  // MARK: - From and To

  func test_from() throws {
    // given: a border that is animating
    layer.border = solidBorder
    layer.animateBorder(to: Border(.green, 20), timing: long)
    CATransaction.flush()

    // when: it animates from another border
    layer.animateBorder(from: Border(.blue, 4), to: Border(.red, 10), timing: long)

    // then: only that animation runs
    let width = try unwrap(layer.animation(forKey: "borderWidth") as? CABasicAnimation)
    let color = try unwrap(layer.animation(forKey: "borderColor") as? CABasicAnimation)
    expect(width.fromValue as? CGFloat) == -6
    expect(Color.from(cgColor: color.fromValue as! CGColor)) == .blue // swiftlint:disable:this force_cast
    expect(self.layer.animationKeys()?.count) == 2
    expect(self.layer.border) == Border(.red, 10)
  }

  func test_fromNil_toNil() {
    for edge in Edge.allCases {
      for color in [solidBorder.color, gradientBorder.color] {
        // given: a layer without a border
        setUpLayer(edge)
        expectNothing()

        // when: a border animates in
        let border = Border(color, 4)
        layer.animateBorder(to: border, timing: short)
        CATransaction.flush()

        // then: the width grows, and the border stays
        expect(self.layer.border) == border
        expect(self.isAnimating).toEventually(beFalse())
        expect(self.layer.borderWidth > 0 || self.layer.borderLayer != nil) == true

        // when: it animates out
        layer.animateBorder(to: nil, timing: short)
        CATransaction.flush()

        // then: the border is gone right away, and its drawing once the width is zero
        expect(self.layer.border) == nil
        expect(self.isAnimating) == true
        expect(self.isAnimating).toEventually(beFalse())
        expectNothing()
      }
    }
  }

  func test_fromNil_color() throws {
    // when: a border animates in
    layer.animateBorder(to: Border(.blue, 4), timing: long)

    // then: it has its color from the start
    let color = try unwrap(layer.animation(forKey: "borderColor") as? CABasicAnimation)
    expect(Color.from(cgColor: color.fromValue as! CGColor)) == .blue // swiftlint:disable:this force_cast
  }

  func test_nilToNil() {
    // when: no border animates to no border
    layer.animateBorder(to: nil, timing: long)

    // then: nothing happens
    expect(self.layer.border) == nil
    expect(self.layer.borderWidth) == 0
    expect(self.layer.borderLayer) == nil
    expect(self.layer.animationKeys()) == nil
  }

  func test_toNil_thenBorder() {
    for edge in Edge.allCases {
      // given: a border that animates out
      setUpLayer(edge)
      layer.border = solidBorder
      CATransaction.flush()
      layer.animateBorder(to: nil, timing: short)
      CATransaction.flush()

      // when: another border is set before that's over
      layer.border = Border(.blue, 4)
      wait(timeout: 0.15)

      // then: it stays
      expect(self.layer.border) == Border(.blue, 4)
      expect(self.layer.borderWidth > 0 || self.layer.borderLayer != nil) == true
      expect(self.isAnimating) == false
    }
  }

  // MARK: - Interruptions

  func test_set_endsAnimation() {
    for edge in Edge.allCases {
      for border in [solidBorder, gradientBorder] {
        // given: a border that is animating
        setUpLayer(edge)
        layer.border = border
        CATransaction.flush()
        layer.animateBorder(to: Border(gradientBorder.color, 10), timing: long)
        CATransaction.flush()

        // when: the border it's on its way to is set
        layer.border = Border(gradientBorder.color, 10)

        // then: the animation goes on
        expect(self.isAnimating) == true

        // when: another border is set
        layer.border = Border(.blue, 4)
        layer.borderLayer?.layoutIfNeeded()

        // then: nothing is animating
        expect(allLayers(under: self.layer).contains { $0.animationKeys() != nil }) == false
        expect(self.layer.borderLayer == nil) == (edge == .corners)
      }
    }
  }

  func test_solidToSolidToGradient_colorOnScreen() throws {
    // given: a native border in the middle of a color animation
    layer.border = solidBorder
    CATransaction.flush()
    layer.animateBorder(to: Border(.blue, 10), timing: long)
    CATransaction.flush()
    wait(timeout: 0.1)
    let color = try Color.from(cgColor: unwrap(layer.presentation()?.borderColor))

    // when: it animates to a gradient
    layer.animateBorder(to: gradientBorder, timing: long)

    // then: the gradient starts with the color on screen, and the width goes on
    let borderLayer = try unwrap(layer.borderLayer)
    let gradientLayer = try unwrap(borderLayer.sublayers?.first?.backgroundGradientLayer)
    let colors = try unwrap((gradientLayer.animation(forKey: "colors") as? CABasicAnimation)?.fromValue as? [CGColor])
    let fromColor = try unwrap(colors.first)
    expect(fromColor.components ?? []).to(beApproximatelyEqual(to: color.cgColor.components ?? [], within: 0.02))
    expect(fromColor) != Color.red.cgColor
    expect(borderLayer.mask?.animationKeys()?.filter { $0.hasPrefix("borderWidth") }.count) == 2
    expect(self.layer.animationKeys()) == nil
  }

  func test_edgeChangesWithNewAnimation_colorOnScreen() throws {
    // given: a border in the middle of a color animation
    layer.border = solidBorder
    wait(timeout: 0.01) // an animation begins at the time of the run loop turn
    layer.animateBorder(to: Border(.blue, 2), timing: .linear(duration: 2))
    CATransaction.flush()
    wait(timeout: 0.5)
    let color = try unwrap(BorderRing(nativeBorderOf: layer).animatingColor)
    expect(color.cgColor.components ?? []).to(beApproximatelyEqual(to: layer.presentation()?.borderColor?.components ?? [], within: 0.05))

    // when: the layer gets a shape, and the border animates to another color at the same time
    layer.shape = Rectangle(cornerRadius: 12)
    layer.animateBorder(to: Border(.green, 2), timing: .linear(duration: 1))

    // then: the color goes on from the one on screen
    let ringLayer = try unwrap(layer.borderLayer?.sublayers?.first)
    let animation = try unwrap(ringLayer.animation(forKey: "strokeColor") as? CABasicAnimation)
    let fromColor = animation.fromValue as! CGColor // swiftlint:disable:this force_cast
    expect(fromColor.components ?? []).to(beApproximatelyEqual(to: color.cgColor.components ?? [], within: 0.05))
  }

  func test_noDuration() throws {
    for edge in Edge.allCases {
      for border in [solidBorder, gradientBorder] {
        // given: a border that is animating
        setUpLayer(edge)
        layer.border = solidBorder
        CATransaction.flush()
        layer.animateBorder(to: Border(border.color, 10), timing: long)
        CATransaction.flush()

        // when: it changes without a duration
        layer.animateBorder(to: Border(.blue, 4), timing: .linear(duration: 0))
        layer.borderLayer?.layoutIfNeeded()

        // then: the change is there right away
        expect(self.layer.border) == Border(.blue, 4)
        expect(allLayers(under: self.layer).contains { $0.animationKeys() != nil }) == false
        nativeLayer.borderWidth = 4
        nativeLayer.borderColor = Color.blue.cgColor
        CATransaction.flush()
        try expectSameAsNativeBorder(edge)

        // when: it's removed without a duration, while it's animating
        layer.animateBorder(to: border, timing: long)
        layer.animateBorder(to: nil, timing: .linear(duration: 0))

        // then: so is that
        expectNothing()
        expect(self.layer.animationKeys()) == nil
      }
    }
  }

  func test_noDuration_delayed() {
    // given: a border
    layer.border = solidBorder
    CATransaction.flush()

    // when: it changes without a duration after a delay
    layer.animateBorder(to: nil, timing: .linear(duration: 0, delay: 10))
    CATransaction.flush()

    // then: it stays until then
    expect(self.layer.presentation()?.borderWidth) == 2
    expect(self.isAnimating) == true
  }

  func test_noDuration_delayed_ends() {
    for edge in Edge.allCases {
      for border in [solidBorder, gradientBorder] {
        // given: a border
        setUpLayer(edge)
        layer.border = border
        CATransaction.flush()

        // when: it's removed without a duration after a short delay
        layer.animateBorder(to: nil, timing: .linear(duration: 0, delay: 0.1))
        CATransaction.flush()

        // then: nothing is left after the delay
        expect(self.layer.shownBorder).toEventually(beNil())
        expectNothing()
        expect(self.layer.animationKeys()) == nil
      }
    }
  }

  // MARK: - Together With Other Changes

  func test_edgeChanges_likeNativeBorder() throws {
    for edge in Edge.allCases {
      for newEdge in Edge.allCases where newEdge != edge {
        // given: a border that is animating
        setUpLayer(edge)
        layer.border = solidBorder
        nativeLayer.borderWidth = 2
        nativeLayer.borderColor = Color.red.cgColor
        CATransaction.flush()
        layer.animateBorder(to: Border(.blue, 10), timing: long)
        animateNativeBorder(to: Border(.blue, 10), timing: long)
        CATransaction.flush()

        // when: the layer's edge changes, so that the border is drawn in another way
        setEdge(newEdge)
        layer.borderLayer?.layoutIfNeeded()
        CATransaction.flush()
        wait(timeout: 0.1)

        // then: the animation goes on
        let drawnEdge = edge != .corners && newEdge == .corners ? Edge.corners : newEdge
        try expectSameAsNativeBorder(drawnEdge)
      }
    }
  }

  func test_toNil_shapeChanges() throws {
    for (shape, newShape) in [(nil, Ellipse()), (Ellipse(), nil)] as [(Ellipse?, Ellipse?)] {
      // given: a border that animates out
      layer.shape = shape
      layer.border = solidBorder
      CATransaction.flush()
      layer.animateBorder(to: nil, timing: long)
      CATransaction.flush()

      // when: the layer gets a shape, or loses it
      layer.shape = newShape
      layer.borderLayer?.layoutIfNeeded()

      // then: the border follows the new edge, and still animates out
      expect(self.isAnimating) == true
      let ringLayer = try unwrap(layer.borderLayer?.sublayers?.first)
      expect(ringLayer is CAShapeLayer) == (newShape != nil)
    }
  }

  func test_resize() throws {
    for edge in Edge.allCases {
      // given: a border
      setUpLayer(edge)
      layer.border = solidBorder
      nativeLayer.borderWidth = 2
      nativeLayer.borderColor = Color.red.cgColor
      CATransaction.flush()

      // when: the border and the size animate, and turn back
      for (border, size) in [(Border(.blue, 10), CGSize(width: 200, height: 160)), (solidBorder, CGSize(width: 100, height: 60))] {
        layer.animateBorder(to: border, timing: long)
        animateNativeBorder(to: border, timing: long)
        layer.animateFrame(to: CGRect(origin: .zero, size: size), timing: long)
        CATransaction.flush()
        wait(timeout: 0.1)

        // then: the width and the color are the ones of a native border, and the ring has the size on screen
        try expectSameAsNativeBorder(edge)
        if edge != .corners {
          let ringSize = try unwrap(layer.borderLayer?.sublayers?.first?.presentation()?.bounds.width)
          let expansion: CGFloat = edge == .clippedCorners ? 2 : 0
          expect(ringSize).to(try beApproximatelyEqual(to: unwrap(layer.presentation()?.bounds.width) + expansion, within: 0.5))
        }
      }
      layer.removeAllAnimations()
    }
  }

  func test_animateShape() throws {
    // given: a border on a shape
    setUpLayer(.shape)
    layer.border = solidBorder
    nativeLayer.borderWidth = 2
    nativeLayer.borderColor = Color.red.cgColor
    CATransaction.flush()

    // when: the shape and the border animate
    layer.animateShape(to: Rectangle(cornerRadius: 24), timing: long)
    layer.animateBorder(to: Border(.blue, 10), timing: long)
    animateNativeBorder(to: Border(.blue, 10), timing: long)
    CATransaction.flush()
    wait(timeout: 0.1)

    // then: the border has the same path animation as the mask, and its own width
    try expectSameAsNativeBorder(.shape)
    let ringPath = (layer.borderLayer?.sublayers?.first?.animation(forKey: "sizedPath") as? CAPropertyAnimation)?.beginTime
    expect(ringPath) != nil
    expect(ringPath) == layer.mask?.animation(forKey: "sizedPath")?.beginTime
  }

  // MARK: - Lifetime

  func test_released() {
    for (isClipped, border) in [(false, Border(.blue, 10)), (true, Border(.blue, 10)), (true, gradientBorder)] {
      // given: a layer whose border is animating
      weak var weakLayer: CALayer?
      autoreleasepool {
        let layer = makeLayer()
        weakLayer = layer
        layer.masksToBounds = isClipped
        layer.cornerRadius = 12
        layer.border = solidBorder
        CATransaction.flush()
        layer.animateBorder(to: border, timing: long)

        // when: it's removed
        layer.removeFromSuperlayer()
      }

      // then: the animation doesn't keep it
      expect(weakLayer).toEventually(beNil())
    }
  }

  // MARK: - Helpers

  /// The edge of the layer, each has a different way to draw the border.
  private enum Edge: CaseIterable {

    case corners
    case clippedCorners
    case shape
  }

  /// Removes the border, and sets the edge of the layer.
  private func setUpLayer(_ edge: Edge) {
    layer.border = nil
    BorderRing(nativeBorderOf: nativeLayer).removeAnimations()
    setEdge(edge)
    CATransaction.flush()
  }

  private func setEdge(_ edge: Edge) {
    layer.shape = edge == .shape ? Rectangle(cornerRadius: 12) : nil
    layer.masksToBounds = edge == .clippedCorners
    layer.cornerRadius = edge == .shape ? 0 : 12
  }

  private func makeLayer() -> CALayer {
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    window.layer.addSublayer(layer)
    return layer
  }

  private func animateNativeBorder(to border: Border, timing: AnimationTiming) {
    let color = nativeLayer.animation(forKey: "borderColor") == nil ? nativeLayer.borderColor : nativeLayer.presentation()?.borderColor
    nativeLayer.animate(keyPath: "borderColor", timing: timing, from: { _ in color }, to: { _ in border.color.solidColor?.cgColor })
    nativeLayer.animate(keyPath: "borderWidth", to: border.width, timing: timing)
  }

  private var isAnimating: Bool {
    layer.borderLayer?.isAnimating ?? BorderRing(nativeBorderOf: layer).isAnimating
  }

  /// Expects the width and the color on screen to be the ones of the native border.
  private func expectSameAsNativeBorder(_ edge: Edge, file: StaticString = #filePath, line: UInt = #line) throws {
    let width: CGFloat
    let color: CGColor?
    let ringLayer = try unwrap((layer.borderLayer?.sublayers?.first ?? layer).presentation())
    if let ringLayer = ringLayer as? CAShapeLayer {
      expect(edge, "edge", file: file, line: line) == .shape
      width = ringLayer.lineWidth / 2
      color = ringLayer.strokeColor
    } else {
      // the ring runs 1 point past the edge when the layer clips
      width = ringLayer.borderWidth - (edge == .clippedCorners ? 1 : 0)
      color = ringLayer.borderColor
    }
    let nativeBorder = try unwrap(nativeLayer.presentation())
    expect(width, "width", file: file, line: line).to(beApproximatelyEqual(to: nativeBorder.borderWidth, within: 0.05))
    expect(color?.components ?? [], "color", file: file, line: line).to(beApproximatelyEqual(to: nativeBorder.borderColor?.components ?? [], within: 0.02))
  }

  private func expectNothing(file: StaticString = #filePath, line: UInt = #line) {
    expect(self.layer.border, "border", file: file, line: line) == nil
    expect(self.layer.borderWidth, "border width", file: file, line: line) == 0
    expect(self.layer.borderColor, "border color", file: file, line: line) == nil
    expect(self.layer.borderLayer, "border layer", file: file, line: line) == nil
    expect(self.layer.sublayers, "sublayers", file: file, line: line) == nil
  }

  /// Returns a layer and the layers under it, masks included.
  private func allLayers(under layer: CALayer) -> [CALayer] {
    [layer] + ((layer.sublayers ?? []) + [layer.mask].compactMap { $0 }).flatMap(allLayers(under:))
  }
}
