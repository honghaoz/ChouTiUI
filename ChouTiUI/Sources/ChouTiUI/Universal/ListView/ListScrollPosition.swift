//
//  ListScrollPosition.swift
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

/// The rule that keeps the visible rows in place when a list's rows change.
enum ListScrollPosition {

  /// Returns the content offset that keeps the first visible row where it is on the screen.
  ///
  /// If the change removes that row, the next one that stays is kept in place. A list at its top stays there, so that a
  /// new first row shows, and a list that gets too short stops at its end.
  ///
  /// - Parameters:
  ///   - offset: The content offset before the change.
  ///   - oldRange: The offsets that the list rested between before the change.
  ///   - newRange: The offsets that the list rests between after the change.
  ///   - change: The change.
  /// - Returns: The content offset after the change.
  static func contentOffset(from offset: CGFloat,
                            oldRange: ClosedRange<CGFloat>,
                            newRange: ClosedRange<CGFloat>,
                            change: ListRowsChange) -> CGFloat
  {
    guard offset > oldRange.lowerBound else {
      return offset
    }

    var newOffset = offset
    // the content starts below the top inset at the lowest offset, so the rows above this position are covered by a bar
    let visibleMinY = offset - oldRange.lowerBound
    let visibleRows = change.oldRows.positions.rows(fromY: visibleMinY, toY: .infinity)
    for oldIndex in visibleRows {
      if let newIndex = change.newIndex(ofOldRowAt: oldIndex) {
        newOffset += change.newRows.positions.minY(ofRowAt: newIndex) - change.oldRows.positions.minY(ofRowAt: oldIndex)
        break
      }
    }

    // a list pulled past its end stays pulled as far, so the bounce goes on
    let overscroll = max(offset - oldRange.upperBound, 0)
    return min(max(newOffset, newRange.lowerBound), newRange.upperBound + overscroll)
  }
}
