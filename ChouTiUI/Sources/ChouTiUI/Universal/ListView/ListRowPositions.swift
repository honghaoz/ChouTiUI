//
//  ListRowPositions.swift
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

/// The positions of a list's rows, from top to bottom.
final class ListRowPositions {

  /// The y position of each row's top, and the last row's bottom.
  private let positions: [CGFloat]

  /// Initialize positions.
  ///
  /// - Parameter heights: The heights of the rows.
  init(heights: some Collection<CGFloat>) {
    var positions: [CGFloat] = [0]
    positions.reserveCapacity(heights.count + 1)
    var position: CGFloat = 0
    for height in heights {
      position += height
      positions.append(position)
    }
    self.positions = positions
  }

  /// The height of all rows.
  var height: CGFloat {
    positions[positions.count - 1]
  }

  /// Returns whether the rows of other positions are at the same places.
  func hasSamePositions(as other: ListRowPositions) -> Bool {
    positions == other.positions
  }

  /// Returns the y position of a row's top.
  ///
  /// - Parameter index: The row's index, or the number of rows for the last row's bottom.
  /// - Returns: The y position.
  func minY(ofRowAt index: Int) -> CGFloat {
    positions[index]
  }

  /// Returns the vertical range of a row.
  ///
  /// - Parameter index: The row's index.
  /// - Returns: The y positions of the row's top and bottom.
  func range(ofRowAt index: Int) -> (minY: CGFloat, maxY: CGFloat) {
    (positions[index], positions[index + 1])
  }

  /// Returns the rows that are at least partly in a vertical range.
  ///
  /// - Parameters:
  ///   - minY: The top of the range.
  ///   - maxY: The bottom of the range.
  /// - Returns: The indices of the rows.
  func rows(fromY minY: CGFloat, toY maxY: CGFloat) -> Range<Int> {
    let start = firstRow { positions[$0 + 1] > minY }
    let end = firstRow { positions[$0] >= maxY }
    return start ..< max(start, end)
  }

  /// Returns the index of the first row that matches, or the number of rows if none does.
  ///
  /// - Parameter isMatch: Whether the row at an index matches. If a row matches, all rows after it must match too.
  /// - Returns: The index.
  private func firstRow(where isMatch: (Int) -> Bool) -> Int {
    var low = 0
    var high = positions.count - 1
    while low < high {
      let middle = (low + high) / 2
      if isMatch(middle) {
        high = middle
      } else {
        low = middle + 1
      }
    }
    return low
  }
}
