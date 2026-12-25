//
//  ListEmptyRowsNodeTests.swift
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
class ListEmptyRowsNodeTests: XCTestCase {

  func test_separators() {
    // given: space for two rows and a part of a third one
    let node = makeNode(height: 120)

    // then: each whole row has a separator at its bottom
    expect(node.renderableItems(in: CGRect(x: 0, y: 0, width: 320, height: 120)).map(\.frame)) == [
      CGRect(x: 0, y: 47, width: 320, height: 1),
      CGRect(x: 0, y: 95, width: 320, height: 1),
    ]
  }

  func test_separators_noSpace() {
    // given: a list without space below its rows
    let node = makeNode(height: 0)

    // then: there are no separators
    expect(node.renderableItems(in: CGRect(x: 0, y: 0, width: 320, height: 120)).isEmpty) == true
  }

  func test_separators_visible() {
    // given: space for many rows
    let node = makeNode(height: 440)

    // when: only a part of it is visible
    let items = node.renderableItems(in: CGRect(x: 0, y: 100, width: 320, height: 100))

    // then: only the separators in that part are made
    expect(items.map(\.frame.minY)) == [143, 191]
  }

  func test_separators_partlyVisible() {
    // given: space for many rows
    let node = makeNode(height: 440)

    // then: a separator is made as soon as a part of it is visible
    for (maxY, expected) in [(95, [47]), (95.5, [47, 95]), (96, [47, 95])] as [(CGFloat, [CGFloat])] {
      expect(node.renderableItems(in: CGRect(x: 0, y: 0, width: 320, height: maxY)).map(\.frame.minY)) == expected
    }
  }

  func test_separators_sliding() {
    // given: space for two rows, where four were visible before a change
    let animator = ListChangeAnimator()
    let node = makeNode(height: 96, changeAnimator: animator)
    func makeRows(_ ids: [String]) -> ListRowsChange.Rows {
      ListRowsChange.Rows(ids: ListRowIds(ids), positions: ListRowPositions(heights: ids.map { _ in 48 }))
    }
    animator.updateVisibleRows(0 ..< 0, emptyRows: 0 ..< 4)
    animator.show(ListRowsChange(oldRows: makeRows([]), newRows: makeRows(["a", "b"])), offsetChange: 0, isAnimated: true)
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 2)

    // then: all four slide out
    expect(node.renderableItems(in: CGRect(x: 0, y: 0, width: 320, height: 96)).map(\.frame.minY)) == [47, 95, 143, 191]
  }

  func test_rows() {
    for (minY, maxY, height, expected) in [
      (0, 96, 440, 0 ..< 2),
      (0, 94, 440, 0 ..< 1),
      (100, 200, 440, 2 ..< 4),
      (-300, 48, 440, 0 ..< 1),
      (400, 900, 440, 8 ..< 9),
      // then: none is above the last row's bottom, below the space, or in a space that is too low
      (-300, 0, 440, 0 ..< 0),
      (440, 900, 440, 0 ..< 0),
      (0, 100, 0, 0 ..< 0),
      (0, 100, 40, 0 ..< 0),
    ] as [(CGFloat, CGFloat, CGFloat, Range<Int>)] {
      expect(ListEmptyRowsNode.rows(fromY: minY, toY: maxY, height: height)) == expected
    }
  }

  // MARK: - Helpers

  private func makeNode(height: CGFloat, changeAnimator: ListChangeAnimator = ListChangeAnimator()) -> ListEmptyRowsNode {
    var node = ListEmptyRowsNode(rowCount: 0, changeAnimator: changeAnimator)
    _ = node.layout(containerSize: CGSize(width: 320, height: height), context: ComposeNodeLayoutContext(scaleFactor: 2))
    return node
  }
}
