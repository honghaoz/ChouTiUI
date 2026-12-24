//
//  ListRowsLayout.swift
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

#if canImport(UIKit)
import UIKit
#endif
import CoreGraphics

import ComposeUI

/// The positions of a list's rows, from top to bottom.
///
/// The rows are measured once, not in each refresh, so the cost of a tap doesn't grow with the number of rows.
final class ListRowsLayout {

  let rows: [ListRow]

  /// The y position of each row's top, and the last row's bottom.
  private var positions: [CGFloat] = [0]

  /// What the rows were measured for, or `nil` before that.
  private var measuredEnvironment: Environment?

  init(rows: [ListRow]) {
    self.rows = rows
  }

  /// The height of all rows.
  var height: CGFloat {
    positions[positions.count - 1]
  }

  /// Measures the rows if they aren't measured for the width and the context's text settings.
  ///
  /// - Parameters:
  ///   - width: The width of the rows.
  ///   - context: The layout context.
  func measureIfNeeded(width: CGFloat, context: ComposeNodeLayoutContext) {
    let environment = Environment(width: width, context: context)
    guard environment != measuredEnvironment else {
      return
    }
    measuredEnvironment = environment

    positions = [0]
    positions.reserveCapacity(rows.count + 1)
    var position: CGFloat = 0
    for row in rows {
      position += row.height(width: width, context: context)
      positions.append(position)
    }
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

  /// What the heights of the rows depend on.
  private struct Environment: Equatable {

    let width: CGFloat
    let scaleFactor: CGFloat
    #if canImport(UIKit)
    let contentSizeCategory: UIContentSizeCategory
    let legibilityWeight: UILegibilityWeight
    #endif

    init(width: CGFloat, context: ComposeNodeLayoutContext) {
      self.width = width
      scaleFactor = context.scaleFactor
      #if canImport(UIKit)
      contentSizeCategory = context.contentSizeCategory
      legibilityWeight = context.legibilityWeight
      #endif
    }
  }
}
