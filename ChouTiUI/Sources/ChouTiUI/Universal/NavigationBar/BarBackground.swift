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

  /// The edge of a bar that faces the page: the line goes along it, and the shadow falls past it.
  enum Edge {

    /// The top edge, for a bar below a page, such as a toolbar.
    case top

    /// The bottom edge, for a bar above a page, such as a navigation bar.
    case bottom

    /// Where the line goes in the bar.
    fileprivate var lineAlignment: Layout.Alignment {
      switch self {
      case .top:
        return .top
      case .bottom:
        return .bottom
      }
    }

    /// The gradient from the top. Along a bottom edge, it gets lighter again just above the line, like a bevel.
    fileprivate var gradient: LinearGradientColor {
      switch self {
      case .top:
        return Constants.topEdgeGradient
      case .bottom:
        return Constants.bottomEdgeGradient
      }
    }

    /// The color of the line along this edge. A top edge has a fainter one, as it stands out more against the light top
    /// of the gradient than against its dark bottom.
    fileprivate var lineColor: Color {
      switch self {
      case .top:
        return Constants.topEdgeLineColor
      case .bottom:
        return Constants.bottomEdgeLineColor
      }
    }

    /// The opacity of the shadow past this edge. Light falls from above, so a shadow that falls up is fainter.
    fileprivate var shadowOpacity: CGFloat {
      switch self {
      case .top:
        return Constants.topEdgeShadowOpacity
      case .bottom:
        return Constants.bottomEdgeShadowOpacity
      }
    }

    /// The sign of the shadow's vertical offset: down past the bottom edge, up past the top edge.
    fileprivate var shadowDirection: CGFloat {
      switch self {
      case .top:
        return -1
      case .bottom:
        return 1
      }
    }
  }

  /// Makes the background's content.
  ///
  /// - Parameters:
  ///   - edge: The edge that faces the page.
  ///   - hasShadow: Whether the bar has a shadow past that edge.
  ///   - scale: The scale of the display.
  /// - Returns: The content.
  @ComposeContentBuilder
  static func make(edge: Edge, hasShadow: Bool, scale: DisplayScale) -> ComposeContent {
    ZStack {
      if hasShadow {
        let shadowRadius = Constants.shadowRadius(at: scale)
        DropShadowNode(
          color: .blackBlue,
          opacity: edge.shadowOpacity,
          radius: shadowRadius,
          offset: CGSize(width: 0, height: Constants.shadowOffset(at: scale) * edge.shadowDirection),
          path: {
            // wider than the bar, so the shadow doesn't fade at the sides
            CGPath(rect: CGRect(origin: .zero, size: $0).insetBy(dx: -shadowRadius - 2, dy: 0), transform: nil)
          }
        )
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

  private enum Constants {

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

    static let topEdgeShadowOpacity: CGFloat = 0.2

    #if canImport(UIKit)
    static let bottomEdgeShadowOpacity: CGFloat = 0.333
    static func shadowRadius(at scale: DisplayScale) -> CGFloat {
      1 + scale.pixel
    }

    static func shadowOffset(at scale: DisplayScale) -> CGFloat {
      scale.pixel
    }
    #else
    static let bottomEdgeShadowOpacity: CGFloat = 0.25
    static func shadowRadius(at scale: DisplayScale) -> CGFloat {
      1
    }

    static func shadowOffset(at scale: DisplayScale) -> CGFloat {
      1 + scale.halfPoint
    }
    #endif
  }
}
