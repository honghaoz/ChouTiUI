//
//  ListRowHighlightTests.swift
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

@testable import ChouTi
@testable import ComposeUI

import ChouTiTest

@testable import ChouTiUI

@MainActor
class ListRowHighlightTests: XCTestCase {

  func test_blue() throws {
    // given: the blue highlight
    let view = makeView(.blue)

    // then: it's a gradient from top to bottom, with white texts
    let layer = try view.highlightLayers.first.unwrap()
    expect(layer.bounds.size) == CGSize(width: 320, height: 48)
    expect(layer.startPoint.y) == 0
    expect(layer.endPoint.y) == 1
    expect(ListRowHighlight.blue.textColor) == .white
  }

  func test_color() {
    // given: a color
    let view = makeView(.color(.red))

    // then: it fills the row, and the texts keep their colors unless there is a text color
    expect(view.layers(withColor: .red).map(\.bounds.size)) == [CGSize(width: 320, height: 48)]
    expect(ListRowHighlight.color(.red).textColor) == nil
    expect(ListRowHighlight.color(.red, textColor: .green).textColor) == .green
  }

  func test_color_gradient() {
    // given: a gradient
    let gradient = LinearGradientColor(Color.hex("#058CF5"), Color.hex("#015DE6"))
    let view = makeView(.color(gradient))

    // then: it fills the row, and the texts keep their colors unless there is a text color
    expect(view.highlightLayers.map(\.bounds.size)) == [CGSize(width: 320, height: 48)]
    expect(ListRowHighlight.color(gradient).textColor) == nil
    expect(ListRowHighlight.color(gradient, textColor: .green).textColor) == .green
  }

  func test_content() {
    // given: custom content
    let highlight = ListRowHighlight {
      ColorNode(.red)
      ColorNode(.green)
    }
    let view = makeView(highlight)

    // then: it shows all of it, and the texts keep their colors
    expect(view.layers(withColor: .red).count) == 1
    expect(view.layers(withColor: .green).count) == 1
    expect(highlight.textColor) == nil
  }

  func test_off() {
    // then: it shows nothing, and the texts keep their colors
    expect(ListRowHighlight.off.content().nodes.isEmpty) == true
    expect(ListRowHighlight.off.textColor) == nil
  }

  // MARK: - Helpers

  /// Makes a view that shows a highlight, as large as a row.
  ///
  /// - Parameter highlight: The highlight.
  /// - Returns: The view.
  private func makeView(_ highlight: ListRowHighlight) -> ComposeView {
    let view = ComposeView { ZStack { highlight.content() } }
    view.frame = CGRect(x: 0, y: 0, width: 320, height: 48)
    view.refresh(animated: false)
    return view
  }
}
