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

  /// The block that makes the node of a row with a height.
  private let makeRowNode: (_ row: ListRow, _ height: CGFloat) -> any ComposeNode

  /// The positions of the rows and the context that they were laid out with.
  private var layout: (positions: ListRowPositions, context: ComposeNodeLayoutContext)?

  /// The nodes of the rows near the visible ones, for the positions.
  private var rowNodes = RowNodes()

  init(rowsLayout: ListRowsLayout, makeRowNode: @escaping (_ row: ListRow, _ height: CGFloat) -> any ComposeNode) {
    self.rowsLayout = rowsLayout
    self.makeRowNode = makeRowNode
  }

  // MARK: - ComposeNode

  var id: ComposeNodeId = .custom("io.chouti.ui.ListRowsNode")

  private(set) var size: CGSize = .zero

  mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    let positions = rowsLayout.positions(width: containerSize.width, context: context)
    if positions !== layout?.positions {
      rowNodes = RowNodes()
    }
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
      let rowNode = rowNodes.node(at: index) {
        var node = makeRowNode(rowsLayout.rows[index], maxY - minY)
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
  private final class RowNodes {

    private var nodes: [Int: any ComposeNode] = [:]

    /// Returns the node of a row, and makes it if there is none.
    ///
    /// - Parameters:
    ///   - index: The row's index.
    ///   - make: Makes the node.
    /// - Returns: The node.
    func node(at index: Int, make: () -> any ComposeNode) -> any ComposeNode {
      if let node = nodes[index] {
        return node
      }
      let node = make()
      if nodes.count == Constants.maxNodeCount {
        nodes = nodes.filter { abs($0.key - index) <= Constants.keptDistance }
      }
      nodes[index] = node
      return node
    }
  }

  // MARK: - Constants

  private enum Constants {

    /// The number of nodes to keep before the ones far from the visible rows are released.
    static let maxNodeCount = 300

    /// How many rows away from a new one the nodes stay, which covers the rows that are visible or prefetched.
    static let keptDistance = 100
  }
}
