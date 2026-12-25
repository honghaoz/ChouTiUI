//
//  ListEmptyRowsNode.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ComposeUI

/// A node that draws the separators of empty rows, for the space below a list's last row.
///
/// The node has a flexible size.
struct ListEmptyRowsNode: ComposeNode {

  /// The number of the list's rows above.
  private let rowCount: Int

  private let changeAnimator: ListChangeAnimator

  /// Creates the node.
  ///
  /// - Parameters:
  ///   - rowCount: The number of the list's rows above.
  ///   - changeAnimator: The animator of the list's changes.
  init(rowCount: Int, changeAnimator: ListChangeAnimator) {
    self.rowCount = rowCount
    self.changeAnimator = changeAnimator
  }

  /// Returns the empty rows whose separators show in a vertical range.
  ///
  /// - Parameters:
  ///   - minY: The top of the range, from the last row's bottom.
  ///   - maxY: The bottom of the range.
  ///   - height: The height of the space below the last row.
  /// - Returns: The places of the empty rows below the last row.
  static func rows(fromY minY: CGFloat, toY maxY: CGFloat, height: CGFloat) -> Range<Int> {
    let minY = max(minY, 0)
    let maxY = min(maxY, height)
    guard minY < maxY else {
      return 0 ..< 0
    }
    let firstRow = Int(minY / ListStyle.rowHeight)
    // a separator that is only partly visible counts too
    let endRow = Int(((maxY + ListStyle.separatorHeight) / ListStyle.rowHeight).rounded(.up)) - 1
    return firstRow ..< max(firstRow, endRow)
  }

  // MARK: - ComposeNode

  var id: ComposeNodeId = .custom("io.chouti.ui.ListEmptyRowsNode")

  private(set) var size: CGSize = .zero

  /// The separators can slide out of the view when the rows leave no space for the node, so it's always rendered.
  var renderableItemsBounds: CGRect {
    .infinite
  }

  mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    size = containerSize
    return ComposeNodeSizing(width: .flexible, height: .flexible)
  }

  func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {
    let isVisible = visibleBounds.intersects(CGRect(origin: .zero, size: size))
    let visibleRows = isVisible ? Self.rows(fromY: visibleBounds.minY, toY: visibleBounds.maxY, height: size.height) : 0 ..< 0
    let rows = visibleRows.union(changeAnimator.slidingEmptyRows())
    for row in rows {
      let separator = LayerItem<CALayer>(
        id: .custom("separator-\(row)"),
        frame: CGRect(
          x: 0,
          y: CGFloat(row + 1) * ListStyle.rowHeight - ListStyle.separatorHeight,
          width: size.width,
          height: ListStyle.separatorHeight
        ),
        make: { context in
          let layer = CALayer()
          layer.frame = context.initialFrame ?? .zero
          layer.backgroundColor = ListStyle.separatorColor.cgColor
          return layer
        },
        update: { _, _ in }
      )
      let item = separator.eraseToRenderableItem()
      items.append(changeAnimator.movesItems ? changeAnimator.animate(item, ofRowAt: rowCount, height: ListStyle.rowHeight) : item)
    }
  }
}
