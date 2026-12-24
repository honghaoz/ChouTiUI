//
//  ListRowTextsNodeTests.swift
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

import CoreGraphics

import ComposeUI

import ChouTiTest

@testable import ChouTiUI

@MainActor
class ListRowTextsNodeTests: XCTestCase {

  func test_fits() {
    // given: texts that fit side by side
    let titleWidth = width(of: "Title")
    let detailWidth = width(of: "Detail")

    for width in [300, titleWidth + 10 + detailWidth] {
      // when: lay them out
      let frames = layoutFrames(titles: ["Title"], detail: "Detail", width: width)

      // then: the detail text has its full width at the end, and the title has the rest
      expect(frames.count) == 2
      expect(frames[0].minX) == 0
      expect(frames[0].maxX) == width - 10 - detailWidth
      expect(frames[1].minX) == width - detailWidth
      expect(frames[1].maxX) == width
    }
  }

  func test_noDetail() {
    // given: no detail text
    let frames = layoutFrames(titles: ["Title", "Subtitle"], detail: nil, width: 300)

    // then: the titles fill the width, one under the other
    expect(frames.map(\.minX)) == [0, 0]
    expect(frames.map(\.maxX)) == [300, 300]
    expect(frames[1].minY) == frames[0].maxY
  }

  func test_longDetail() {
    // given: a detail text that is too long
    let detail = String(repeating: "detail ", count: 20)

    // then: the wider title keeps its full width, and the detail text has the rest
    for titles in [["Title"], ["T", "Title"]] {
      let frames = layoutFrames(titles: titles, detail: detail, width: 300)
      expect(frames.first?.maxX) == width(of: "Title")
      expect(frames.last?.minX) == width(of: "Title") + 10
      expect(frames.last?.maxX) == 300
    }
  }

  func test_longTexts() {
    // given: texts that are both too long
    let text = String(repeating: "text ", count: 20)
    let frames = layoutFrames(titles: [text], detail: text, width: 300)

    // then: each has half of the width
    expect(frames.map(\.minX)) == [0, 155]
    expect(frames.map(\.maxX)) == [145, 300]
  }

  func test_longTitle() {
    // given: a long title and a detail text shorter than half of the width
    let frames = layoutFrames(titles: [String(repeating: "title ", count: 20)], detail: "Detail", width: 300)

    // then: the detail text keeps its full width
    expect(frames[1].width) == width(of: "Detail")
    expect(frames[0].maxX) == frames[1].minX - 10
  }

  // MARK: - Helpers

  private func width(of text: String) -> CGFloat {
    var label = LabelNode(text)
    _ = label.layout(containerSize: CGSize(width: 1000, height: 47), context: ComposeNodeLayoutContext(scaleFactor: 2))
    return label.size.width
  }

  private func layoutFrames(titles: [String], detail: String?, width: CGFloat) -> [CGRect] {
    var node = ListRowTextsNode(titles: titles.map { LabelNode($0) }, detail: detail.map { LabelNode($0) }, spacing: 10)
    _ = node.layout(containerSize: CGSize(width: width, height: 47), context: ComposeNodeLayoutContext(scaleFactor: 2))
    return node.renderableItems(in: CGRect(x: -1000, y: 0, width: 3000, height: 47)).map(\.frame)
  }
}
