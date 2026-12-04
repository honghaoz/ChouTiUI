//
//  NavigationBarBackgroundTests.swift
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
class NavigationBarBackgroundTests: XCTestCase {

  func test_plain() {
    // given: a background without a highlight and a shadow
    let view = makeView(cornerRadius: 0, hasShadow: false)

    // then: it has a gradient
    expect(layers(of: view).contains { $0 is CAGradientLayer }) == true
  }

  func test_shadow() {
    // given: a background with a shadow
    let view = makeView(cornerRadius: 0, hasShadow: true)

    // then: it has one more layer than a plain one
    expect(layers(of: view).count) == layers(of: makeView(cornerRadius: 0, hasShadow: false)).count + 1
  }

  func test_highlight() {
    // given: a background with a highlight along the top edge
    let view = makeView(cornerRadius: 12, hasShadow: false)

    // then: it has one more layer than a plain one
    expect(layers(of: view).count) == layers(of: makeView(cornerRadius: 0, hasShadow: false)).count + 1
  }

  func test_texture() throws {
    // given: a background
    let view = makeView(cornerRadius: 0, hasShadow: false)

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
      VStack { NavigationBarBackground.make(cornerRadius: 0, hasShadow: false, scale: .mainScreen) }.transition(.opacity())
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
      let view = makeView(cornerRadius: 0, hasShadow: true, scale: scale)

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

  // MARK: - Helpers

  /// Makes a view that shows a background.
  ///
  /// - Parameters:
  ///   - cornerRadius: The radius of the top corners.
  ///   - hasShadow: Whether the bar has a shadow below it.
  ///   - scale: The scale of the display.
  /// - Returns: The view.
  private func makeView(cornerRadius: CGFloat,
                        hasShadow: Bool,
                        scale: DisplayScale = .mainScreen) -> ComposeView
  {
    let view = ComposeView {
      NavigationBarBackground.make(cornerRadius: cornerRadius, hasShadow: hasShadow, scale: scale)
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
