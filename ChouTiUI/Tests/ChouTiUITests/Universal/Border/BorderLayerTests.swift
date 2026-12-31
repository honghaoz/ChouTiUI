//
//  BorderLayerTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 2/5/26.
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

class BorderLayerTests: XCTestCase {

  func test_defaults() {
    // given: a border that isn't set up
    let layer = BorderLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)

    // when: layout the layer
    layer.layoutIfNeeded()

    // then: it's a 1 point border without round corners, which the layer or its mask has
    let borderedLayer = layer.mask ?? layer
    expect(layer.borderContent) == .color(.black)
    expect(borderedLayer.borderWidth) == 1
    expect(borderedLayer.cornerRadius) == 0
  }

  // MARK: - Border Content Invalidation

  /// Verifies changing `borderContent` marks the layer dirty so the next layout cycle picks up the new content.
  func test_borderContent_change_triggersLayout() {
    // given: a laid-out solid-color border
    let layer = makeBorderLayer(usesNativeBorderOffset: true)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12)
    layer.layoutIfNeeded()
    expect(layer.needsLayout()) == false
    expect(layer.borderColor) == Color.red.cgColor

    // when: border content changes to a different color
    layer.borderContent = .color(.blue)

    // then: layout is invalidated and the new color is applied after layout
    expect(layer.needsLayout()) == true
    layer.layoutIfNeeded()
    expect(layer.borderColor) == Color.blue.cgColor
  }

  /// Verifies assigning the same `borderContent` value does not invalidate layout.
  func test_borderContent_sameValue_doesNotTriggerLayout() {
    // given: a laid-out solid-color border
    let layer = makeBorderLayer(usesNativeBorderOffset: true)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12)
    layer.layoutIfNeeded()
    expect(layer.needsLayout()) == false

    // when: the same border content is assigned again
    layer.borderContent = .color(.red)

    // then: layout is not invalidated
    expect(layer.needsLayout()) == false
  }

  // MARK: - Border Width

  /// Verifies `borderWidth` reads back the value set, regardless of the rendering mode.
  func test_borderWidth_getter_returnsSetValue() {
    // given: a border layer using the mask-based rendering mode
    let layer = makeBorderLayer(usesNativeBorderOffset: false)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12)

    // then: the default border width is 1
    expect(layer.borderWidth) == 1

    // when: setting the border width
    layer.borderWidth = 4

    // then: the getter returns the set value before any layout
    expect(layer.borderWidth) == 4

    // when: layout runs in the mask-based rendering mode
    layer.layoutIfNeeded()

    // then: the mask-based mode is in effect and the getter still returns the set value
    expect(layer.mask) != nil
    expect(layer.borderWidth) == 4
  }

  func test_borderWidth_change_triggersLayout() {
    // given: a laid-out border
    let layer = makeBorderLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.layoutIfNeeded()

    // when: the same width is set again
    layer.borderWidth = 4

    // then: layout isn't invalidated
    expect(layer.needsLayout()) == false

    // when: the width changes
    layer.borderWidth = 6

    // then: the border has the new width after layout
    expect(layer.needsLayout()) == true
    layer.layoutIfNeeded()
    expect(layer.mask?.borderWidth) == 6
  }

  func test_borderWidth_animation() throws {
    // given: a border that the layer draws itself, in a window
    let window = TestWindow()
    window.orderInOffScreen()
    defer { window.orderOutOffScreen() }
    let layer = makeBorderLayer(usesNativeBorderOffset: true)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 10
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12)
    window.layer.addSublayer(layer)
    wait(timeout: 0.05)

    // when: the width animates, held at a quarter of the way
    let animation = CABasicAnimation(keyPath: "borderWidth")
    animation.fromValue = 2
    animation.toValue = 10
    animation.duration = 1
    animation.beginTime = 1e-9
    layer.speed = 0
    layer.timeOffset = 0.25
    layer.add(animation, forKey: "borderWidth")
    CATransaction.flush()

    // then: the layer on screen has the width on the way
    try expect(layer.presentation().unwrap().borderWidth).to(beApproximatelyEqual(to: 4, within: 0.01))
    expect(layer.borderWidth) == 10
  }

  // MARK: - Border Content Layer

  func test_contentLayer_colorAndGradient_shareLayer() throws {
    // given: a masked border with a color
    let gradient = LinearGradientColor(colors: [.red, .green], locations: [0, 1])
    let layer = makeBorderLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderContent = .color(.blue)
    layer.borderMask = .shape(Capsule())
    layer.layoutIfNeeded()
    let contentLayer = try (layer.sublayers?.first).unwrap()
    expect(contentLayer.background) == .color(.blue)

    // when: the content changes to a gradient
    layer.borderContent = .gradient(.linearGradient(gradient))
    layer.layoutIfNeeded()

    // then: the same layer shows the gradient
    expect(layer.sublayers) == [contentLayer]
    expect(contentLayer.background) == .linearGradient(gradient)

    // when: the content changes back to a color
    layer.borderContent = .color(.red)
    layer.layoutIfNeeded()

    // then: the same layer shows the color, without the gradient
    expect(layer.sublayers) == [contentLayer]
    expect(contentLayer.background) == .color(.red)
    expect(contentLayer.sublayers?.count ?? 0) == 0
  }

  func test_contentLayer_removed_whenLayerDrawsBorder() {
    let externalLayer = CALayer()
    for borderContent in [BorderLayer.BorderContent.gradient(.linearGradient(LinearGradientColor(colors: [.red, .green], locations: [0, 1]))), .layer(externalLayer)] {
      // given: a masked border
      let layer = makeBorderLayer(usesNativeBorderOffset: true)
      layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      layer.borderWidth = 4
      layer.borderContent = borderContent
      layer.borderMask = .cornerRadius(12)
      layer.layoutIfNeeded()
      expect(layer.sublayers?.count) == 1
      expect(layer.mask) != nil

      // when: the content changes to a color, which the layer draws itself
      layer.borderContent = .color(.red)
      layer.layoutIfNeeded()

      // then: the content layer and the mask are gone
      expect(layer.sublayers?.count ?? 0) == 0
      expect(layer.mask) == nil
      expect(layer.borderColor) == Color.red.cgColor
      expect(layer.cornerRadius) == 12
    }
    expect(externalLayer.superlayer) == nil
  }

  func test_contentLayer_externalLayer_withDelegate() {
    // given: a content layer that has a delegate of its own
    class Delegate: NSObject, CALayerDelegate {}
    let delegate = Delegate()
    let contentLayer = CALayer()
    contentLayer.delegate = delegate
    let layer = makeBorderLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderContent = .layer(contentLayer)

    // then: it asserts, and the content layer keeps its delegate
    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessage = message
    }
    layer.layoutIfNeeded()
    Assert.resetTestAssertionFailureHandler()
    expect(assertionMessage) == "border content layer's delegate should be nil"
    expect(contentLayer.delegate) === delegate
    expect(contentLayer.superlayer) === layer
  }

  // MARK: - Border Mask Layer

  func test_maskLayer_changesBetweenCornerRadiusAndShape() throws {
    // given: a border with a corner radius mask
    let layer = makeBorderLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderMask = .cornerRadius(12)
    layer.layoutIfNeeded()
    let cornerRadiusMask = try layer.mask.unwrap()

    // when: only the corner radius changes
    layer.borderMask = .cornerRadius(16)
    layer.layoutIfNeeded()

    // then: the mask layer stays
    expect(layer.mask) === cornerRadiusMask
    expect(cornerRadiusMask.cornerRadius) == 16

    // when: the mask changes to a shape
    layer.borderMask = .shape(Ellipse())
    layer.layoutIfNeeded()

    // then: a line along the shape masks the border, of which the inner half shows
    let shapeMask = try (layer.mask as? CAShapeLayer).unwrap()
    expect(shapeMask.lineWidth) == 8
    expect(shapeMask.fillColor) == nil
    expect(shapeMask.path) == Ellipse().path(in: layer.bounds)
    expect((shapeMask.mask as? CAShapeLayer)?.path) == Ellipse().path(in: layer.bounds)

    // when: the scale changes
    layer.contentsScale = 3
    layer.setNeedsLayout()
    layer.layoutIfNeeded()

    // then: the shapes are drawn at that scale
    expect(shapeMask.contentsScale) == 3
    expect(shapeMask.mask?.contentsScale) == 3

    // when: the mask changes back to a corner radius
    layer.borderMask = .cornerRadius(8)
    layer.layoutIfNeeded()

    // then: the mask has the border again
    expect(layer.mask as? CAShapeLayer) == nil
    expect(layer.mask?.cornerRadius) == 8
    expect(layer.mask?.borderWidth) == 4
  }

  func test_shape_notOffsetable() throws {
    /// A rectangle without support for an offset.
    struct FixedRectangle: Shape {
      func path(in rect: CGRect) -> CGPath {
        CGPath(rect: rect, transform: nil)
      }
    }

    for (offset, expansion) in [(8.0, 8.0), (0, 0), (-8, 0)] {
      // given: a border with a shape that can't be offset
      let layer = makeBorderLayer()
      layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
      layer.borderMask = .shape(FixedRectangle(), offset: offset)

      // when: layout the layer
      layer.layoutIfNeeded()

      // then: the shape is made for the offset bounds
      let maskLayer = try (layer.mask as? CAShapeLayer).unwrap()
      expect(maskLayer.frame) == layer.bounds.expanded(by: expansion)
      let pathBounds = try maskLayer.path.unwrap().boundingBoxOfPath
      expect(maskLayer.convert(pathBounds, to: layer)) == layer.bounds.expanded(by: offset)
    }
  }

  // MARK: - Unsupported Properties

  func test_unsupportedProperties() {
    // given: a border
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    let layer = makeBorderLayer()

    // when: setting the properties that the border manages
    layer.borderColor = Color.red.cgColor
    layer.cornerRadius = 10
    Assert.resetTestAssertionFailureHandler()

    // then: it asserts and they don't change
    expect(assertionMessages) == [
      "borderColor is not supported on BorderLayer, use borderContent instead.",
      "cornerRadius is not supported on BorderLayer, use borderMask instead.",
    ]
    expect(layer.cornerRadius) == 0
  }

  /// Verifies switching `.layer(A)` to `.layer(B)` removes A so it does not leak as a permanent sublayer.
  func test_externalLayer_switch_removesPreviousLayer() {
    // given: a border using an external content layer A
    let layer = makeBorderLayer(usesNativeBorderOffset: false)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderMask = .cornerRadius(12)

    let layerA = CALayer()
    let layerB = CALayer()
    layer.borderContent = .layer(layerA)
    layer.layoutIfNeeded()

    expect(layerA.superlayer) === layer

    // when: border content switches to a different external layer B
    layer.borderContent = .layer(layerB)
    layer.layoutIfNeeded()

    // then: A is detached and B is the only tracked external content layer
    expect(layerA.superlayer) == nil
    expect(layerB.superlayer) === layer
    expect(layer.sublayers?.contains(layerA) ?? false) == false
    expect(layer.sublayers?.contains(layerB) ?? false) == true
  }

  // MARK: - Solid Color + Corner Radius

  func test_solidColor_cornerRadius_zeroOffset_useNativeBorderOffset() {
    // given: a border layer with native border offset support
    let layer = makeBorderLayer(usesNativeBorderOffset: true)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12)

    // when: layout the layer
    layer.layoutSublayers()

    // then: the layer should not have a mask and no sublayers
    expect(layer.mask) == nil
    expect(layer.sublayers?.count ?? 0) == 0

    // then: the layer should have a border properties set as expected
    expect(layer.borderColor) == Color.red.cgColor
    expect(layer.cornerRadius) == 12
    expect(layer.borderWidth) == 4
    expect(layer.cornerCurve) == .continuous
    if #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
      expect(layer.borderOffset) == 0
    }
  }

  func test_solidColor_cornerRadius_zeroOffset_useMaskLayer() throws {
    // given: a border layer with fallback border offset support
    let layer = makeBorderLayer(usesNativeBorderOffset: false)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12)

    // when: layout the layer
    layer.layoutSublayers()

    // then: the layer should have a content layer for the solid color
    let contentLayer = try (layer.sublayers?.first as? CALayer).unwrap()
    expect(contentLayer.frame) == layer.bounds
    expect(contentLayer.backgroundColor) == Color.red.cgColor
    expect(contentLayer.contentsScale) == layer.contentsScale

    // then: the layer should have a mask layer for masking the solid color
    let maskLayer = try layer.mask.unwrap()
    expect(maskLayer.frame) == layer.bounds
    expect(maskLayer.cornerRadius) == 12
    expect(maskLayer.borderWidth) == 4
    expect(maskLayer.cornerCurve) == .continuous
    if #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
      expect(layer.borderOffset) == 0
    }
  }

  func test_solidColor_cornerRadius_positiveOffset_useNativeBorderOffset() {
    // given: a border layer with native border offset support
    let layer = makeBorderLayer(usesNativeBorderOffset: true)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12, offset: 3)

    // when: layout the layer
    layer.layoutSublayers()

    // then: the layer should not have a mask and no sublayers
    expect(layer.mask) == nil
    expect(layer.sublayers?.count ?? 0) == 0

    // then: the layer should have border properties set as expected
    expect(layer.borderColor) == Color.red.cgColor
    expect(layer.cornerRadius) == 12
    expect(layer.borderWidth) == 4
    expect(layer.cornerCurve) == .continuous
    if #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
      expect(layer.borderOffset) == 3
    }
  }

  func test_solidColor_cornerRadius_positiveOffset_useMaskLayer() throws {
    // given: a border layer with fallback border offset support
    let layer = makeBorderLayer(usesNativeBorderOffset: false)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12, offset: 3)

    // when: layout the layer
    layer.layoutSublayers()

    // then: the layer should have a content layer for the solid color
    let contentLayer = try (layer.sublayers?.first as? CALayer).unwrap()
    expect(contentLayer.frame) == layer.bounds.expanded(by: 3)
    expect(contentLayer.backgroundColor) == Color.red.cgColor
    expect(contentLayer.contentsScale) == layer.contentsScale

    // then: the layer should have a mask layer for masking the solid color
    let maskLayer = try layer.mask.unwrap()
    expect(maskLayer.frame) == layer.bounds.expanded(by: 3)
    expect(maskLayer.cornerRadius) == 15
    expect(maskLayer.borderWidth) == 4
    expect(maskLayer.cornerCurve) == .continuous
    if #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
      expect(layer.borderOffset) == 0
    }
  }

  func test_solidColor_cornerRadius_negativeOffset_useNativeBorderOffset() {
    // given: a border layer with native border offset support
    let layer = makeBorderLayer(usesNativeBorderOffset: true)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12, offset: -3)

    // when: layout the layer
    layer.layoutSublayers()

    // then: the layer should not have a mask and no sublayers
    expect(layer.mask) == nil
    expect(layer.sublayers?.count ?? 0) == 0

    // then: the layer should have border properties set as expected
    expect(layer.borderColor) == Color.red.cgColor
    expect(layer.cornerRadius) == 12
    expect(layer.borderWidth) == 4
    expect(layer.cornerCurve) == .continuous
    if #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
      expect(layer.borderOffset) == -3
    }
  }

  func test_solidColor_cornerRadius_negativeOffset_useMaskLayer() throws {
    // given: a border layer with fallback border offset support
    let layer = makeBorderLayer(usesNativeBorderOffset: false)
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .cornerRadius(12, offset: -3)

    // when: layout the layer
    layer.layoutSublayers()

    // then: the layer should have a content layer for the solid color
    let contentLayer = try (layer.sublayers?.first as? CALayer).unwrap()
    expect(contentLayer.frame) == layer.bounds
    expect(contentLayer.backgroundColor) == Color.red.cgColor
    expect(contentLayer.contentsScale) == layer.contentsScale

    // then: the layer should have a mask layer for masking the solid color
    let maskLayer = try layer.mask.unwrap()
    expect(maskLayer.frame) == layer.bounds.expanded(by: -3)
    expect(maskLayer.cornerRadius) == 9
    expect(maskLayer.borderWidth) == 4
    expect(maskLayer.cornerCurve) == .continuous
    if #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
      expect(layer.borderOffset) == 0
    }
  }

  // MARK: - Gradient + Corner Radius

  func test_gradient_cornerRadius_positiveOffset_useNativeBorderOffset() {
    let layer = makeBorderLayer(usesNativeBorderOffset: true)
    layer.frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    layer.borderWidth = 3
    layer.borderContent = .gradient(.linearGradient(LinearGradientColor(colors: [.red, .green], locations: [0, 1])))
    layer.borderMask = .cornerRadius(10, cornerCurve: .circular, offset: 6)

    layer.layoutSublayers()

    expect(layer.mask as? CAShapeLayer) == nil
    expect(layer.mask?.frame) == layer.bounds
    expect(layer.mask?.cornerRadius) == 10
  }

  func test_gradient_cornerRadius_positiveOffset_useMaskLayer() {
    let layer = makeBorderLayer(usesNativeBorderOffset: false)
    layer.frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    layer.borderWidth = 3
    layer.borderContent = .gradient(.linearGradient(LinearGradientColor(colors: [.red, .green], locations: [0, 1])))
    layer.borderMask = .cornerRadius(10, cornerCurve: .circular, offset: 6)

    layer.layoutSublayers()

    expect(layer.mask as? CAShapeLayer) == nil
    expect(layer.mask?.frame) == layer.bounds.expanded(by: 6)
    expect(layer.mask?.cornerRadius) == 16
  }

  /// The layer keeps its border width in the mask-based rendering mode, so the layer's own border color must be clear.
  /// Otherwise, the layer's own border covers the border content.
  func test_gradient_cornerRadius_ownBorderIsClear() {
    // given: a gradient border, which renders with the mask-based mode
    let layer = makeBorderLayer(usesNativeBorderOffset: true)
    layer.frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    layer.borderWidth = 10
    layer.borderContent = .gradient(.linearGradient(LinearGradientColor(colors: [.yellow, .cyan], locations: [0, 1])))
    layer.borderMask = .cornerRadius(30)

    // when: layout the layer
    layer.layoutSublayers()

    // then: the layer's own border is invisible
    expect(layer.borderWidth) == 10
    expect(layer.borderColor?.alpha) == 0
  }

  // MARK: - Solid Color + Shape

  /// Verifies `.shape(Rectangle, offset:)` updates the internal mask path even when bounds stay the same.
  ///
  /// Regression context:
  /// When offset changed from `0` to a negative value without any bounds change, the stroke path updated
  /// but the nested mask path could remain stale, making the visible border appear thicker.
  /// This test ensures the stroke path and mask path remain aligned after the offset-only update.
  func test_solidColor_shape_negativeOffset_updatesMaskPath_whenBoundsUnchanged() {
    // given: a shape border starts with offset 0 so baseline stroke/mask geometry is captured
    let layer = makeBorderLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .shape(Rectangle(cornerRadius: 12), offset: 0)

    layer.layoutSublayers()

    guard let initialBorderMaskLayer = layer.mask as? CAShapeLayer else {
      fail("expected shape border mask layer.")
      return
    }
    let initialMaskPathBounds = (initialBorderMaskLayer.mask as? CAShapeLayer)?.path?.boundingBoxOfPath

    // when: only offset changes to a negative value while bounds stay unchanged
    layer.borderMask = .shape(Rectangle(cornerRadius: 12), offset: -8)
    layer.layoutSublayers()

    guard let updatedBorderMaskLayer = layer.mask as? CAShapeLayer else {
      fail("expected shape border mask layer after offset update.")
      return
    }

    let updatedStrokePathBounds = updatedBorderMaskLayer.path?.boundingBoxOfPath
    let updatedMaskPathBounds = (updatedBorderMaskLayer.mask as? CAShapeLayer)?.path?.boundingBoxOfPath

    // then: stroke and nested mask paths are both updated and remain aligned
    expect(initialMaskPathBounds) != nil
    expect(updatedStrokePathBounds) != nil
    expect(updatedMaskPathBounds) != nil
    expect(updatedMaskPathBounds) == updatedStrokePathBounds
    expect(updatedMaskPathBounds) != initialMaskPathBounds
  }

  func test_resize_layersFollow() throws {
    // given: borders made of a content layer and a mask, that reach past the layer, and don't
    for (borderMask, expansion) in [(BorderLayer.BorderMask.shape(Rectangle(cornerRadius: 12), offset: 8), 8.0), (.shape(Rectangle(cornerRadius: 12), offset: -8), 0), (.cornerRadius(12, offset: 8), 8), (.cornerRadius(12, offset: -8), 0)] {
      for borderContent in [BorderLayer.BorderContent.color(.red), .gradient(.linearGradient(LinearGradientColor(colors: [.red, .green], locations: [0, 1]))), .layer(CALayer())] {
        let window = TestWindow()
        window.orderInOffScreen()
        defer { window.orderOutOffScreen() }
        let layer = makeBorderLayer()
        layer.test.usesNativeBorderOffset = false
        layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        layer.borderContent = borderContent
        layer.borderMask = borderMask
        window.layer.addSublayer(layer)
        wait(timeout: 0.05)

        // when: the layer resizes with keyframes in a group
        let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
        animation.values = [100, 400, 200]
        animation.duration = 10
        let group = CAAnimationGroup()
        group.animations = [animation]
        group.duration = 10
        layer.bounds.size.width = 200
        layer.add(group, forKey: "size")
        wait(timeout: 0.1)

        // then: the border's layers follow the size on screen
        let bounds = try layer.presentation().unwrap().bounds
        expect(bounds.width) < 200 // it still animates
        let contentLayer = try layer.sublayers.unwrap()[0].presentation().unwrap()
        expect(contentLayer.frame.width).to(beApproximatelyEqual(to: bounds.width + 2 * expansion, within: 1))
        expect(contentLayer.frame.minX).to(beApproximatelyEqual(to: -expansion, within: 0.01))
        let maskLayer = try layer.mask.unwrap().presentation().unwrap()
        switch borderMask {
        case .cornerRadius(_, _, let offset):
          expect(maskLayer.frame.width).to(beApproximatelyEqual(to: bounds.width + 2 * offset, within: 1))
        case .shape(_, let offset):
          try expect((maskLayer as? CAShapeLayer).unwrap().path.unwrap().boundingBoxOfPath.width).to(beApproximatelyEqual(to: bounds.width + 2 * offset, within: 1))
          let clipLayer = try (maskLayer.mask as? CAShapeLayer).unwrap()
          try expect(clipLayer.path.unwrap().boundingBoxOfPath.width).to(beApproximatelyEqual(to: bounds.width + 2 * offset, within: 1))
        }
      }
    }
  }

  func test_offset_changedMidResize() throws {
    // given: a border in the middle of a resize
    let window = TestWindow()
    window.orderInOffScreen()
    defer { window.orderOutOffScreen() }
    let layer = makeBorderLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.borderContent = .color(.red)
    layer.borderMask = .shape(Rectangle())
    window.layer.addSublayer(layer)
    wait(timeout: 0.05)
    let animation = CABasicAnimation(keyPath: "bounds.size.width")
    animation.fromValue = 100
    animation.toValue = 200
    animation.duration = 10
    layer.bounds.size.width = 200
    layer.add(animation, forKey: "size")
    wait(timeout: 0.05)

    // when: its offset changes
    layer.borderMask = .shape(Rectangle(), offset: 8)
    wait(timeout: 0.05)

    // then: its layers are at the new offset from the size on screen
    let width = try layer.presentation().unwrap().bounds.width
    expect(width) < 120
    try expect(layer.sublayers.unwrap()[0].presentation().unwrap().bounds.width).to(beApproximatelyEqual(to: width + 16, within: 0.5))
    let maskLayer = try (layer.mask?.presentation() as? CAShapeLayer).unwrap()
    expect(maskLayer.bounds.width).to(beApproximatelyEqual(to: width + 16, within: 0.5))
    expect(maskLayer.path?.boundingBoxOfPath.width).to(beApproximatelyEqual(to: width + 16, within: 0.5))
    expect((maskLayer.mask as? CAShapeLayer)?.path?.boundingBoxOfPath.width).to(beApproximatelyEqual(to: width + 16, within: 0.5))
  }

  func test_shape_doesNotInterceptOtherLayers() {
    // given: the layout method that all layers share
    let method = class_getMethodImplementation(CALayer.self, #selector(CALayer.layoutSublayers))

    // when: a border with a shape is laid out
    let layer = makeBorderLayer()
    layer.borderContent = .color(.red)
    layer.borderMask = .shape(Rectangle())
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.layoutIfNeeded()

    // then: the method is the same
    expect(class_getMethodImplementation(CALayer.self, #selector(CALayer.layoutSublayers)) == method) == true
  }

  /// Verifies changing only the shape (same bounds and offset) refreshes the mask path immediately.
  ///
  /// Regression context:
  /// Replacing the shape left the previous geometry on screen until the next bounds change.
  func test_solidColor_shape_change_updatesMaskPath_whenBoundsAndOffsetUnchanged() {
    // given: a shape border with a fixed offset
    let layer = makeBorderLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    layer.borderWidth = 4
    layer.borderContent = .color(.red)
    layer.borderMask = .shape(Rectangle(cornerRadius: 12), offset: -8)
    layer.layoutIfNeeded()

    guard let initialBorderMaskLayer = layer.mask as? CAShapeLayer,
          let initialStrokePath = initialBorderMaskLayer.path
    else {
      fail("expected shape border mask layer with a stroke path.")
      return
    }

    // when: only the shape identity changes while bounds and offset stay the same
    layer.borderMask = .shape(Ellipse(), offset: -8)
    layer.layoutIfNeeded()

    guard let updatedBorderMaskLayer = layer.mask as? CAShapeLayer,
          let updatedStrokePath = updatedBorderMaskLayer.path
    else {
      fail("expected shape border mask layer after shape update.")
      return
    }

    let updatedMaskPath = (updatedBorderMaskLayer.mask as? CAShapeLayer)?.path

    // then: stroke path reflects the new shape, and nested mask path stays aligned
    expect(updatedStrokePath.pathElements()) != initialStrokePath.pathElements()
    expect(updatedMaskPath) != nil
    expect(updatedMaskPath?.pathElements()) == updatedStrokePath.pathElements()
  }

  // MARK: - Helper Methods

  private func makeBorderLayer(usesNativeBorderOffset: Bool = false) -> BorderLayer {
    let layer = BorderLayer()
    layer.test.usesNativeBorderOffset = usesNativeBorderOffset
    _ = layer.test.usesNativeBorderOffset // to cover the property setter
    return layer
  }
}
