//
//  ListRowsNodeTests.swift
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

import Foundation

import ComposeUI

import ChouTiTest

@testable import ChouTiUI

@MainActor
class ListRowsNodeTests: XCTestCase {

  func test_noRows() {
    // given: a node without rows
    let node = makeNode([])

    // then: it's as wide as its container, and shows nothing
    expect(node.size) == CGSize(width: 320, height: 0)
    expect(node.renderableItems(in: CGRect(x: 0, y: 0, width: 320, height: 480)).isEmpty) == true
  }

  func test_visibleRows() {
    // given: a node with many rows
    var madeRows: [String] = []
    let node = makeNode((0 ..< 1000).map { ListRow(id: "\($0)", title: "\($0)") }, onMakeRow: { madeRows.append($0) })

    // then: its size covers all rows, and none is made yet
    expect(node.size) == CGSize(width: 320, height: 48000)
    expect(madeRows) == []

    // when: a part of it shows
    let items = node.renderableItems(in: CGRect(x: 0, y: 4800, width: 320, height: 96))

    // then: only its rows are made, at their positions
    expect(madeRows) == ["100", "101"]
    expect(items.map(\.frame.minY)) == [4800, 4848]

    // when: it scrolls by a row
    _ = node.renderableItems(in: CGRect(x: 0, y: 4848, width: 320, height: 96))

    // then: only the new row is made
    expect(madeRows) == ["100", "101", "102"]
  }

  func test_ids() {
    // given: the same rows in another order
    let rows = ["a", "b"].map { ListRow(id: $0, title: $0) }
    let bounds = CGRect(x: 0, y: 0, width: 320, height: 96)

    // then: the items of a row have the same ids at each position
    let ids = makeNode(rows).renderableItems(in: bounds).map(\.id)
    let reversedIds = makeNode(rows.reversed()).renderableItems(in: bounds).map(\.id)
    expect(Set(ids).count) == 2
    expect(ids) == reversedIds.reversed()
  }

  func test_layoutChanges() {
    // given: a node that shows a custom row whose height follows its width
    var madeRows: [String] = []
    let row = ListRow(id: "a") { _ in
      LabelNode("A text that takes more lines in a narrow row").numberOfLines(0).fixedSize(width: false, height: true)
    }
    var node = makeNode([row], onMakeRow: { madeRows.append($0) })
    let bounds = CGRect(x: 0, y: 0, width: 1000, height: 1000)
    _ = node.renderableItems(in: bounds)
    expect(madeRows) == ["a"]

    // when: it's laid out again in the same way
    _ = node.layout(containerSize: CGSize(width: 320, height: 200), context: ComposeNodeLayoutContext(scaleFactor: 2))
    _ = node.renderableItems(in: bounds)

    // then: the row stays
    expect(madeRows) == ["a"]

    // when: the width changes, and then the scale
    for (width, scaleFactor) in [(60, 2), (60, 3)] as [(CGFloat, CGFloat)] {
      madeRows = []
      _ = node.layout(containerSize: CGSize(width: width, height: 480), context: ComposeNodeLayoutContext(scaleFactor: scaleFactor))

      // then: the row is made for it, in its new size
      expect(node.renderableItems(in: bounds).map(\.frame)) == [CGRect(origin: .zero, size: node.size)]
      expect(node.size.width) == width
      expect(node.size.height) > 48
      expect(madeRows) == ["a"]
    }
  }

  func test_scroll_releasesFarRows() {
    // given: a long list
    var madeCount = 0
    let aliveObjects = NSHashTable<NSObject>.weakObjects()
    var node = ListRowsNode(rowsLayout: ListRowsLayout(rows: (0 ..< 2000).map { ListRow(id: "\($0)", title: "\($0)") })) { row, _ in
      madeCount += 1
      let object = NSObject()
      aliveObjects.add(object)
      return ColorNode(.red).onUpdate { _, _ in _ = object }
    }
    _ = node.layout(containerSize: CGSize(width: 320, height: 480), context: ComposeNodeLayoutContext(scaleFactor: 2))

    // when: it scrolls to its end
    for y in stride(from: 0, to: node.size.height, by: 480) {
      autoreleasepool {
        _ = node.renderableItems(in: CGRect(x: 0, y: y, width: 320, height: 480))
      }
    }

    // then: each row is made once, and only the last ones are kept
    expect(madeCount) == 2000
    expect(aliveObjects.allObjects.count) <= 300

    // when: it scrolls back a little
    _ = node.renderableItems(in: CGRect(x: 0, y: node.size.height - 960, width: 320, height: 480))

    // then: no row is made again
    expect(madeCount) == 2000
  }

  // MARK: - Helpers

  /// Makes a node that shows a color for each row, and lays it out.
  private func makeNode(_ rows: [ListRow], onMakeRow: @escaping (String) -> Void = { _ in }) -> ListRowsNode {
    var node = ListRowsNode(rowsLayout: ListRowsLayout(rows: rows)) { row, height in
      onMakeRow(row.id)
      return ColorNode(.red).frame(width: .flexible, height: height).fixedId("row-\(row.id)")
    }
    _ = node.layout(containerSize: CGSize(width: 320, height: 480), context: ComposeNodeLayoutContext(scaleFactor: 2))
    return node
  }
}
