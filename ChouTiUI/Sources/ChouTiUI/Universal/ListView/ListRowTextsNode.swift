//
//  ListRowTextsNode.swift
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

/// A node that shows a row's titles and its detail text side by side.
///
/// The titles fill the width that the detail text leaves. If not all texts fit, each side keeps up to half of the width.
struct ListRowTextsNode: ComposeNode {

  /// The titles, from top to bottom, in the width that they are given.
  private var titles: VStack

  /// The detail text in the width that it's given, or `nil` for none.
  private var detail: LabelNode?

  /// The titles in their full widths, for measuring.
  private var fullTitles: [LabelNode]

  /// The detail text in its full width, for measuring.
  private var fullDetail: LabelNode?

  /// The space between the titles and the detail text.
  private let spacing: CGFloat

  /// Creates the node.
  ///
  /// - Parameters:
  ///   - titles: The titles, from top to bottom.
  ///   - detail: The detail text, or `nil` for none.
  ///   - spacing: The space between the titles and the detail text.
  ///   - isChecked: Whether VoiceOver says that the titles are selected, for a row that isn't a button.
  init(titles: [LabelNode], detail: LabelNode?, spacing: CGFloat, isChecked: Bool = false) {
    self.titles = VStack(spacing: 0) {
      for title in titles {
        title.fixedSize(width: false, height: true)
          .onUpdate { renderable, _ in renderable.view?.setSelectedForAccessibility(isChecked) }
          .onResetForReuse { $0.view?.setSelectedForAccessibility(false) }
      }
    }
    self.detail = detail?.fixedSize(width: false, height: true)
    fullTitles = titles
    fullDetail = detail
    self.spacing = spacing
  }

  // MARK: - ComposeNode

  var id: ComposeNodeId = .custom("io.chouti.ui.ListRowTextsNode")

  private(set) var size: CGSize = .zero

  mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    var titlesWidth = containerSize.width
    if detail != nil {
      let detailWidth = detailWidth(containerSize: containerSize, context: context)
      _ = detail?.layout(containerSize: CGSize(width: detailWidth, height: containerSize.height), context: context)
      titlesWidth = max(titlesWidth - spacing - detailWidth, 0)
    }
    _ = titles.layout(containerSize: CGSize(width: titlesWidth, height: containerSize.height), context: context)

    size = CGSize(width: containerSize.width, height: max(titles.size.height, detail?.size.height ?? 0))
    return ComposeNodeSizing(width: .flexible, height: .fixed(size.height))
  }

  func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {
    render(titles, x: 0, suffix: "titles", visibleBounds: visibleBounds, into: &items)
    if let detail {
      render(detail, x: size.width - detail.size.width, suffix: "detail", visibleBounds: visibleBounds, into: &items)
    }
  }

  // MARK: - Private

  /// Returns the width for the detail text.
  private mutating func detailWidth(containerSize: CGSize, context: ComposeNodeLayoutContext) -> CGFloat {
    _ = fullDetail?.layout(containerSize: containerSize, context: context)
    let fullWidth = fullDetail?.size.width ?? 0

    let textsWidth = max(containerSize.width - spacing, 0)
    guard fullWidth > textsWidth / 2 else {
      return fullWidth
    }

    for index in fullTitles.indices {
      _ = fullTitles[index].layout(containerSize: containerSize, context: context)
    }
    let titlesWidth = fullTitles.map(\.size.width).max() ?? 0
    let availableWidth = max(textsWidth - titlesWidth, textsWidth / 2)
    return min(fullWidth, (availableWidth * context.scaleFactor).rounded(.down) / context.scaleFactor)
  }

  /// Renders a side of the row, in the middle of the height.
  private func render(_ node: some ComposeNode, x: CGFloat, suffix: String, visibleBounds: CGRect, into items: inout [RenderableItem]) {
    let origin = CGPoint(x: x, y: (size.height - node.size.height) / 2)
    let start = items.count
    node.render(visibleBounds: visibleBounds.offsetBy(dx: -origin.x, dy: -origin.y), into: &items)
    for index in start ..< items.count {
      items[index].id = id.join(with: items[index].id, suffix: suffix)
      items[index].frame = items[index].frame.offsetBy(dx: origin.x, dy: origin.y)
    }
  }
}
