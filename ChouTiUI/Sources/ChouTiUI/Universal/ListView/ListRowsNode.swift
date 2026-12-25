//
//  ListRowsNode.swift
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

import ComposeUI

/// A node that shows a list's rows, and makes only the visible ones.
///
/// It makes each row's node once and only lays it out again for other positions, since ComposeUI keeps the items of all
/// nodes that it's given until the content is made again.
struct ListRowsNode: ComposeNode {

  private let rowsLayout: ListRowsLayout

  private let changeAnimator: ListChangeAnimator

  /// The block that gets the positions of the rows in each layout.
  private let onLayout: (_ positions: ListRowPositions) -> Void

  /// The block that makes the node of a row, which fills the row.
  private let makeRowNode: (_ row: ListRow) -> any ComposeNode

  /// The positions of the rows and the context that they were laid out with.
  private var layout: (positions: ListRowPositions, context: ComposeNodeLayoutContext)?

  /// The nodes of the rows that were visible.
  private let rowNodes = RowNodes()

  init(rowsLayout: ListRowsLayout,
       changeAnimator: ListChangeAnimator,
       onLayout: @escaping (_ positions: ListRowPositions) -> Void,
       makeRowNode: @escaping (_ row: ListRow) -> any ComposeNode)
  {
    self.rowsLayout = rowsLayout
    self.changeAnimator = changeAnimator
    self.onLayout = onLayout
    self.makeRowNode = makeRowNode
  }

  // MARK: - ComposeNode

  var id: ComposeNodeId = .custom("io.chouti.ui.ListRowsNode")

  private(set) var size: CGSize = .zero

  mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    let positions = rowsLayout.positions(width: containerSize.width, context: context)
    layout = (positions, context)
    onLayout(positions)
    size = CGSize(width: containerSize.width, height: positions.height)
    return ComposeNodeSizing(width: .flexible, height: .fixed(size.height), dependence: .width)
  }

  func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {
    guard let (positions, context) = layout else {
      return
    }

    let isVisible = visibleBounds.intersects(CGRect(origin: .zero, size: size))
    let visibleRows = isVisible ? positions.rows(fromY: visibleBounds.minY, toY: visibleBounds.maxY) : 0 ..< 0
    let slidingRows = changeAnimator.slidingRows(outside: visibleRows)

    // the items are in the order of their rows
    for index in slidingRows where index < visibleRows.lowerBound {
      renderRow(at: index, positions: positions, context: context, visibleBounds: nil, into: &items)
    }
    for index in visibleRows {
      renderRow(at: index, positions: positions, context: context, visibleBounds: visibleBounds, into: &items)
    }
    for index in slidingRows where index >= visibleRows.lowerBound {
      renderRow(at: index, positions: positions, context: context, visibleBounds: nil, into: &items)
    }
  }

  /// Renders a row.
  ///
  /// - Parameters:
  ///   - index: The row's index.
  ///   - positions: The positions of the rows.
  ///   - context: The context to lay out the row with.
  ///   - visibleBounds: The visible area, or `nil` to render the whole row, for a row that slides.
  ///   - items: The items to add the row's to.
  private func renderRow(at index: Int,
                         positions: ListRowPositions,
                         context: ComposeNodeLayoutContext,
                         visibleBounds: CGRect?,
                         into items: inout [RenderableItem])
  {
    let (minY, maxY) = positions.range(ofRowAt: index)
    let rowSize = CGSize(width: size.width, height: maxY - minY)
    let rowNode = rowNodes.node(at: index, positions: positions) { node in
      var node = node ?? makeRowNode(rowsLayout.rows[index])
      node.layout(containerSize: rowSize, context: context)
      return node
    }

    let start = items.count
    rowNode.render(visibleBounds: visibleBounds?.offsetBy(dx: 0, dy: -minY) ?? CGRect(origin: .zero, size: rowSize), into: &items)
    for itemIndex in start ..< items.count {
      items[itemIndex].id = id.join(with: items[itemIndex].id)
      items[itemIndex].frame = items[itemIndex].frame.offsetBy(dx: 0, dy: minY)
    }
    if changeAnimator.movesItems {
      for itemIndex in start ..< items.count {
        items[itemIndex] = changeAnimator.animate(items[itemIndex], ofRowAt: index, height: rowSize.height)
      }
    }
  }

  /// The nodes of rows, by the rows' indices. It's a class since `render` makes the nodes.
  private final class RowNodes {

    private struct Entry {

      let node: any ComposeNode

      /// The positions that the node is laid out for. It's weak, so a row that isn't visible doesn't keep old positions.
      weak var positions: ListRowPositions?
    }

    private var entries: [Int: Entry] = [:]

    /// Returns the node of a row that is laid out for the positions.
    ///
    /// - Parameters:
    ///   - index: The row's index.
    ///   - positions: The positions.
    ///   - layOut: Lays out the row's node, or a new one if there is none.
    /// - Returns: The node.
    func node(at index: Int, positions: ListRowPositions, layOut: (_ node: (any ComposeNode)?) -> any ComposeNode) -> any ComposeNode {
      let entry = entries[index]
      if let entry, entry.positions === positions {
        return entry.node
      }
      let node = layOut(entry?.node)
      entries[index] = Entry(node: node, positions: positions)
      return node
    }
  }
}
