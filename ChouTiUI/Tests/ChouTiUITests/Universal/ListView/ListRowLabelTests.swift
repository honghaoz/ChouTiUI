//
//  ListRowLabelTests.swift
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
class ListRowLabelTests: XCTestCase {

  func test_title() throws {
    // given: a label with only a title
    let frames = try layoutFrames(makeLabel())

    // then: the title takes the width between the paddings
    expect(frames.count) == 1
    expect(frames[0].minX) == 10
    expect(frames[0].maxX) == 310
  }

  func test_detail() throws {
    // given: a label with a detail text and no mark
    let frames = try layoutFrames(makeLabel(detail: "42"))

    // then: the detail text is at the end of the row, after the title
    expect(frames.count) == 2
    expect(frames[1].maxX) == 310
    expect(frames[0].maxX) == frames[1].minX - 10
  }

  func test_accessory() throws {
    for (accessory, mark) in [(ListRow.Accessory.arrow, ListRowMark.arrow), (.checkmark, .checkmark)] {
      // given: a label with a detail text and a mark
      let frames = try layoutFrames(makeLabel(detail: "42", accessory: accessory))

      // then: the mark is at the end of the row, in the middle, and the detail text is before it
      expect(frames.count) == 3
      expect(frames[2].size) == mark.size
      expect(frames[2].maxX) == 310
      expect(frames[2].midY) == ListStyle.rowContentHeight / 2
      expect(frames[1].maxX) == frames[2].minX - 10
    }
  }

  func test_subtitle() throws {
    // given: a label with a subtitle
    let frames = try layoutFrames(makeLabel(subtitle: "Subtitle"))

    // then: it's under the title, and both fit in the row
    expect(frames.count) == 2
    expect(frames[1].minX) == frames[0].minX
    expect(frames[1].minY) >= frames[0].maxY
    expect(frames[0].minY) >= 0
    expect(frames[1].maxY) <= ListStyle.rowContentHeight
  }

  func test_icon() throws {
    for (size, shownSize) in [
      (CGSize(width: 20, height: 30), CGSize(width: 20, height: 30)),
      (CGSize(width: 188, height: 94), CGSize(width: 94, height: 47)),
    ] {
      // given: a label with an icon
      let frames = try layoutFrames(makeLabel(icon: makeImage(size: size)))

      // then: the icon is before the title, and scaled down only if it's higher than the row
      expect(frames.count) == 2
      expect(frames[0].size) == shownSize
      expect(frames[0].minX) == 10
      expect(frames[1].minX) == frames[0].maxX + 10
    }
  }

  func test_highlightedColor() throws {
    for (accessory, ownColor) in [(ListRow.Accessory.arrow, Color(white: 0.5, alpha: 1)), (.checkmark, .hex("#385487"))] {
      for highlightedColor in [nil, Color.red] {
        // given: a label with all texts and a mark
        let view = makeView { self.makeLabel(subtitle: "Subtitle", detail: "42", accessory: accessory).makeNode(highlightedColor: highlightedColor) }

        // then: the color replaces the colors of the texts and the mark
        expect(view.textColors) == (highlightedColor.map { [$0, $0, $0] } ?? [.black, Color(white: 0.5, alpha: 1), .hex("#385487")])
        expect(try view.markLayers.first.unwrap().fillColor) == (highlightedColor ?? ownColor).cgColor
      }
    }
  }

  func test_highlightedColor_fades() throws {
    // given: a highlighted label in a window
    var highlightedColor: Color? = .white
    let view = makeView {
      self.makeLabel(accessory: .checkmark).makeNode(highlightedColor: highlightedColor)
        .animation(.linear(duration: 10))
    }
    let window = RouterTestWindow(view: view)
    defer { window.close() }
    let mark = try view.markLayers.first.unwrap()
    CATransaction.flush()

    // when: the highlight ends in an animated refresh
    highlightedColor = nil
    view.refresh()

    // then: the mark fades from white to its own color
    let animation = try (mark.animation(forKey: "fillColor") as? CABasicAnimation).unwrap()
    expect(try animation.fromValue.unwrap() as! CGColor) == Color.white.cgColor // swiftlint:disable:this force_cast
    expect(mark.fillColor) == Color.hex("#385487").cgColor

    // when: it refreshes without a change
    view.refresh(animated: false)

    // then: the fade goes on
    expect(mark.animation(forKey: "fillColor") == nil) == false

    // when: the label is highlighted again without an animation
    highlightedColor = .white
    view.refresh(animated: false)

    // then: the mark is white at once
    expect(mark.animation(forKey: "fillColor") == nil) == true
    expect(mark.fillColor) == Color.white.cgColor
  }

  // MARK: - Helpers

  private func makeLabel(icon: Image? = nil, subtitle: String? = nil, detail: String? = nil, accessory: ListRow.Accessory = .none) -> ListRowLabel {
    ListRowLabel(icon: icon, title: "Title", subtitle: subtitle, detail: detail, accessory: accessory)
  }

  private func makeImage(size: CGSize) -> Image {
    #if canImport(AppKit)
    return NSImage(size: size)
    #endif
    #if canImport(UIKit)
    return UIGraphicsImageRenderer(size: size).image { _ in }
    #endif
  }

  /// Makes a view that shows a label's node, as wide as a phone, and renders it.
  ///
  /// - Parameter node: The block that makes the node.
  /// - Returns: The view.
  private func makeView(_ node: @escaping () -> some ComposeNode) -> ComposeView {
    let view = ComposeView { node() }
    view.frame = CGRect(x: 0, y: 0, width: 320, height: ListStyle.rowHeight)
    view.refresh(animated: false)
    return view
  }

  /// Lays out a label in a row as wide as a phone.
  ///
  /// - Parameter label: The label.
  /// - Returns: The frames of the label's parts, in order.
  private func layoutFrames(_ label: ListRowLabel) throws -> [CGRect] {
    let size = CGSize(width: 320, height: ListStyle.rowHeight)
    var node = label.makeNode(highlightedColor: nil)
    _ = node.layout(containerSize: size, context: ComposeNodeLayoutContext(scaleFactor: 2))
    expect(node.size) == size
    return node.renderableItems(in: CGRect(origin: .zero, size: size)).map(\.frame)
  }
}
