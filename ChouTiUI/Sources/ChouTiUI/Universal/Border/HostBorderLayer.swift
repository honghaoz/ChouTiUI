//
//  HostBorderLayer.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 1/1/27.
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

/// A border that `CALayer.border` adds to a layer, the host layer, when the layer's own `borderColor` and `borderWidth`
/// can't show it.
///
/// The border is along the inside of the host layer's edge. When the host layer cuts its sublayers at the edge, the
/// border runs past it, so that only the host layer cuts it. Cut twice, the pixels along the edge would let the host
/// layer's background through.
final class HostBorderLayer: BaseCALayer {

  /// The edge of the host layer.
  enum HostEdge {

    /// The host layer's round corners, which this layer has too, see `FullSizeLayerTracker.Corners.host`.
    ///
    /// - Parameter isClipped: Whether the host layer clips its sublayers at the edge.
    case corners(isClipped: Bool)

    /// The shape that the host layer is cut to.
    ///
    /// - Parameter pathTracker: The tracker that makes the path of the shape.
    case shape(_ pathTracker: SizedPathTracker)
  }

  private var hostEdge: HostEdge = .corners(isClipped: false)
  private var color: UnifiedColor = .color(.black)
  private var width: CGFloat = 0

  /// Keeps the layer in line with the host layer.
  var hostObservation: NSKeyValueObservation?

  override var contentsScale: CGFloat {
    didSet {
      if contentsScale != oldValue {
        setNeedsLayout()
      }
    }
  }

  /// Shows a border without an animation. Running animations go on.
  ///
  /// - Parameters:
  ///   - border: The border to show.
  ///   - hostEdge: The edge that the border is inside of.
  func show(_ border: Border, along hostEdge: HostEdge) {
    self.hostEdge = hostEdge
    color = border.color
    width = border.width
    setNeedsLayout()
  }

  override func layoutSublayers() {
    super.layoutSublayers()

    updateRing()
  }

  override func hitTest(_ p: CGPoint) -> CALayer? {
    nil // the border is a part of the host layer, as a native border is
  }

  // MARK: - Animations

  /// Whether the border is animating.
  var isAnimating: Bool {
    ring?.isAnimating == true
  }

  /// The solid color on screen while it's animating, otherwise `nil`.
  var animatingColor: Color? {
    isRingMask ? nil : ring?.animatingColor
  }

  /// Called when an animation ends or is removed.
  var onAnimationEnd: (() -> Void)?

  /// Animates the border.
  ///
  /// - Parameters:
  ///   - solidColor: The solid color on screen. If `nil`, the current color is used.
  ///   - border: The border to animate to. The width animates from the one on screen.
  ///   - timing: The timing of the animation.
  func animate(from solidColor: Color?, to border: Border, timing: AnimationTiming) {
    updateRing()

    switch (color, border.color) {
    case (.color(let fromColor), .color(let toColor)) where !isRingMask:
      ring?.animateColor(from: solidColor ?? fromColor, to: toColor, timing: timing)
    case (.color(let fromColor), .gradient) where !isRingMask:
      updateRing(isMask: true)
      fillLayer.animateBackground(from: .color(solidColor ?? fromColor), to: border.color, timing: timing)
    default:
      if isAnimating || color != border.color {
        fillLayer.animateBackground(to: border.color, timing: timing)
      }
    }

    color = border.color
    width = border.width
    setNeedsLayout()
    ring?.animateWidth(to: ringWidth, timing: timing, completion: { [weak self] in self?.onAnimationEnd?() })
  }

  /// Moves the running animations of the host layer's native border to this border, which takes its place.
  ///
  /// - Parameter nativeBorder: The host layer's native border.
  func takeOverAnimations(from nativeBorder: BorderRing) {
    updateRing()
    ring?.takeOverAnimations(from: nativeBorder, includesColor: !isRingMask, completion: { [weak self] in self?.onAnimationEnd?() })
  }

  // MARK: - Ring

  /// The ring along the host layer's edge.
  private var ring: BorderRing?

  /// Whether the ring is the mask of the fill layer. Otherwise, the ring has the solid color itself, so that the common
  /// border needs no mask.
  private var isRingMask: Bool = false

  /// The layer with the color that the ring cuts the border from.
  private lazy var fillLayer = BaseCALayer()

  /// The only sublayer, either the fill layer or the layer of the ring.
  private var contentLayer: CALayer? {
    didSet {
      if contentLayer !== oldValue {
        oldValue?.removeFromSuperlayer()
      }
    }
  }

  /// Updates the ring for the host layer's edge and the color. Running animations go on.
  private func updateRing() {
    switch color {
    case .color:
      updateRing(isMask: isRingMask && isAnimating) // a gradient can be animating to the solid color
    case .gradient:
      updateRing(isMask: true)
    }
  }

  private func updateRing(isMask: Bool) {
    isRingMask = isMask

    // a sublayer can't become the mask or the other way around
    let oldRing = ring
    let reusableLayer = isMask ? mask : contentLayer
    let ring: BorderRing
    let corners: FullSizeLayerTracker.Corners
    switch hostEdge {
    case .corners:
      corners = .host
      ring = BorderRing(nativeBorderOf: reusableLayer as? CornersRingLayer ?? CornersRingLayer())
    case .shape(let pathTracker):
      corners = .own
      let shapeRingLayer = reusableLayer as? ShapeRingLayer ?? ShapeRingLayer()
      shapeRingLayer.pathTracker = pathTracker
      ring = BorderRing(strokeOf: shapeRingLayer)
    }
    ring.layer.contentsScale = contentsScale
    self.ring = ring

    if isMask {
      ring.set(width: ringWidth, color: Color.black.cgColor)
      setFullSizeMask(ring.layer, expandedBy: ringExpansion, corners: corners)

      fillLayer.background = color
      fillLayer.contentsScale = contentsScale
      addFullSizeSublayer(fillLayer, expandedBy: Constants.expansion) // so that its own edge doesn't cut the border too
      contentLayer = fillLayer
    } else {
      ring.set(width: ringWidth, color: color.solidColor?.cgColor)
      mask = nil
      addFullSizeSublayer(ring.layer, expandedBy: ringExpansion, corners: corners)
      contentLayer = ring.layer
    }

    if let oldRing, oldRing.layer !== ring.layer {
      ring.takeOverAnimations(from: oldRing, includesColor: !isMask, completion: { [weak self] in self?.onAnimationEnd?() })
    }
  }

  /// The width of the ring, with the part that runs past the host layer's edge.
  private var ringWidth: CGFloat {
    width + ringExpansion
  }

  /// How far the ring runs past the host layer's edge.
  private var ringExpansion: CGFloat {
    if case .corners(isClipped: true) = hostEdge {
      return Constants.expansion
    } else {
      return 0
    }
  }

  // MARK: - Constants

  private enum Constants {

    /// How far a layer runs past the host layer's edge when another layer cuts it there. It covers the pixels along the
    /// edge at any scale.
    static let expansion: CGFloat = 1
  }
}

// MARK: - Ring Layers

/// A layer that draws a ring along its round corners.
private final class CornersRingLayer: BaseCALayer {}

/// A layer that draws a ring along the inside of the host layer's shape. The host layer cuts off the ring's outer half.
private final class ShapeRingLayer: BaseCAShapeLayer {

  /// The tracker that the layer gets its path from.
  var pathTracker: SizedPathTracker? {
    didSet {
      guard pathTracker !== oldValue else {
        return
      }
      oldValue?.removePathLayer(self)
      pathTracker?.addPathLayer(self)
    }
  }

  override init() {
    super.init()

    fillColor = nil
  }

  override init(layer: Any) {
    super.init(layer: layer)
  }
}
