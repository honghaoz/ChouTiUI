//
//  NavigationBarBackground.swift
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

/// The background of a navigation bar.
@MainActor
enum NavigationBarBackground {

  /// Makes the background's content.
  ///
  /// - Parameters:
  ///   - cornerRadius: The radius of the top corners that the highlight along the top edge follows.
  ///   - hasShadow: Whether the bar has a shadow below it.
  ///   - scale: The scale of the display.
  /// - Returns: The content.
  @ComposeContentBuilder
  static func make(cornerRadius: CGFloat, hasShadow: Bool, scale: DisplayScale) -> ComposeContent {
    ZStack {
      if hasShadow {
        let shadowRadius = Constants.shadowRadius(at: scale)
        DropShadowNode(
          color: .blackBlue,
          opacity: Constants.shadowOpacity,
          radius: shadowRadius,
          offset: CGSize(width: 0, height: Constants.shadowOffset(at: scale)),
          // wider than the bar, so the shadow doesn't fade at the sides
          path: { CGPath(rect: CGRect(origin: .zero, size: $0).insetBy(dx: -shadowRadius - 2, dy: 0), transform: nil) }
        )
      }

      UnifiedColorNode(Constants.color)

      ColorNode(Color(patternImage: NavigationBarTexture.image))
        .onUpdate { renderable, _ in
          renderable.layer.opacity = Constants.textureOpacity
          renderable.layer.compositingFilter = Constants.textureBlendMode
        }
        .onRemove { renderable, _ in
          renderable.layer.opacity = 1
          renderable.layer.compositingFilter = nil
        }

      if cornerRadius > 0 {
        // the highlight along the top edge
        InnerShadowNode(
          color: .white,
          opacity: 1,
          radius: 0,
          offset: CGSize(width: 0, height: 1),
          path: { Rectangle(cornerRadius: cornerRadius).path(in: CGRect(origin: .zero, size: $0)) }
        )
      }

      ColorNode(Constants.lineColor)
        .frame(width: .flexible, height: .fixed(scale.halfPoint))
        .frame(width: .flexible, height: .flexible, alignment: .bottom)
    }
  }

  // MARK: - Constants

  private enum Constants {

    static let color = LinearGradientColor([.whiteBlue(0.96), .whiteBlue(0.83), .whiteBlue(0.86)], [0, 0.95, 1])

    static let textureOpacity: Float = 0.1
    static let textureBlendMode = "hardLightBlendMode"

    /// The color of the line along the bottom edge.
    static let lineColor = Color.blackBlue(0.425)

    #if canImport(UIKit)
    static let shadowOpacity: CGFloat = 0.333
    static func shadowRadius(at scale: DisplayScale) -> CGFloat {
      1 + scale.pixel
    }

    static func shadowOffset(at scale: DisplayScale) -> CGFloat {
      scale.pixel
    }
    #else
    static let shadowOpacity: CGFloat = 0.25
    static func shadowRadius(at scale: DisplayScale) -> CGFloat {
      1
    }

    static func shadowOffset(at scale: DisplayScale) -> CGFloat {
      1 + scale.halfPoint
    }
    #endif
  }
}
