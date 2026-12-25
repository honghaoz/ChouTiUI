//
//  ListRowsChange.swift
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

/// The difference between the rows that a list showed and the ones that it shows next.
///
/// Rows are matched by their ids. The place below the last row counts as a row too, at the index after the last row's.
struct ListRowsChange {

  /// The rows of a list at one time.
  struct Rows {

    let ids: ListRowIds
    let positions: ListRowPositions
  }

  let oldRows: Rows
  let newRows: Rows

  /// Whether the rows are the same, and only their positions changed, such as for a new width.
  var hasSameRows: Bool {
    oldRows.ids === newRows.ids
  }

  /// Whether the change adds, removes or moves a row, or changes a row's height.
  var movesRows: Bool {
    !oldRows.ids.hasSameIds(as: newRows.ids) || !oldRows.positions.hasSamePositions(as: newRows.positions)
  }

  /// Returns where a row was before the change.
  ///
  /// - Parameter index: The row's index after the change.
  /// - Returns: The index before the change, or `nil` for an added row.
  func oldIndex(ofNewRowAt index: Int) -> Int? {
    Self.index(ofRowAt: index, in: newRows.ids, movedTo: oldRows.ids)
  }

  /// Returns where a row is after the change.
  ///
  /// - Parameter index: The row's index before the change.
  /// - Returns: The index after the change, or `nil` for a removed row.
  func newIndex(ofOldRowAt index: Int) -> Int? {
    Self.index(ofRowAt: index, in: oldRows.ids, movedTo: newRows.ids)
  }

  /// Returns whether the change adds a row.
  ///
  /// - Parameter id: The id of a row in the list after the change.
  /// - Returns: Whether the row wasn't in the list before.
  func isAdded(_ id: String) -> Bool {
    !hasSameRows && oldRows.ids.index(of: id) == nil
  }

  /// Returns whether the change removes a row.
  ///
  /// - Parameter id: The id of a row in the list before the change.
  /// - Returns: Whether the row isn't in the list anymore.
  func isRemoved(_ id: String) -> Bool {
    !hasSameRows && newRows.ids.index(of: id) == nil
  }

  private static func index(ofRowAt index: Int, in ids: ListRowIds, movedTo otherIds: ListRowIds) -> Int? {
    if ids === otherIds {
      return index
    } else if index == ids.count {
      return otherIds.count
    } else {
      return otherIds.index(of: ids[index])
    }
  }
}
