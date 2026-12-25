//
//  ListRowsChangeTests.swift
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

import ChouTiTest

@testable import ChouTiUI

class ListRowsChangeTests: XCTestCase {

  func test_changedRows() {
    // given: a change that removes "b", adds "x" and moves "d"
    let change = ListRowsChange(oldRows: makeRows(["a", "b", "c", "d"]), newRows: makeRows(["d", "a", "x", "c"]))

    // then: the rows are different
    expect(change.hasSameRows) == false
    expect(["a", "b", "x"].map(change.isAdded)) == [false, false, true]
    expect(["a", "b", "x"].map(change.isRemoved)) == [false, true, false]

    // then: a row is found by its id on both sides, and the place below the last row is too
    expect((0 ... 4).map(change.newIndex(ofOldRowAt:))) == [1, nil, 3, 0, 4]
    expect((0 ... 4).map(change.oldIndex(ofNewRowAt:))) == [3, 0, nil, 2, 4]
  }

  func test_changedRows_count() {
    // given: a change to fewer rows
    let change = ListRowsChange(oldRows: makeRows(["a", "b", "c"]), newRows: makeRows(["c"]))

    // then: the place below the last row moves up
    expect(change.newIndex(ofOldRowAt: 3)) == 1
    expect(change.oldIndex(ofNewRowAt: 1)) == 3
  }

  func test_sameRows() {
    // given: the same rows with other positions
    let rows = makeRows(["a", "b"])
    let change = ListRowsChange(
      oldRows: rows,
      newRows: ListRowsChange.Rows(ids: rows.ids, positions: ListRowPositions(heights: [60, 60]))
    )

    // then: no row is added, removed or moved
    expect(change.hasSameRows) == true
    expect(change.isAdded("a")) == false
    expect(change.isRemoved("a")) == false
    expect((0 ... 2).map(change.newIndex(ofOldRowAt:))) == [0, 1, 2]
    expect((0 ... 2).map(change.oldIndex(ofNewRowAt:))) == [0, 1, 2]
  }

  func test_movesRows() {
    // then: only the same ids at the same places move nothing
    let rows = makeRows(["a", "b"])
    expect(ListRowsChange(oldRows: rows, newRows: makeRows(["a", "b"])).movesRows) == false
    expect(ListRowsChange(oldRows: rows, newRows: makeRows(["b", "a"])).movesRows) == true
    expect(ListRowsChange(oldRows: rows, newRows: makeRows(["a"])).movesRows) == true
    let tallRows = ListRowsChange.Rows(ids: ListRowIds(["a", "b"]), positions: ListRowPositions(heights: [48, 60]))
    expect(ListRowsChange(oldRows: rows, newRows: tallRows).movesRows) == true
  }

  // MARK: - Helpers

  private func makeRows(_ ids: [String]) -> ListRowsChange.Rows {
    ListRowsChange.Rows(ids: ListRowIds(ids), positions: ListRowPositions(heights: ids.map { _ in 48 }))
  }
}
