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

/// Measures a list's rows.
///
/// The rows are measured once, not in each refresh, so the cost of a tap doesn't grow with the number of rows.
final class ListRowsLayout {

  let rows: [ListRow]

  let ids: ListRowIds

  /// The latest measurements, the last used one at the end.
  private var measurements: [(environment: Environment, positions: ListRowPositions)] = []

  init(rows: [ListRow]) {
    self.rows = rows
    ids = ListRowIds(rows.map(\.id))
  }

  /// Returns the positions of the rows for a width and the context's text settings.
  ///
  /// - Parameters:
  ///   - width: The width of the rows.
  ///   - context: The layout context.
  /// - Returns: The positions, which are the same object until the rows are measured again.
  func positions(width: CGFloat, context: ComposeNodeLayoutContext) -> ListRowPositions {
    let environment = Environment(width: width, context: context)
    if let index = measurements.firstIndex(where: { $0.environment == environment }) {
      let measurement = measurements.remove(at: index)
      measurements.append(measurement)
      return measurement.positions
    }

    let positions = ListRowPositions(heights: rows.lazy.map { $0.height(width: width, context: context) })
    measurements = measurements.suffix(Constants.maxMeasurementCount - 1) + [(environment, positions)]
    return positions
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

  // MARK: - Constants

  private enum Constants {

    /// A refresh with a scroll bar that takes space lays out the list with and without it.
    static let maxMeasurementCount = 2
  }
}
