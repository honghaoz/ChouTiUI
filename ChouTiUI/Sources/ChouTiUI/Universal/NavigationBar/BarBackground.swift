//
//  BarBackground.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/3/26.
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

import ChouTi
import ComposeUI

/// The background of a bar.
@MainActor
enum BarBackground {

  /// Makes the background's content.
  ///
  /// - Parameters:
  ///   - edge: The edge that faces the page.
  ///   - hasShadow: Whether the bar has a shadow past that edge.
  ///   - scale: The scale of the display.
  /// - Returns: The content.
  @ComposeContentBuilder
  static func make(edge: BarEdge, hasShadow: Bool, scale: DisplayScale) -> ComposeContent {
    ZStack {
      if hasShadow {
        BarShadowNode(edge: edge)
      }

      UnifiedColorNode(edge.gradient)

      ColorNode(Color(patternImage: BarTexture.image))
        .onUpdate { renderable, _ in
          renderable.layer.opacity = Constants.textureOpacity
          renderable.layer.compositingFilter = Constants.textureBlendMode
        }
        .onRemove { renderable, _ in
          renderable.layer.opacity = 1
          renderable.layer.compositingFilter = nil
        }

      ColorNode(edge.lineColor)
        .frame(width: .flexible, height: .fixed(scale.halfPoint))
        .frame(width: .flexible, height: .flexible, alignment: edge.lineAlignment)

      if edge == .top {
        // light from above catches the edge, just under the line
        ColorNode(Constants.topEdgeHighlightColor)
          .frame(width: .flexible, height: .fixed(scale.halfPoint))
          .padding(top: scale.halfPoint)
          .frame(width: .flexible, height: .flexible, alignment: .top)
      }
    }
  }

  // MARK: - Constants

  fileprivate enum Constants {

    static let topColor = Color.whiteBlue(0.96)
    static let darkColor = Color.whiteBlue(0.83)
    static let bevelColor = Color.whiteBlue(0.86)

    /// Where the gradient is the darkest, and a bevel above a bottom line starts.
    static let bevelLocation: CGFloat = 0.95

    static let topEdgeGradient = LinearGradientColor([topColor, darkColor], [0, bevelLocation])
    static let bottomEdgeGradient = LinearGradientColor([topColor, darkColor, bevelColor], [0, bevelLocation, 1])

    static let textureOpacity: Float = 0.1
    static let textureBlendMode = "hardLightBlendMode"

    static let topEdgeLineColor = Color.blackBlue(0.25)
    static let bottomEdgeLineColor = Color.blackBlue(0.425)

    static let topEdgeHighlightColor = Color.white(alpha: 0.75)
  }
}

private extension BarEdge {

  /// Where the line goes in the bar.
  var lineAlignment: Layout.Alignment {
    switch self {
    case .top:
      return .top
    case .bottom:
      return .bottom
    }
  }

  /// The gradient from the top. Along a bottom edge, it gets lighter again just above the line, like a bevel.
  var gradient: LinearGradientColor {
    switch self {
    case .top:
      return BarBackground.Constants.topEdgeGradient
    case .bottom:
      return BarBackground.Constants.bottomEdgeGradient
    }
  }

  /// The color of the line along this edge. A top edge has a fainter one, as it stands out more against the light top
  /// of the gradient than against its dark bottom.
  var lineColor: Color {
    switch self {
    case .top:
      return BarBackground.Constants.topEdgeLineColor
    case .bottom:
      return BarBackground.Constants.bottomEdgeLineColor
    }
  }
}
