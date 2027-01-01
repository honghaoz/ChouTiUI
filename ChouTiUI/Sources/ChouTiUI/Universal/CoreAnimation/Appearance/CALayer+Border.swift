//
//  CALayer+Border.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/29/25.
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

import QuartzCore

import ChouTi
@_spi(Private) import ComposeUI

private enum AssociateKey {
  static let border = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  static let borderLayer = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
}

public extension CALayer {

  /// The border of the layer, with a solid color or a gradient.
  ///
  /// The border is inside the layer's edge and above its sublayers. It follows the layer's `shape`, or its corners when
  /// it has no shape, also when they or the layer's size change or animate.
  ///
  /// The layer's background doesn't show along the outer edge of the border when the layer has a `shape`, or when its
  /// `masksToBounds` is `true`. On a layer with round corners that has neither, a bit of the background shows there, as
  /// with a native border.
  ///
  /// Example:
  /// ```swift
  /// layer.cornerRadius = 12
  /// layer.masksToBounds = true
  /// layer.border = Border(.linearGradient(LinearGradientColor([.red, .blue])), 2)
  /// ```
  ///
  /// - Note: Don't set the layer's `borderColor` and `borderWidth` directly when using this property: a solid color can
  ///   use them, any other border clears them.
  /// - Note: Some borders are a sublayer with a high `zPosition`. They don't show when the layer's `sublayerTransform`
  ///   has a perspective.
  var border: Border? {
    get {
      getAssociatedObject(for: AssociateKey.border) as? Border
    }
    set {
      setAssociatedObject(newValue, for: AssociateKey.border)
      updateBorder()
    }
  }
}

extension CALayer {

  /// The layer that draws the border, `nil` when there is no border or the layer's own `borderColor` and `borderWidth`
  /// show it.
  private(set) var borderLayer: BorderLayer? {
    get {
      getAssociatedObject(for: AssociateKey.borderLayer) as? BorderLayer
    }
    set {
      setAssociatedObject(newValue, for: AssociateKey.borderLayer)
    }
  }

  /// Shows the border in the way that fits the layer's shape, its corners and whether it clips.
  func updateBorder() {
    guard let border, border.width > 0 else {
      setNativeBorder(color: nil, width: 0)
      removeBorderLayer()
      fullSizeLayerTracker?.onCornersChange = nil
      return
    }

    // order matters here, the tracker comes before the border layer, which observes the layer's properties, so that the
    // interceptor only changes this layer's class instead of `CALayer`'s methods, see `InstanceMethodInterceptor`
    let tracker = makeFullSizeLayerTrackerIfNeeded()
    if tracker.onCornersChange == nil {
      tracker.onCornersChange = { $0.updateBorder() }
    }

    if let shapePathTracker {
      showBorderLayer(border, along: .shape(shapePathTracker))
    } else if case .color(let color) = border.color, cornerRadius <= 0 || !masksToBounds {
      removeBorderLayer()
      setNativeBorder(color: color.cgColor, width: border.width)
    } else {
      showBorderLayer(border, along: .corners(isClipped: masksToBounds))
    }
  }

  private func setNativeBorder(color: CGColor?, width: CGFloat) {
    disableActions(for: "borderColor", "borderWidth") {
      borderColor = color
      borderWidth = width
    }
  }

  private func showBorderLayer(_ border: Border, along edge: BorderLayer.HostEdge) {
    setNativeBorder(color: nil, width: 0)

    let borderLayer = borderLayer ?? makeBorderLayer(along: edge)
    self.borderLayer = borderLayer
    borderLayer.hostEdge = edge
    borderLayer.borderWidth = border.width
    switch border.color {
    case .color(let color):
      borderLayer.borderContent = .color(color)
    case .gradient(let gradient):
      borderLayer.borderContent = .gradient(gradient)
    }
    addFullSizeSublayer(borderLayer, corners: .host)
  }

  private func makeBorderLayer(along edge: BorderLayer.HostEdge) -> BorderLayer {
    let borderLayer = BorderLayer(hostEdge: edge)
    borderLayer.zPosition = Constants.borderZPosition
    borderLayer.contentsScale = contentsScale
    borderLayer.hostObservation = observe(\.contentsScale) { [weak borderLayer] layer, _ in
      borderLayer?.contentsScale = layer.contentsScale
    }
    return borderLayer
  }

  private func removeBorderLayer() {
    guard let borderLayer else {
      return
    }
    CATransaction.disableAnimations {
      borderLayer.removeFromSuperlayer()
    }
    self.borderLayer = nil
  }
}

// MARK: - Constants

private enum Constants {

  /// The z position that keeps the border above the layer's sublayers, also the ones that are added later.
  static let borderZPosition: CGFloat = 10000
}
