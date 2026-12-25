//
//  ListScrollPositionTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

import ChouTiTest

@testable import ChouTiUI

class ListScrollPositionTests: XCTestCase {

  /// Ten rows, 100 points high each.
  private let rows = (0 ..< 10).map { "\($0)" }

  func test_scrolled() {
    // given: a list scrolled into its third row
    for (ids, expected) in [
      // then: a change above that row moves the offset by as much
      (["x"] + rows, 350),
      (["x", "y"] + rows, 450),
      (Array(rows[0 ... 1]) + ["x"] + Array(rows[2...]), 350),
      (Array(rows[1...]), 150),
      (["1", "0"] + Array(rows[2...]), 250),
      // then: a change at that row or below it doesn't
      (Array(rows[0 ... 2]) + ["x"] + Array(rows[3...]), 250),
      (rows + ["x"], 250),
      (Array(rows[0 ... 7]), 250),
      // then: if that row is removed, the next one that stays keeps its place
      (Array(rows[0 ... 1]) + Array(rows[3...]), 150),
      (Array(rows[0 ... 1]) + Array(rows[4...]), 50),
      (["x", "y", "z", "0", "1"] + Array(rows[4...]), 350),
      // then: if that row moves, the list follows it
      (["2"] + Array(rows[0 ... 1]) + Array(rows[3...]), 50),
      // then: if no row stays, the offset does
      ((10 ..< 20).map { "\($0)" }, 250),
    ] as [([String], CGFloat)] {
      expect(self.offset(from: 250, to: ids), "\(ids)") == expected
    }
  }

  func test_scrolled_heights() {
    // given: a list scrolled to its third row

    // then: a row above that gets higher moves the offset by as much, and one that gets lower does too
    expect(self.offset(from: 200, to: rows, heights: [160] + Array(repeating: 100, count: 9))) == 260
    expect(self.offset(from: 200, to: rows, heights: [48] + Array(repeating: 100, count: 9))) == 148

    // then: the first visible row's own height doesn't
    expect(self.offset(from: 200, to: rows, heights: [100, 100, 160] + Array(repeating: 100, count: 7))) == 200
  }

  func test_top() {
    for topInset in [0, 50] as [CGFloat] {
      // then: a list at its top, or pulled down past it, stays there
      expect(self.offset(from: -topInset, to: ["x"] + rows, topInset: topInset)) == -topInset
      expect(self.offset(from: -topInset - 80, to: ["x"] + rows, topInset: topInset)) == -topInset - 80
      expect(self.offset(from: -topInset - 80, to: ["x"], topInset: topInset)) == -topInset - 80

      // then: one that is scrolled a little keeps its first row in place
      expect(self.offset(from: -topInset + 1, to: ["x"] + rows, topInset: topInset)) == -topInset + 101
    }
  }

  func test_topInset() {
    // given: a list whose first two rows are above a bar's bottom, and the first one is also above the view
    // then: a row that the bar covers isn't the one that keeps its place
    expect(self.offset(from: 150, to: ["0", "1", "x"] + Array(rows[2...]), topInset: 50)) == 250
    expect(self.offset(from: 149, to: ["0", "1", "x"] + Array(rows[2...]), topInset: 50)) == 149
  }

  func test_end() {
    // given: a list at its end, at 600

    // then: it stays at its end as rows above the visible ones change
    expect(self.offset(from: 600, to: ["x"] + rows)) == 700
    expect(self.offset(from: 600, to: Array(rows[1...]))) == 500

    // then: rows after the last one are below the visible area
    expect(self.offset(from: 600, to: rows + ["x"])) == 600

    // then: if it gets too short for the offset, it stops at its new end
    expect(self.offset(from: 600, to: Array(rows[0 ... 8]))) == 500
    expect(self.offset(from: 600, to: Array(rows[0 ... 6]) + ["8", "9"])) == 500
    expect(self.offset(from: 600, to: ["x"])) == 0
    expect(self.offset(from: 600, to: [])) == 0
    expect(self.offset(from: 600, to: [], topInset: 50)) == -50
  }

  func test_pulledPastEnd() {
    // given: a list pulled up past its end by 40

    // then: it stays pulled as far
    expect(self.offset(from: 640, to: ["x"] + rows)) == 740
    expect(self.offset(from: 640, to: Array(rows[0 ... 8]))) == 540
    expect(self.offset(from: 640, to: Array(rows[1...]))) == 540
  }

  // MARK: - Helpers

  /// Returns the offset after the rows of a list that is 400 points high change.
  private func offset(from offset: CGFloat, to ids: [String], heights: [CGFloat]? = nil, topInset: CGFloat = 0) -> CGFloat {
    func makeRows(_ ids: [String], _ heights: [CGFloat]?) -> ListRowsChange.Rows {
      ListRowsChange.Rows(ids: ListRowIds(ids), positions: ListRowPositions(heights: heights ?? ids.map { _ in 100 }))
    }
    func range(_ rows: ListRowsChange.Rows) -> ClosedRange<CGFloat> {
      -topInset ... max(-topInset, rows.positions.height - 400)
    }
    let oldRows = makeRows(rows, nil)
    let newRows = makeRows(ids, heights)
    return ListScrollPosition.contentOffset(
      from: offset,
      oldRange: range(oldRows),
      newRange: range(newRows),
      change: ListRowsChange(oldRows: oldRows, newRows: newRows)
    )
  }
}
