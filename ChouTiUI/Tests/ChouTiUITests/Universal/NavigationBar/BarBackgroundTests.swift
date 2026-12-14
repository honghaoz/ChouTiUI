//
//  BarBackgroundTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/3/26.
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
import XCTest

@testable import ChouTiUI

@MainActor
class BarBackgroundTests: XCTestCase {

  func test_plain() {
    // given: a background without a shadow
    let view = makeView(hasShadow: false)

    // then: it has a gradient
    expect(layers(of: view).contains { $0 is CAGradientLayer }) == true
  }

  func test_shadow() {
    // given: a background with a shadow
    let view = makeView(hasShadow: true)

    // then: it has one more layer than a plain one
    expect(layers(of: view).count) == layers(of: makeView(hasShadow: false)).count + 1
  }

  func test_texture() throws {
    // given: a background
    let view = makeView(hasShadow: false)

    // then: the texture is blended into the gradient
    let texture = try layers(of: view).first { $0.compositingFilter != nil }.unwrap()
    expect(texture.opacity) == 0.1
    expect(texture.frame) == view.bounds

    // when: the background is removed
    view.setContent { SpacerNode() }
    view.refresh(animated: false)

    // then: the layer is back to normal, so it can be used for something else
    expect(texture.opacity) == 1
    expect(texture.compositingFilter) == nil
  }

  func test_texture_removal() throws {
    // given: a background that fades out when it's removed
    let view = ComposeView {
      VStack { BarBackground.make(edge: .bottom, hasShadow: false, scale: .mainScreen) }.transition(.opacity())
    }
    view.frame = CGRect(x: 0, y: 0, width: 320, height: 50)
    let window = RouterTestWindow(view: view)
    defer { window.close() }
    view.refresh(animated: false)
    let texture = try layers(of: view).first { $0.compositingFilter != nil }.unwrap()

    // when: the background is removed with animation
    view.setContent { Spacer() }
    view.refresh(animated: true)

    // then: the texture stays blended while it fades out, and the layer is back to normal afterwards
    expect(texture.compositingFilter) != nil
    expect(texture.compositingFilter).toEventually(beNil())
    expect(texture.opacity) == 1
  }

  func test_shadow_scale() throws {
    for scale in [DisplayScale(1), DisplayScale(2), DisplayScale(3)] {
      // given: a background with a shadow for a scale
      let view = makeView(hasShadow: true, scale: scale)

      // then: the shadow is in whole pixels of that scale
      let shadow = try layers(of: view).first { $0 is DropShadowLayer }.unwrap()
      #if canImport(UIKit)
      expect(shadow.shadowOffset) == CGSize(width: 0, height: scale.pixel)
      expect(shadow.shadowRadius) == 1 + scale.pixel
      #else
      expect(shadow.shadowOffset) == CGSize(width: 0, height: 1 + scale.halfPoint)
      expect(shadow.shadowRadius) == 1
      #endif
    }
  }

  func test_line_edge() throws {
    let halfPoint = DisplayScale.mainScreen.halfPoint
    for (edge, y, alpha) in [(BarBackground.Edge.bottom, 50 - halfPoint, 0.425), (.top, 0, 0.25)] {
      // given: a background with its line on an edge
      let view = makeView(edge: edge, hasShadow: false)

      // then: the line runs along that edge, fainter along a top edge
      let line = try layers(of: view).first { frame(of: $0, in: view).height == halfPoint }.unwrap()
      expect(frame(of: line, in: view)) == CGRect(x: 0, y: y, width: 320, height: halfPoint)
      expect(line.backgroundColor) == Color.blackBlue(alpha).cgColor
    }
  }

  func test_highlight() throws {
    let halfPoint = DisplayScale.mainScreen.halfPoint

    // given: backgrounds with their line on each edge
    let top = makeView(edge: .top, hasShadow: false)
    let bottom = makeView(edge: .bottom, hasShadow: false)

    // then: only a top edge has a highlight, just under its line
    let highlights = layers(of: top).filter { $0.backgroundColor == Color.white(alpha: 0.75).cgColor }
    let scale = DisplayScale.mainScreen.scale
    expect(highlights.map { frame(of: $0, in: top).rounded(scaleFactor: scale) }) == [
      CGRect(x: 0, y: halfPoint, width: 320, height: halfPoint).rounded(scaleFactor: scale),
    ]
    expect(layers(of: bottom).contains { $0.backgroundColor == Color.white(alpha: 0.75).cgColor }) == false
  }

  func test_shadowOpacity_edge() throws {
    #if canImport(UIKit)
    let bottomOpacity: Float = 0.333
    #else
    let bottomOpacity: Float = 0.25
    #endif
    for (edge, opacity) in [(BarBackground.Edge.bottom, bottomOpacity), (.top, 0.2)] {
      // given: a background with its shadow past an edge
      let view = makeView(edge: edge, hasShadow: true)

      // then: the shadow past a top edge is fainter
      let shadow = try layers(of: view).first { $0 is DropShadowLayer }.unwrap()
      expect(shadow.shadowOpacity) == opacity
    }
  }

  func test_shadow_edge() throws {
    // given: a background with its shadow past the top edge
    let scale = DisplayScale(2)
    let view = makeView(edge: .top, hasShadow: true, scale: scale)

    // then: the shadow falls up by the same amount that a navigation bar's shadow falls down
    let shadow = try layers(of: view).first { $0 is DropShadowLayer }.unwrap()
    #if canImport(UIKit)
    expect(shadow.shadowOffset) == CGSize(width: 0, height: -scale.pixel)
    #else
    expect(shadow.shadowOffset) == CGSize(width: 0, height: -(1 + scale.halfPoint))
    #endif
  }

  func test_gradient_edge() throws {
    let cases: [(BarBackground.Edge, [CGFloat], [CGFloat])] = [
      (.bottom, [0.96, 0.83, 0.86], [0, 0.95, 1]),
      (.top, [0.96, 0.83], [0, 0.95]),
    ]
    for (edge, colors, locations) in cases {
      // given: a background with its line on an edge
      let view = makeView(edge: edge, hasShadow: false)

      // then: the gradient gets lighter again only just above a bottom line
      let gradient = try (layers(of: view).first { $0 is CAGradientLayer } as? CAGradientLayer).unwrap()
      expect(gradient.colors as? [CGColor]) == colors.map { Color.whiteBlue($0).cgColor }
      expect(gradient.locations?.map { CGFloat($0.doubleValue) }) == locations
    }
  }

  // MARK: - Helpers

  /// The frame of a layer in a view, from the view's top-left corner.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - view: The view.
  /// - Returns: The frame.
  private func frame(of layer: CALayer, in view: ComposeView) -> CGRect {
    let frame = layer.superlayer.map { $0.convert(layer.frame, to: view.layer) } ?? layer.frame
    #if canImport(AppKit)
    // a view's layer on macOS has its origin at the bottom-left corner
    return CGRect(x: frame.minX, y: view.bounds.height - frame.maxY, width: frame.width, height: frame.height)
    #else
    return frame
    #endif
  }

  /// Makes a view that shows a background.
  ///
  /// - Parameters:
  ///   - edge: The edge that faces the page.
  ///   - hasShadow: Whether the bar has a shadow past that edge.
  ///   - scale: The scale of the display.
  /// - Returns: The view.
  private func makeView(edge: BarBackground.Edge = .bottom,
                        hasShadow: Bool,
                        scale: DisplayScale = .mainScreen) -> ComposeView
  {
    let view = ComposeView {
      BarBackground.make(edge: edge, hasShadow: hasShadow, scale: scale)
    }
    view.frame = CGRect(x: 0, y: 0, width: 320, height: 50)
    view.refresh(animated: false)
    return view
  }

  /// The layers that the view shows, wherever the platform puts them.
  ///
  /// - Parameter view: The view.
  /// - Returns: The layers.
  private func layers(of view: ComposeView) -> [CALayer] {
    /// The layers inside a layer that have no sublayers.
    ///
    /// - Parameter layer: The layer.
    /// - Returns: The layers, or the layer itself if it has no sublayers.
    func leaves(of layer: CALayer) -> [CALayer] {
      let sublayers = layer.sublayers ?? []
      return sublayers.isEmpty ? [layer] : sublayers.flatMap { leaves(of: $0) }
    }

    /// A view with all views inside it.
    ///
    /// - Parameter view: The view.
    /// - Returns: The views.
    func views(of view: View) -> [View] {
      [view] + view.subviews.flatMap { views(of: $0) }
    }

    let viewLayers = views(of: view).compactMap { $0.layer as CALayer? }
    let layers = viewLayers.flatMap { leaves(of: $0) }.filter { layer in !viewLayers.contains { $0 === layer } }
    var ids: Set<ObjectIdentifier> = []
    return layers.filter { ids.insert(ObjectIdentifier($0)).inserted }
  }
}
