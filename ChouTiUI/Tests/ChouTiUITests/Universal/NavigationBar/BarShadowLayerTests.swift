//
//  BarShadowLayerTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/15/26.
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

import ComposeUI
@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

@MainActor
class BarShadowLayerTests: XCTestCase {

  func test_update_bottomEdge() throws {
    // given: a layer at a navigation bar's frame
    let layer = BarShadowLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 320, height: 44)

    // when: draw the shadow past the bottom edge
    let scale = DisplayScale(2)
    layer.contentsScale = scale.scale
    layer.update(edge: .bottom)

    // then: a dark shadow falls down, along a path wider than the bar so it doesn't fade at the sides
    #if canImport(UIKit)
    let radius = 1 + scale.pixel
    expect(layer.shadowOpacity) == 0.333
    expect(layer.shadowOffset) == CGSize(width: 0, height: scale.pixel)
    #else
    let radius: CGFloat = 1
    expect(layer.shadowOpacity) == 0.25
    expect(layer.shadowOffset) == CGSize(width: 0, height: 1 + scale.halfPoint)
    #endif
    expect(layer.shadowColor) == Color.blackBlue.cgColor
    expect(layer.shadowRadius) == radius
    expect(try layer.shadowPath.unwrap().boundingBoxOfPath) == CGRect(x: -radius - 2, y: 0, width: 320 + 2 * (radius + 2), height: 44)
  }

  func test_update_topEdge() throws {
    // given: a layer at a toolbar's frame
    let layer = BarShadowLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 320, height: 44)

    // when: draw the shadow past the top edge
    let scale = DisplayScale(2)
    layer.contentsScale = scale.scale
    layer.update(edge: .top)

    // then: a fainter shadow falls up by the same amount that a navigation bar's shadow falls down
    expect(layer.shadowOpacity) == 0.2
    #if canImport(UIKit)
    expect(layer.shadowOffset) == CGSize(width: 0, height: -scale.pixel)
    #else
    expect(layer.shadowOffset) == CGSize(width: 0, height: -(1 + scale.halfPoint))
    #endif
  }

  func test_update_scale() {
    for scale in [DisplayScale(1), DisplayScale(2), DisplayScale(3)] {
      // given: a layer for a display with a scale
      let layer = BarShadowLayer()
      layer.frame = CGRect(x: 0, y: 0, width: 320, height: 44)
      layer.contentsScale = scale.scale

      // when: draw the shadow
      layer.update(edge: .bottom)

      // then: the shadow is in whole pixels of that scale
      expectShadow(of: layer, at: scale)
    }
  }

  func test_contentsScale() {
    // given: a layer with its shadow
    let layer = BarShadowLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 320, height: 44)
    layer.contentsScale = 2
    layer.update(edge: .bottom)

    for scale in [DisplayScale(1), DisplayScale(3), DisplayScale(2)] {
      // when: the layer moves to a display with another scale
      layer.contentsScale = scale.scale

      // then: the shadow is in whole pixels of that scale, past the same edge
      expectShadow(of: layer, at: scale)
      expect(layer.shadowOffset.height) > 0
    }
  }

  func test_contentsScale_beforeUpdate() {
    // given: a layer without a shadow
    let layer = BarShadowLayer()

    // when: its scale changes
    layer.contentsScale = layer.contentsScale == 3 ? 2 : 3

    // then: it still draws no shadow
    expect(layer.shadowOpacity) == 0
    expect(layer.shadowPath) == nil
  }

  func test_resize() throws {
    // given: a layer with its shadow
    let layer = BarShadowLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 320, height: 44)
    layer.update(edge: .bottom)

    // when: the bar gets wider, and the layer lays out
    layer.frame = CGRect(x: 0, y: 0, width: 800, height: 44)
    layer.layoutIfNeeded()

    // then: the shadow follows the new width, past the same edge
    expect(try layer.shadowPath.unwrap().boundingBoxOfPath.width) == 800 + 2 * (layer.shadowRadius + 2)
    expect(layer.shadowOffset.height) > 0
  }

  func test_resize_beforeUpdate() {
    // given: a layer without a shadow
    let layer = BarShadowLayer()

    // when: it gets a size, and lays out
    layer.frame = CGRect(x: 0, y: 0, width: 320, height: 44)
    layer.layoutIfNeeded()

    // then: it still draws no shadow
    expect(layer.shadowOpacity) == 0
    expect(layer.shadowPath) == nil
  }

  func test_update_animated() throws {
    // given: a layer in a window with its shadow
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: view)
    defer { window.close() }
    let layer = BarShadowLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 320, height: 44)
    view.unsafeLayer.addSublayer(layer)
    layer.update(edge: .bottom)
    expect(layer.animationKeys()) == nil

    // when: the layer gets wider, and the shadow follows in an animation
    layer.disableActions(for: "bounds", "position") {
      layer.frame = CGRect(x: 0, y: 0, width: 480, height: 44)
    }
    layer.update(edge: .bottom, animationTiming: .easeInEaseOut(duration: 1))

    // then: the shadow's path animates to the new width
    expect(layer.animationKeys()?.contains { $0.hasPrefix("shadowPath") }) == true
    expect(try layer.shadowPath.unwrap().boundingBoxOfPath.width) == 480 + 2 * (layer.shadowRadius + 2)

    // when: the layer lays out at its new size
    let animationKeys = layer.animationKeys()
    let path = layer.shadowPath
    layer.layoutIfNeeded()

    // then: the shadow is as it was, still in its animation
    expect(layer.animationKeys()) == animationKeys
    expect(layer.shadowPath) == path
  }

  // MARK: - Helpers

  /// Expects the shadow past the bottom edge to be in whole pixels of a scale.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - scale: The scale.
  private func expectShadow(of layer: BarShadowLayer, at scale: DisplayScale) {
    #if canImport(UIKit)
    expect(layer.shadowOffset) == CGSize(width: 0, height: scale.pixel)
    expect(layer.shadowRadius) == 1 + scale.pixel
    #else
    expect(layer.shadowOffset) == CGSize(width: 0, height: 1 + scale.halfPoint)
    expect(layer.shadowRadius) == 1
    #endif
  }
}
