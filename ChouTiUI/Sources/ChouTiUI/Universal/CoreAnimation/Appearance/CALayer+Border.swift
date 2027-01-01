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
  static let shownBorder = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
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
  /// Setting another border ends a running `animateBorder(from:to:timing:)`.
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
      if newValue == border, isAnimatingBorder {
        return // the animation is on its way to this border
      }
      setBorder(newValue)
    }
  }

  /// Animate the border of the layer.
  ///
  /// The layer's `border` property will be updated to the new border. The color and the width animate together with
  /// other changes that the border follows, such as the ones of the layer's size, corners and `shape`.
  ///
  /// - Note: Animating from one gradient to another requires both gradients to have the same type (e.g. linear ->
  ///   linear). For mismatched types (e.g. linear -> radial), only the width animates.
  ///
  /// - Parameters:
  ///   - fromBorder: The border to animate from. If `nil`, the border on screen will be used. Default is `nil`.
  ///   - toBorder: The border to animate to. If `nil`, the border will shrink to no width and be removed.
  ///   - timing: The timing of the animation.
  func animateBorder(from fromBorder: Border? = nil, to toBorder: Border?, timing: AnimationTiming) {
    guard timing.timing.duration > 0 || timing.delay > 0 else {
      setBorder(toBorder)
      return
    }

    if let fromBorder {
      setBorder(fromBorder)
    }

    guard let fromBorder = shownBorder ?? toBorder.map({ Border($0.color, 0) }) else {
      return // from no border to no border
    }
    let endBorder = toBorder ?? Border(fromBorder.color, 0)
    let animatingColor = borderLayer == nil ? nativeBorder.animatingColor : borderLayer?.animatingColor

    CATransaction.disableAnimations { // disable the implicit animation
      showBorder(fromBorder, endColor: endBorder.color)

      setAssociatedObject(toBorder, for: AssociateKey.border)
      shownBorder = endBorder

      if let borderLayer {
        borderLayer.animate(from: animatingColor, to: endBorder.color, width: endBorder.width, timing: timing)
      } else if let fromColor = animatingColor ?? fromBorder.color.solidColor, let endColor = endBorder.color.solidColor {
        nativeBorder.animateColor(from: fromColor, to: endColor, timing: timing)
        nativeBorder.animateWidth(to: endBorder.width, timing: timing, completion: { [weak self] in self?.updateBorder() })
      }
    }
  }
}

extension CALayer {

  /// The border that the layer shows: the `border`, or one without a width while the last border animates away.
  private(set) var shownBorder: Border? {
    get {
      getAssociatedObject(for: AssociateKey.shownBorder) as? Border
    }
    set {
      setAssociatedObject(newValue, for: AssociateKey.shownBorder)
    }
  }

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

  /// The ring of the layer's own `borderColor` and `borderWidth`.
  private var nativeBorder: BorderRing {
    BorderRing(nativeBorderOf: self)
  }

  private var isAnimatingBorder: Bool {
    borderLayer?.isAnimating ?? nativeBorder.isAnimating
  }

  /// Sets the border and ends a running animation.
  private func setBorder(_ newBorder: Border?) {
    if isAnimatingBorder {
      nativeBorder.removeAnimations()
      removeBorderLayer()
    }
    setAssociatedObject(newBorder, for: AssociateKey.border)
    shownBorder = newBorder
    updateBorder()
  }

  /// Shows the border in the way that fits the layer's shape, its corners and whether it clips. A running animation goes
  /// on.
  func updateBorder() {
    guard let shownBorder, shownBorder.width > 0 || isAnimatingBorder else {
      shownBorder = border
      nativeBorder.set(width: 0, color: nil)
      removeBorderLayer()
      fullSizeLayerTracker?.onCornersChange = nil
      return
    }
    showBorder(shownBorder, endColor: shownBorder.color)
  }

  /// Shows a border in the way that fits the layer and the color that the border is about to animate to.
  private func showBorder(_ border: Border, endColor: UnifiedColor) {
    // order matters here, the tracker comes before the border layer, which observes the layer's properties, so that the
    // interceptor only changes this layer's class instead of `CALayer`'s methods, see `InstanceMethodInterceptor`
    let tracker = makeFullSizeLayerTrackerIfNeeded()
    if tracker.onCornersChange == nil {
      tracker.onCornersChange = { $0.updateBorder() }
    }

    if let shapePathTracker {
      showBorderLayer(border, along: .shape(shapePathTracker))
    } else if let color = border.color.solidColor, endColor.solidColor != nil, cornerRadius <= 0 || !masksToBounds, borderLayer?.isAnimating != true {
      removeBorderLayer()
      nativeBorder.set(width: border.width, color: color.cgColor)
    } else {
      showBorderLayer(border, along: .corners(isClipped: masksToBounds))
    }
  }

  private func showBorderLayer(_ border: Border, along edge: BorderLayer.HostEdge) {
    nativeBorder.set(width: 0, color: nil)

    let isNew = borderLayer == nil
    let borderLayer = borderLayer ?? makeBorderLayer(along: edge)
    self.borderLayer = borderLayer
    borderLayer.hostEdge = edge
    borderLayer.borderWidth = border.width
    borderLayer.borderContent = BorderLayer.BorderContent(border.color)
    addFullSizeSublayer(borderLayer, corners: .host)

    if isNew, nativeBorder.isAnimating {
      borderLayer.takeOverAnimations(from: nativeBorder)
    }
  }

  private func makeBorderLayer(along edge: BorderLayer.HostEdge) -> BorderLayer {
    let borderLayer = BorderLayer(hostEdge: edge)
    borderLayer.zPosition = Constants.borderZPosition
    borderLayer.contentsScale = contentsScale
    borderLayer.hostObservation = observe(\.contentsScale) { [weak borderLayer] layer, _ in
      borderLayer?.contentsScale = layer.contentsScale
    }
    borderLayer.onAnimationEnd = { [weak self] in self?.updateBorder() }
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
