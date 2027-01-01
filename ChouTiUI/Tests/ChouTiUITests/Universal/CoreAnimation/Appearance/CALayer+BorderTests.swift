//
//  CALayer+BorderTests.swift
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

class CALayer_BorderTests: XCTestCase {

  private let solidBorder = Border(.red, 2)
  private let gradientBorder = Border(LinearGradientColor(colors: [.red, .blue], startPoint: .left, endPoint: .right), 2)

  private var window: TestWindow!
  private var layer: CALayer!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.contentsScale = 2
    window.layer.addSublayer(layer)
    CATransaction.flush()
  }

  override func tearDown() {
    window = nil
    layer = nil

    super.tearDown()
  }

  // MARK: - Solid Color

  func test_solid_squareCorners() {
    for masksToBounds in [false, true] {
      // given: a layer with square corners
      layer.masksToBounds = masksToBounds

      // when: it gets a solid border
      layer.border = solidBorder

      // then: it's the native border
      expect(layer.border) == solidBorder
      expectNativeBorder()
    }
  }

  func test_solid_roundCorners_notClipped() {
    // given: a layer with round corners that doesn't clip
    layer.cornerRadius = 12

    // when: it gets a solid border
    layer.border = solidBorder

    // then: it's the native border, and the layer still doesn't clip
    expectNativeBorder()
    expect(layer.masksToBounds) == false
  }

  func test_solid_roundCorners_clipped() throws {
    // given: a layer with some round corners that clips
    layer.cornerRadius = 12
    layer.cornerCurve = .continuous
    layer.maskedCorners = [.layerMinXMinYCorner]
    layer.masksToBounds = true

    // when: it gets a solid border
    layer.border = solidBorder

    // then: the border runs 1 point past the edge, without a mask
    let borderLayer = try unwrapBorderLayer()
    expect(borderLayer.mask) == nil
    let ringLayer = try unwrap(borderLayer.sublayers?.first)
    expect(borderLayer.sublayers?.count) == 1
    expect(ringLayer.frame) == CGRect(x: -1, y: -1, width: 102, height: 62)
    expect(ringLayer.borderWidth) == 3
    expect(ringLayer.borderColor) == Color.red.cgColor
    expect(ringLayer.cornerRadius) == 13
    expect(ringLayer.cornerCurve) == .continuous
    expect(ringLayer.maskedCorners) == [.layerMinXMinYCorner]
  }

  // MARK: - Gradient

  func test_gradient_notClipped() throws {
    for cornerRadius in [CGFloat(0), 12] {
      // given: a layer that doesn't clip
      layer.cornerRadius = cornerRadius

      // when: it gets a gradient border
      layer.border = gradientBorder

      // then: the border's mask ends at the edge and has the layer's corners. the gradient runs 1 point past it
      let borderLayer = try unwrapBorderLayer()
      expect(borderLayer.sublayers?.count) == 1
      expect(borderLayer.sublayers?.first?.background) == gradientBorder.color
      expect(borderLayer.sublayers?.first?.frame) == CGRect(x: -1, y: -1, width: 102, height: 62)
      let ringLayer = try unwrap(borderLayer.mask)
      expect(ringLayer.frame) == layer.bounds
      expect(ringLayer.borderWidth) == 2
      expect(ringLayer.cornerRadius) == cornerRadius
      expect(layer.masksToBounds) == false
    }
  }

  func test_gradient_clipped() throws {
    // given: a layer with round corners that clips
    layer.cornerRadius = 12
    layer.masksToBounds = true

    // when: it gets a gradient border
    layer.border = gradientBorder

    // then: the border's mask and the gradient run 1 point past the edge
    let borderLayer = try unwrapBorderLayer()
    expect(borderLayer.sublayers?.first?.frame) == CGRect(x: -1, y: -1, width: 102, height: 62)
    let ringLayer = try unwrap(borderLayer.mask)
    expect(ringLayer.frame) == CGRect(x: -1, y: -1, width: 102, height: 62)
    expect(ringLayer.borderWidth) == 3
    expect(ringLayer.cornerRadius) == 13
  }

  // MARK: - Shape

  func test_shape_eitherOrder() throws {
    for border in [solidBorder, gradientBorder] {
      for isShapeFirst in [true, false] {
        // given: a layer without a border and a shape
        layer.border = nil
        layer.shape = nil

        // when: it gets both
        if isShapeFirst {
          layer.shape = Capsule()
          layer.border = border
        } else {
          layer.border = border
          layer.shape = Capsule()
        }

        // then: the border is a line on the shape's edge, and only the layer's mask cuts its outer half
        let ringLayer = try unwrapShapeRingLayer()
        expect(ringLayer.path) == Capsule().path(in: layer.bounds)
        expect(ringLayer.lineWidth) == 4
        expect(ringLayer.mask) == nil
        expect(layer.masksToBounds) == false
      }
    }
  }

  func test_shape_changes() throws {
    // given: a border on a shape
    layer.cornerRadius = 12
    layer.shape = Capsule()
    layer.border = solidBorder
    expect(try self.unwrapShapeRingLayer().path) == Capsule().path(in: layer.bounds)

    // when: the shape changes
    layer.shape = Ellipse()

    // then: the border follows
    expect(try self.unwrapShapeRingLayer().path) == Ellipse().path(in: layer.bounds)

    // when: the shape is removed
    layer.shape = nil

    // then: the border follows the corners
    expectNativeBorder()
  }

  func test_shape_withoutBorder() {
    // given: a layer with its own native border
    layer.borderWidth = 3

    // when: it gets a shape
    layer.shape = Capsule()

    // then: the native border stays
    expect(layer.borderWidth) == 3
    expect(layer.borderLayer) == nil
  }

  func test_animateShape() throws {
    for border in [solidBorder, gradientBorder] {
      // given: a border on a shape
      layer.shape = Rectangle(cornerRadius: 4)
      layer.border = border
      CATransaction.flush()

      // when: the shape animates
      layer.animateShape(to: Rectangle(cornerRadius: 24), timing: .linear(duration: Constants.animationDuration))
      CATransaction.flush()

      // then: the border has the shape on screen
      for _ in 0 ..< 5 {
        wait(timeout: 0.05)
        try expectSameShapeOnScreen()
      }
      expect(try self.unwrapShapeRingLayer().presentation()?.path) != Rectangle(cornerRadius: 24).path(in: layer.bounds)
      layer.shape = nil
    }
  }

  func test_animateShape_fromShape_withoutShape() throws {
    // given: a border on a layer without a shape
    layer.border = solidBorder
    CATransaction.flush()

    // when: the layer animates from one shape to another
    layer.animateShape(from: Rectangle(cornerRadius: 4), to: Rectangle(cornerRadius: 24), timing: .linear(duration: Constants.animationDuration))
    CATransaction.flush()

    // then: the border has the shape on screen
    wait(timeout: 0.05)
    try expectSameShapeOnScreen()
    expect(try self.unwrapShapeRingLayer().animationKeys()?.isEmpty) == false
  }

  // MARK: - Switches

  /// Every way to draw a border leaves nothing behind when another one takes over.
  func test_switches() throws {
    struct State {
      let name: String
      let isNative: Bool
      let setUp: (CALayer) -> Void
    }
    func state(_ name: String, _ border: Border, radius: CGFloat, clips: Bool, shape: (any Shape)? = nil, isNative: Bool = false) -> State {
      State(name: name, isNative: isNative) {
        $0.masksToBounds = clips
        $0.cornerRadius = radius
        $0.shape = shape
        $0.border = border
      }
    }
    let states = [
      state("native", solidBorder, radius: 12, clips: false, isNative: true),
      state("solid, clipped", solidBorder, radius: 12, clips: true),
      state("gradient", gradientBorder, radius: 12, clips: false),
      state("gradient, clipped", gradientBorder, radius: 12, clips: true),
      state("solid, shape", solidBorder, radius: 0, clips: false, shape: Capsule()),
      state("gradient, shape", gradientBorder, radius: 0, clips: false, shape: Capsule()),
    ]

    for from in states {
      for to in states {
        // given: a border that is drawn in one way
        from.setUp(layer)
        layer.borderLayer?.layoutIfNeeded()

        // when: another way applies
        to.setUp(layer)
        layer.borderLayer?.layoutIfNeeded()

        // then: the layers are the same as without the first way
        let newLayer = CALayer()
        newLayer.frame = layer.frame
        newLayer.contentsScale = 2
        to.setUp(newLayer)
        newLayer.borderLayer?.layoutIfNeeded()
        expect(self.describe(layer), "\(from.name) -> \(to.name)") == describe(newLayer)
        expect(layer.borderLayer == nil, "\(from.name) -> \(to.name), is native") == to.isNative
      }
    }
  }

  func test_masksToBoundsAndCornerRadius_change() throws {
    // given: a native border
    layer.border = solidBorder
    layer.cornerRadius = 12
    expectNativeBorder()

    // when: the layer clips
    layer.masksToBounds = true

    // then: the border runs past the edge
    expect(try self.unwrapBorderLayer().sublayers?.first?.cornerRadius) == 13

    // when: the corner radius changes
    layer.cornerRadius = 20

    // then: the border follows
    expect(try self.unwrapBorderLayer().sublayers?.first?.cornerRadius) == 21

    // when: the corners are square
    layer.cornerRadius = 0

    // then: it's the native border
    expectNativeBorder()

    // when: the corners are round again, and the layer doesn't clip anymore
    layer.cornerRadius = 12
    layer.masksToBounds = false

    // then
    expectNativeBorder()
  }

  func test_gradient_masksToBounds_changes() throws {
    // given: a gradient border on a layer that doesn't clip
    layer.cornerRadius = 12
    layer.border = gradientBorder
    let ringLayer = try unwrap(unwrapBorderLayer().mask)

    // when: the layer clips
    layer.masksToBounds = true
    layer.borderLayer?.layoutIfNeeded()

    // then: the same mask runs past the edge
    expect(self.layer.borderLayer?.mask) === ringLayer
    expect(ringLayer.frame) == CGRect(x: -1, y: -1, width: 102, height: 62)
    expect(ringLayer.cornerRadius) == 13

    // when: the layer doesn't clip anymore
    layer.masksToBounds = false
    layer.borderLayer?.layoutIfNeeded()

    // then
    expect(ringLayer.frame) == layer.bounds
    expect(ringLayer.cornerRadius) == 12
  }

  // MARK: - Removal

  func test_nil() {
    for border in [solidBorder, gradientBorder] {
      for shape in [nil, Capsule()] as [(any Shape)?] {
        for masksToBounds in [false, true] {
          // given: a layer with a border
          layer.cornerRadius = 12
          layer.masksToBounds = masksToBounds
          layer.shape = shape
          layer.border = border

          // when: the border is removed
          layer.border = nil

          // then: nothing is left
          expect(layer.border) == nil
          expectNothing()
          expect(self.layer.fullSizeLayerTracker == nil) == (shape == nil)

          // when: the corners change
          layer.cornerRadius = 20
          layer.masksToBounds.toggle()

          // then: there is still no border
          expectNothing()
        }
      }
    }
  }

  func test_zeroWidth() {
    for border in [Border(.red, 0), Border(LinearGradientColor(colors: [.red, .blue], startPoint: .left, endPoint: .right), 0)] {
      // given: a layer with a border
      layer.cornerRadius = 12
      layer.masksToBounds = true
      layer.border = gradientBorder

      // when: the border has no width
      layer.border = border

      // then: nothing shows
      expect(layer.border) == border
      expectNothing()
    }
  }

  // MARK: - Border Layer

  func test_aboveSublayers() throws {
    // given: a border layer
    layer.border = gradientBorder

    // when: a sublayer is added later
    let sublayer = CALayer()
    layer.addSublayer(sublayer)

    // then: the border is above it
    expect(try self.unwrapBorderLayer().zPosition) > sublayer.zPosition
    expect(try self.unwrapBorderLayer().zPosition) > 1000 // the one of `TopHighlightLayer`
  }

  func test_hitTest() throws {
    // given: a sublayer that covers a part of a layer with round corners
    let sublayer = CALayer()
    sublayer.frame = CGRect(x: 0, y: 0, width: 50, height: 60)
    layer.addSublayer(sublayer)
    layer.cornerRadius = 12

    for (border, masksToBounds) in [(solidBorder, false), (solidBorder, true), (gradientBorder, false), (gradientBorder, true)] {
      // when: the layer gets a native border or a border layer
      layer.masksToBounds = masksToBounds
      layer.border = border
      layer.borderLayer?.layoutIfNeeded()
      CATransaction.flush()

      // then: a point hits the same layer with any border, also in the layers on screen
      expect(layer.hitTest(CGPoint(x: 25, y: 30))) === sublayer
      expect(layer.hitTest(CGPoint(x: 75, y: 30))) === layer
      expect(try unwrap(layer.presentation()).hitTest(CGPoint(x: 25, y: 30))?.model()) === sublayer
    }
  }

  func test_sameBorderLayer() throws {
    // given: a border layer
    layer.shape = Capsule()
    layer.border = gradientBorder
    let borderLayer = try unwrapBorderLayer()

    // when: the border changes
    layer.border = Border(gradientBorder.color, 5)

    // then: the same layer shows it
    expect(try self.unwrapBorderLayer()) === borderLayer
    expect(try self.unwrapShapeRingLayer().lineWidth) == 10
    expect(layer.sublayers?.count) == 1
  }

  func test_contentsScale() throws {
    for shape in [nil, Capsule()] as [(any Shape)?] {
      // given: a border layer
      layer.contentsScale = 2
      layer.shape = shape
      layer.border = gradientBorder
      expect(try self.unwrapBorderLayer().contentsScale) == 2

      // when: the layer's scale changes
      layer.contentsScale = 3

      // then: the border's layers have it
      let borderLayer = try unwrapBorderLayer()
      expect(borderLayer.contentsScale) == 3
      expect(borderLayer.sublayers?.first?.contentsScale) == 3
      expect(borderLayer.mask?.contentsScale) == 3
    }
  }

  func test_noImplicitAnimations() throws {
    // given: a layer with implicit animations
    layer.cornerRadius = 12
    layer.delegate = nil
    layer.border = solidBorder
    CATransaction.flush()

    // when: the native border changes
    layer.border = Border(.blue, 5)

    // then: it doesn't animate
    CATransaction.flush()
    expect(layer.animationKeys()) == nil

    // when: a border layer takes over and changes
    layer.masksToBounds = true
    for border in [solidBorder, Border(.blue, 5), gradientBorder, Border(gradientBorder.color, 5)] {
      layer.border = border
      layer.borderLayer?.layoutIfNeeded()
      CATransaction.flush()
    }
    layer.contentsScale = 3
    let borderLayer = try unwrapBorderLayer()

    // then: nothing animates
    expect(borderLayer.animationKeys()) == nil
    expect(borderLayer.mask?.animationKeys()) == nil
    expect(borderLayer.sublayers?.first?.animationKeys()) == nil
  }

  func test_released() {
    // given: a layer with a border layer
    weak var weakLayer: CALayer?
    weak var weakBorderLayer: CALayer?
    autoreleasepool {
      let layer = CALayer()
      layer.shape = Capsule()
      layer.border = gradientBorder
      layer.borderLayer?.layoutIfNeeded()
      weakLayer = layer
      weakBorderLayer = layer.borderLayer
      expect(weakBorderLayer) != nil
    }
    CATransaction.flush() // the transaction retains the layers

    // then: both are released with the layer
    expect(weakLayer) == nil
    expect(weakBorderLayer) == nil
  }

  // MARK: - Animations

  func test_resize() throws {
    for isClipped in [true, false] {
      // given: a gradient border on round corners
      layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      layer.cornerRadius = 12
      layer.masksToBounds = isClipped
      layer.border = gradientBorder
      layer.borderLayer?.layoutIfNeeded()
      CATransaction.flush()

      // when: the layer's size animates
      layer.animateFrame(to: CGRect(x: 0, y: 0, width: 300, height: 200), timing: .linear(duration: Constants.animationDuration))
      CATransaction.flush()

      // then: the border has the size on screen
      let expansion: CGFloat = isClipped ? 1 : 0
      for _ in 0 ..< 5 {
        wait(timeout: 0.05)
        let borderLayer = try unwrapBorderLayer()
        let size = try unwrap(layer.presentation()).bounds.size
        expect(size.width) < 300
        let ringSize = try unwrap(borderLayer.mask?.presentation()).bounds.size
        expect(borderLayer.presentation()?.bounds.width).to(beApproximatelyEqual(to: size.width, within: 0.5))
        expect(ringSize.width).to(beApproximatelyEqual(to: size.width + 2 * expansion, within: 0.5))
        expect(ringSize.height).to(beApproximatelyEqual(to: size.height + 2 * expansion, within: 0.5))
      }
      layer.removeAllAnimations()
    }
  }

  func test_cornerRadius_animates() throws {
    for border in [solidBorder, gradientBorder] {
      // given: a border on a layer that clips
      layer.cornerRadius = 4
      layer.masksToBounds = true
      layer.border = border
      layer.borderLayer?.layoutIfNeeded()
      CATransaction.flush()

      // when: the corner radius animates
      layer.cornerRadius = 24
      let animation = CABasicAnimation(keyPath: "cornerRadius")
      animation.fromValue = 4
      animation.toValue = 24
      animation.duration = Constants.animationDuration
      layer.add(animation, forKey: nil)
      CATransaction.flush()

      // then: the border has the corner radius on screen
      let borderLayer = try unwrapBorderLayer()
      let ringLayer = try unwrap(borderLayer.mask ?? borderLayer.sublayers?.first)
      for _ in 0 ..< 5 {
        wait(timeout: 0.05)
        let cornerRadius = try unwrap(layer.presentation()).cornerRadius
        expect(cornerRadius) < 24
        expect(borderLayer.presentation()?.cornerRadius).to(beApproximatelyEqual(to: cornerRadius, within: 0.1))
        expect(ringLayer.presentation()?.cornerRadius).to(beApproximatelyEqual(to: cornerRadius + 1, within: 0.1))
      }
      layer.removeAllAnimations()
    }
  }

  /// The path is made once, so that the border costs no more than the shape alone and can't be off from it.
  func test_shape_sameAnimationAsMask() throws {
    for border in [solidBorder, gradientBorder] {
      // given: a border on a shape
      layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      layer.shape = Ellipse()
      layer.border = border
      try expectSameAnimationAsMask(isAnimating: false)

      // when: resizes overlap
      for index in 0 ..< 10 {
        let size = index.isMultiple(of: 2) ? CGSize(width: 300, height: 200) : CGSize(width: 100, height: 60)
        layer.animateFrame(to: CGRect(origin: .zero, size: size), timing: .spring(response: Constants.animationDuration))

        // then: the border has the mask's path and animation
        try expectSameAnimationAsMask(isAnimating: index < 8) // there are live frames when there are more
      }
      layer.removeAllAnimations()
      try expectSameAnimationAsMask(isAnimating: false)

      // when: the shape animates, also during a resize
      for isResizing in [false, true] {
        if isResizing {
          layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 160), timing: .linear(duration: Constants.animationDuration))
        }
        layer.animateShape(from: Rectangle(cornerRadius: 4), to: Rectangle(cornerRadius: 24), timing: .linear(duration: Constants.animationDuration))

        // then: so does the border
        try expectSameAnimationAsMask(isAnimating: true)
      }
      layer.removeAllAnimations()
      layer.border = nil
      layer.shape = nil
    }
  }

  func test_shape_borderSetMidResize() throws {
    // given: a shape in the middle of overlapping resizes
    layer.shape = Ellipse()
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 300, height: 200), timing: .linear(duration: Constants.animationDuration))
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 160), timing: .linear(duration: Constants.animationDuration))
    layer.mask?.layoutIfNeeded()
    CATransaction.flush()

    // when: it gets a border
    layer.border = solidBorder

    // then: the border has the mask's path and animation
    try expectSameAnimationAsMask(isAnimating: true)

    // when: the border is removed
    weak var weakRingLayer = try unwrapShapeRingLayer()
    layer.border = nil

    // then: the shape doesn't keep its layer
    expect(weakRingLayer).toEventually(beNil())
    expect(self.layer.mask?.animation(forKey: "sizedPath")) != nil
  }

  func test_shape_borderSetWhileShapeAnimates() throws {
    // given: a shape that animates to another one
    layer.shape = Rectangle(cornerRadius: 4)
    layer.animateShape(to: Rectangle(cornerRadius: 24), timing: .linear(duration: Constants.animationDuration))
    layer.mask?.layoutIfNeeded()
    CATransaction.flush()

    for border in [solidBorder, gradientBorder, solidBorder] {
      // when: it gets a border, or another kind of border
      layer.border = border

      // then: the border has the mask's path and animation
      try expectSameAnimationAsMask(isAnimating: true)
    }
  }

  func test_shape_maskReplacedExternally() throws {
    // given: a border on a shape, whose mask is taken by something else
    layer.shape = Ellipse()
    layer.border = solidBorder
    let ringLayer = try unwrapShapeRingLayer()
    layer.mask = CALayer()

    // when: the layer is resized
    layer.bounds.size.width = 200

    // then: the border still follows the shape
    expect(ringLayer.path) == Ellipse().path(in: layer.bounds)

    // when: the shape is set again
    Assert.setTestAssertionFailureHandler { _, _, _, _, _ in } // the mask that was replaced
    layer.shape = Capsule()
    Assert.resetTestAssertionFailureHandler()

    // then: the border has the mask's path and animation
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 300, height: 200), timing: .linear(duration: Constants.animationDuration))
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 160), timing: .linear(duration: Constants.animationDuration))
    try expectSameAnimationAsMask(isAnimating: true)
  }

  /// Core Animation moves a border on round corners on its own, also when resizes overlap. Only a shape needs a path.
  func test_roundCorners_overlappingResizes_noPath() {
    for border in [solidBorder, gradientBorder] {
      for isClipped in [true, false] {
        // given: a border on round corners
        layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
        layer.cornerRadius = 12
        layer.masksToBounds = isClipped
        layer.border = border
        layer.borderLayer?.layoutIfNeeded()
        CATransaction.flush()

        // when: resizes overlap
        for index in 0 ..< 10 {
          let size = index.isMultiple(of: 2) ? CGSize(width: 300, height: 200) : CGSize(width: 100, height: 60)
          layer.animateFrame(to: CGRect(origin: .zero, size: size), timing: .spring(response: Constants.animationDuration))
          layer.borderLayer?.layoutIfNeeded()
          CATransaction.flush()

          // then: every layer has only animations of its frame, as many as the resizes
          for descendant in allLayers(under: layer) {
            expect(descendant is CAShapeLayer) == false
            let keyPaths = (descendant.animationKeys() ?? []).compactMap { (descendant.animation(forKey: $0) as? CAPropertyAnimation)?.keyPath }
            expect(Set(keyPaths)) == ["position", "bounds.size"]
            expect(keyPaths.filter { $0 == "bounds.size" }.count) == index + 1
            expect(descendant.animationKeys()?.contains { descendant.animation(forKey: $0) is CAKeyframeAnimation }) == false
          }
        }
        layer.removeAllAnimations()
      }
    }
  }

  // MARK: - Helpers

  /// Returns a layer and the layers under it, masks included.
  private func allLayers(under layer: CALayer) -> [CALayer] {
    [layer] + ((layer.sublayers ?? []) + [layer.mask].compactMap { $0 }).flatMap(allLayers(under:))
  }

  private func unwrapBorderLayer() throws -> HostBorderLayer {
    let borderLayer = try unwrap(layer.borderLayer)
    borderLayer.layoutIfNeeded()
    expect(borderLayer.superlayer) === layer
    expect(borderLayer.frame) == layer.bounds
    expect(layer.borderWidth) == 0
    expect(layer.borderColor) == nil
    return borderLayer
  }

  private func unwrapShapeRingLayer() throws -> CAShapeLayer {
    let borderLayer = try unwrapBorderLayer()
    return try unwrap((borderLayer.mask ?? borderLayer.sublayers?.first) as? CAShapeLayer)
  }

  private func expectNativeBorder(file: StaticString = #filePath, line: UInt = #line) {
    expect(self.layer.borderWidth, "border width", file: file, line: line) == 2
    expect(self.layer.borderColor, "border color", file: file, line: line) == Color.red.cgColor
    expect(self.layer.borderLayer, "border layer", file: file, line: line) == nil
    expect(self.layer.sublayers, "sublayers", file: file, line: line) == nil
  }

  private func expectNothing(file: StaticString = #filePath, line: UInt = #line) {
    expect(self.layer.borderWidth, "border width", file: file, line: line) == 0
    expect(self.layer.borderColor, "border color", file: file, line: line) == nil
    expect(self.layer.borderLayer, "border layer", file: file, line: line) == nil
    expect(self.layer.sublayers, "sublayers", file: file, line: line) == nil
  }

  /// Expects the border to have the path that the layer's mask has on screen.
  private func expectSameShapeOnScreen(file: StaticString = #filePath, line: UInt = #line) throws {
    let maskPath = try unwrap((layer.mask?.presentation() as? CAShapeLayer)?.path)
    let ringPath = try unwrap(unwrapShapeRingLayer().presentation()?.path)
    let maskCoordinates = points(of: maskPath).flatMap { [$0.x, $0.y] }
    let ringCoordinates = points(of: ringPath).flatMap { [$0.x, $0.y] }
    expect(ringCoordinates, "border's path", file: file, line: line).to(beApproximatelyEqual(to: maskCoordinates, within: 0.1))
  }

  /// Expects the border to have the path of the layer's mask, and the same animation of it.
  private func expectSameAnimationAsMask(isAnimating: Bool, file: StaticString = #filePath, line: UInt = #line) throws {
    let ringLayer = try unwrapShapeRingLayer()
    let maskLayer = try unwrap(layer.mask as? CAShapeLayer)
    maskLayer.layoutIfNeeded()
    ringLayer.layoutIfNeeded()

    let animations = [maskLayer, ringLayer].map { $0.animation(forKey: "sizedPath") as? CAPropertyAnimation }
    expect(animations[0] != nil, "mask is animating", file: file, line: line) == isAnimating
    expect(ringLayer.path, "border's path", file: file, line: line) == maskLayer.path
    expect(that: self.paths(of: animations[1]) == self.paths(of: animations[0]), "border and mask have the same animated paths", file: file, line: line)
    expect(animations[1]?.duration, "duration", file: file, line: line) == animations[0]?.duration
    expect(animations[1]?.beginTime, "begin time", file: file, line: line) == animations[0]?.beginTime
  }

  private func paths(of animation: CAAnimation?) -> [CGPath] {
    let values = (animation as? CABasicAnimation).map { [$0.fromValue, $0.toValue].compactMap { $0 } } ?? (animation as? CAKeyframeAnimation)?.values ?? []
    return values.map { $0 as! CGPath } // swiftlint:disable:this force_cast
  }

  private func points(of path: CGPath) -> [CGPoint] {
    var points: [CGPoint] = []
    path.applyWithBlock { element in
      let count: Int
      switch element.pointee.type {
      case .moveToPoint,
           .addLineToPoint:
        count = 1
      case .addQuadCurveToPoint:
        count = 2
      case .addCurveToPoint:
        count = 3
      default:
        count = 0
      }
      points += (0 ..< count).map { element.pointee.points[$0] }
    }
    return points
  }

  /// Returns what a layer and the layers under it look like.
  private func describe(_ layer: CALayer) -> String {
    func components(_ color: CGColor?) -> [CGFloat]? {
      color?.components
    }
    let shapeLayer = layer as? CAShapeLayer
    // without a width, the border's color doesn't show
    let borderColor = layer.borderWidth > 0 ? components(layer.borderColor) : nil
    let parts: [Any?] = [
      layer.frame, layer.cornerRadius, layer.borderWidth, borderColor, components(layer.backgroundColor), layer.contentsScale,
      layer.zPosition, layer.masksToBounds, (layer as? CAGradientLayer)?.colors?.count, shapeLayer?.lineWidth,
      components(shapeLayer?.strokeColor), components(shapeLayer?.fillColor), shapeLayer?.path?.boundingBoxOfPath,
      layer.animationKeys(),
    ]
    let own = parts.map { $0.map { "\($0)" } ?? "-" }.joined(separator: " ")
    return "\(own) mask(\(layer.mask.map(describe) ?? "-")) sublayers(\((layer.sublayers ?? []).map(describe).joined(separator: ", ")))"
  }

  // MARK: - Constants

  private enum Constants {

    /// Long enough that an animation can't finish before a test has looked at it, even on a stalled test machine.
    static let animationDuration: TimeInterval = 5
  }
}
