//
//  BarShadowNodeTests.swift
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
class BarShadowNodeTests: XCTestCase {

  func test_render() throws {
    // given: a view that shows a bar shadow past an edge
    for edge in [BarEdge.bottom, .top] {
      let view = ComposeView {
        BarShadowNode(edge: edge)
      }
      view.frame = CGRect(x: 0, y: 0, width: 320, height: 44)

      // when: the view renders
      view.refresh(animated: false)

      // then: a bar shadow layer at the bar's frame draws the edge's shadow
      let layer = try shadowLayer(in: view).unwrap()
      let expected = BarShadowLayer()
      expected.frame = layer.frame
      expected.contentsScale = view.contentScaleFactor
      expected.update(edge: edge)
      expect(layer.frame) == CGRect(x: 0, y: 0, width: 320, height: 44)
      expect(layer.contentsScale) == view.contentScaleFactor
      expect(layer.shadowOpacity) == expected.shadowOpacity
      expect(layer.shadowOffset) == expected.shadowOffset
      expect(layer.shadowRadius) == expected.shadowRadius
      expect(layer.shadowPath) == expected.shadowPath
    }
  }

  #if !os(visionOS)
  func test_displayScale() throws {
    guard #available(iOS 17.0, tvOS 17.0, *) else {
      throw XCTSkip("needs trait overrides")
    }
    // given: a view that shows a bar shadow, in a window
    let view = ComposeView {
      BarShadowNode(edge: .bottom)
    }
    view.frame = CGRect(x: 0, y: 0, width: 320, height: 44)
    let window = DisplayScaleTestWindow(view: view)
    defer { window.close() }

    for scale in [1, 3, 2] as [CGFloat] {
      // when: the window is on a display with a scale
      window.displayScale = scale

      // then: the shadow is in whole pixels of that display
      expect(try self.shadowLayer(in: view)?.contentsScale).toEventually(beEqual(to: scale))
      let layer = try shadowLayer(in: view).unwrap()
      let expected = BarShadowLayer()
      expected.frame = layer.frame
      expected.contentsScale = scale
      expected.update(edge: .bottom)
      expect(layer.shadowOffset) == expected.shadowOffset
      expect(layer.shadowRadius) == expected.shadowRadius
    }
  }
  #endif

  func test_resize() throws {
    // given: a view that shows a bar shadow
    let view = ComposeView {
      BarShadowNode(edge: .bottom)
    }
    view.frame = CGRect(x: 0, y: 0, width: 320, height: 44)
    view.refresh(animated: false)
    let layer = try shadowLayer(in: view).unwrap()

    // when: the view gets wider
    view.frame = CGRect(x: 0, y: 0, width: 480, height: 44)
    view.layoutIfNeeded()

    // then: the shadow follows the bar's new width
    expect(layer.frame.width) == 480
    expect(try layer.shadowPath.unwrap().boundingBoxOfPath.width) == 480 + 2 * (layer.shadowRadius + 2)
  }

  func test_inPage() throws {
    // given: a page that draws its navigation bar's shadow under a sheet
    let view = ComposeView {
      ZStack {
        ColorNode(.white)
        BarShadowNode(edge: .bottom)
          .frame(width: .flexible, height: .fixed(NavigationBar.defaultHeight))
          .frame(width: .flexible, height: .flexible, alignment: .top)
        ColorNode(.red)
      }
    }
    view.frame = CGRect(x: 0, y: 0, width: 320, height: 480)

    // when: the page renders
    view.refresh(animated: false)

    // then: the shadow is at the bar's frame over the page's top, and the sheet is over it
    let layer = try shadowLayer(in: view).unwrap()
    expect(layer.frame) == CGRect(x: 0, y: 0, width: 320, height: NavigationBar.defaultHeight)
    let layers = allLayers(in: view)
    let shadowIndex = try layers.firstIndex(where: { $0 === layer }).unwrap()
    let sheetIndex = try layers.firstIndex(where: { $0.backgroundColor == Color.red.cgColor }).unwrap()
    expect(sheetIndex) > shadowIndex
  }

  func test_id() {
    // given: a node
    var node = BarShadowNode(edge: .bottom)

    // then: it has a layer node's id
    expect(node.id) == LayerNode<BarShadowLayer>().id

    // when: give it another id
    node.id = .custom("shadow")

    // then: it has that id
    expect(node.id) == .custom("shadow")
  }

  // MARK: - Helpers

  /// The bar shadow layer in a view.
  ///
  /// - Parameter view: The view.
  /// - Returns: The layer.
  private func shadowLayer(in view: ComposeView) -> BarShadowLayer? {
    allLayers(in: view).compactMap { $0 as? BarShadowLayer }.first
  }

  /// The layers in a view, from the back to the front.
  ///
  /// - Parameter view: The view.
  /// - Returns: The layers.
  private func allLayers(in view: ComposeView) -> [CALayer] {
    func layers(in layer: CALayer) -> [CALayer] {
      [layer] + (layer.sublayers ?? []).flatMap { layers(in: $0) }
    }
    func views(of view: View) -> [View] {
      [view] + view.subviews.flatMap { views(of: $0) }
    }
    return views(of: view).compactMap { $0.layer as CALayer? }.flatMap { layers(in: $0) }
  }
}
