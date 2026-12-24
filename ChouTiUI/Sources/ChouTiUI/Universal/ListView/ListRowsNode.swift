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
struct ListRowsNode: ComposeNode {

  private let rowsLayout: ListRowsLayout

  /// The block that makes the node of a row, which fills the row.
  private let makeRowNode: (_ row: ListRow) -> any ComposeNode

  /// The positions of the rows and the context that they were laid out with.
  private var layout: (positions: ListRowPositions, context: ComposeNodeLayoutContext)?

  /// The nodes of the rows that were visible.
  private let rowNodes = RowNodes()

  init(rowsLayout: ListRowsLayout, makeRowNode: @escaping (_ row: ListRow) -> any ComposeNode) {
    self.rowsLayout = rowsLayout
    self.makeRowNode = makeRowNode
  }

  // MARK: - ComposeNode

  var id: ComposeNodeId = .custom("io.chouti.ui.ListRowsNode")

  private(set) var size: CGSize = .zero

  mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    let positions = rowsLayout.positions(width: containerSize.width, context: context)
    layout = (positions, context)
    size = CGSize(width: containerSize.width, height: positions.height)
    return ComposeNodeSizing(width: .flexible, height: .fixed(size.height), dependence: .width)
  }

  func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {
    guard let (positions, context) = layout, visibleBounds.intersects(CGRect(origin: .zero, size: size)) else {
      return
    }

    for index in positions.rows(fromY: visibleBounds.minY, toY: visibleBounds.maxY) {
      let (minY, maxY) = positions.range(ofRowAt: index)
      let rowNode = rowNodes.node(at: index, positions: positions) { node in
        var node = node ?? makeRowNode(rowsLayout.rows[index])
        node.layout(containerSize: CGSize(width: size.width, height: maxY - minY), context: context)
        return node
      }

      let start = items.count
      rowNode.render(visibleBounds: visibleBounds.offsetBy(dx: 0, dy: -minY), into: &items)
      for itemIndex in start ..< items.count {
        items[itemIndex].id = id.join(with: items[itemIndex].id)
        items[itemIndex].frame = items[itemIndex].frame.offsetBy(dx: 0, dy: minY)
      }
    }
  }

  /// The nodes of rows, by the rows' indices. It's a class since `render` makes the nodes.
  ///
  /// A node stays until the list's next refresh, and is only laid out again for other positions. ComposeUI keeps the
  /// items of each node that it's given until then, so making a row's node again would only add to them.
  private final class RowNodes {

    private var nodes: [Int: (node: any ComposeNode, positions: ListRowPositions)] = [:]

    /// Returns the node of a row that is laid out for the positions.
    ///
    /// - Parameters:
    ///   - index: The row's index.
    ///   - positions: The positions.
    ///   - layOut: Lays out the row's node, or a new one if there is none.
    /// - Returns: The node.
    func node(at index: Int, positions: ListRowPositions, layOut: (_ node: (any ComposeNode)?) -> any ComposeNode) -> any ComposeNode {
      let current = nodes[index]
      if let current, current.positions === positions {
        return current.node
      }
      let node = layOut(current?.node)
      nodes[index] = (node, positions)
      return node
    }
  }
}
