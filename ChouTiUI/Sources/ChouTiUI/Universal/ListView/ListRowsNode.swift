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

  /// The block that makes the node of a row.
  private let makeRowNode: (ListRow) -> any ComposeNode

  /// The nodes of the rows that have been visible.
  private let rowNodes = RowNodes()

  private var context: ComposeNodeLayoutContext?

  init(rowsLayout: ListRowsLayout, makeRowNode: @escaping (ListRow) -> any ComposeNode) {
    self.rowsLayout = rowsLayout
    self.makeRowNode = makeRowNode
  }

  // MARK: - ComposeNode

  var id: ComposeNodeId = .custom("io.chouti.ui.ListRowsNode")

  private(set) var size: CGSize = .zero

  mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    rowsLayout.measureIfNeeded(width: containerSize.width, context: context)
    self.context = context
    size = CGSize(width: containerSize.width, height: rowsLayout.height)
    return ComposeNodeSizing(width: .flexible, height: .fixed(size.height), dependence: .width)
  }

  func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {
    guard let context, visibleBounds.intersects(CGRect(origin: .zero, size: size)) else {
      return
    }

    for index in rowsLayout.rows(fromY: visibleBounds.minY, toY: visibleBounds.maxY) {
      let (minY, maxY) = rowsLayout.range(ofRowAt: index)
      let rowSize = CGSize(width: size.width, height: maxY - minY)

      var rowNode = rowNodes.nodes[index] ?? (makeRowNode(rowsLayout.rows[index]), nil)
      if rowNode.laidOutSize != rowSize {
        rowNode.node.layout(containerSize: rowSize, context: context)
        rowNode.laidOutSize = rowSize
        rowNodes.nodes[index] = rowNode
      }

      let start = items.count
      rowNode.node.render(visibleBounds: visibleBounds.offsetBy(dx: 0, dy: -minY), into: &items)
      for itemIndex in start ..< items.count {
        items[itemIndex].id = id.join(with: items[itemIndex].id)
        items[itemIndex].frame = items[itemIndex].frame.offsetBy(dx: 0, dy: minY)
      }
    }
  }

  /// The nodes of rows, by the rows' indices, with the sizes that they were laid out in. It's a class since `render`
  /// makes the nodes.
  private final class RowNodes {

    var nodes: [Int: (node: any ComposeNode, laidOutSize: CGSize?)] = [:]
  }
}
