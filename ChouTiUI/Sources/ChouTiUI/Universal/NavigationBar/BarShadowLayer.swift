//
//  BarShadowLayer.swift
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

/// A layer that draws the shadow of a bar past its edge that faces the page.
public final class BarShadowLayer: DropShadowLayer {

  /// The edge that the shadow falls past, or `nil` before the first update.
  private var edge: BarEdge?

  override public var contentsScale: CGFloat {
    didSet {
      guard contentsScale != oldValue, let edge else {
        return
      }
      update(edge: edge) // for whole pixels of the new scale
    }
  }

  override public func layoutSublayers() {
    super.layoutSublayers()

    guard let edge else {
      return
    }
    update(edge: edge) // for the new size
  }

  /// Draws the shadow at the layer's size and `contentsScale`.
  ///
  /// - Parameters:
  ///   - edge: The edge that the shadow falls past.
  ///   - animationTiming: The animation timing of the change, or `nil` to go on with the animations in flight.
  public func update(edge: BarEdge, animationTiming: AnimationTiming? = nil) {
    self.edge = edge
    let scale = DisplayScale(contentsScale)
    let radius = Constants.radius(at: scale)
    update(
      color: .blackBlue,
      opacity: edge.shadowOpacity,
      radius: radius,
      offset: CGSize(width: 0, height: Constants.offset(at: scale) * edge.shadowDirection),
      path: {
        // wider than the bar, so the shadow doesn't fade at the sides
        CGPath(rect: CGRect(origin: .zero, size: $0).insetBy(dx: -radius - 2, dy: 0), transform: nil)
      },
      animationTiming: animationTiming
    )
  }

  // MARK: - Constants

  fileprivate enum Constants {

    static let topEdgeOpacity: CGFloat = 0.2

    #if canImport(UIKit)
    static let bottomEdgeOpacity: CGFloat = 0.333
    static func radius(at scale: DisplayScale) -> CGFloat {
      1 + scale.pixel
    }

    static func offset(at scale: DisplayScale) -> CGFloat {
      scale.pixel
    }
    #else
    static let bottomEdgeOpacity: CGFloat = 0.25
    static func radius(at scale: DisplayScale) -> CGFloat {
      1
    }

    static func offset(at scale: DisplayScale) -> CGFloat {
      1 + scale.halfPoint
    }
    #endif
  }
}

private extension BarEdge {

  /// The opacity of the shadow past this edge. Light falls from above, so a shadow that falls up is fainter.
  var shadowOpacity: CGFloat {
    switch self {
    case .top:
      return BarShadowLayer.Constants.topEdgeOpacity
    case .bottom:
      return BarShadowLayer.Constants.bottomEdgeOpacity
    }
  }

  /// The sign of the shadow's vertical offset: down past the bottom edge, up past the top edge.
  var shadowDirection: CGFloat {
    switch self {
    case .top:
      return -1
    case .bottom:
      return 1
    }
  }
}
