//
//  BarShadowNode.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/15/26.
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

/// A node that draws the shadow of a bar past its edge that faces the page.
///
/// The node has a flexible size. Give it the bar's frame.
///
/// For example, a page that turns off its navigation bar's shadow can draw the shadow under a sheet, which covers the
/// shadow as it slides up:
///
/// ```swift
/// ZStack {
///   content
///   BarShadowNode(edge: .bottom)
///     .frame(width: .flexible, height: .fixed(NavigationBar.defaultHeight))
///     .frame(width: .flexible, height: .flexible, alignment: .top)
///   sheet
/// }
/// ```
public struct BarShadowNode: ComposeNode {

  private var node: LayerNode<BarShadowLayer>

  /// Initialize a bar shadow node.
  ///
  /// - Parameter edge: The edge that the shadow falls past.
  public init(edge: BarEdge) {
    node = LayerNode(update: { layer, context in
      layer.contentsScale = context.contentView.contentScaleFactor
      layer.update(edge: edge, animationTiming: context.animationTiming)
    })
  }

  // MARK: - ComposeNode

  public var id: ComposeNodeId {
    get { node.id }
    set { node.id = newValue }
  }

  public var size: CGSize { node.size }

  public mutating func layout(containerSize: CGSize, context: ComposeNodeLayoutContext) -> ComposeNodeSizing {
    node.layout(containerSize: containerSize, context: context)
  }

  public func render(visibleBounds: CGRect, into items: inout [RenderableItem]) {
    node.render(visibleBounds: visibleBounds, into: &items)
  }
}
