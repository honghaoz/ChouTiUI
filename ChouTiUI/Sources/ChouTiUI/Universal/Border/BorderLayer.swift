//
//  BorderLayer.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 3/22/22.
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

import Foundation
import QuartzCore

import ChouTi

/// A layer that can render a border.
public final class BorderLayer: CALayer {

  /// Border width for the border. The default value is 1.
  override public var borderWidth: CGFloat {
    didSet {
      if borderWidth != oldValue {
        setNeedsLayout()
      }
    }
  }

  /// Unsupported. Use `borderContent` instead.
  override public var borderColor: CGColor? {
    get {
      return super.borderColor
    }
    set { // swiftlint:disable:this unused_setter_value
      ChouTi.assertFailure("borderColor is not supported on BorderLayer, use borderContent instead.")
    }
  }

  /// Unsupported. Use `borderMask` instead.
  override public var cornerRadius: CGFloat {
    get {
      return super.cornerRadius
    }
    set {
      guard hostEdge != nil else {
        ChouTi.assertFailure("cornerRadius is not supported on BorderLayer, use borderMask instead.")
        return
      }
      super.cornerRadius = newValue
    }
  }

  override public var contentsScale: CGFloat {
    didSet {
      if contentsScale != oldValue {
        setNeedsLayout()
      }
    }
  }

  // MARK: - Border Content

  /// The content of the border.
  public enum BorderContent: Equatable {

    /// A solid color border.
    case color(_ color: Color)

    /// A gradient color border.
    case gradient(_ gradient: GradientColor)

    /// A custom layer as the border content.
    ///
    /// The layer will be added to the border layer as a sublayer.
    /// The layer's frame will be set to the border layer's bounds adjusted by the border mask's offset.
    ///
    /// The layer's delegate should be nil. If you want to use a view as the border content, you should wrap the view's
    /// layer in a CALayer and use the wrapper layer as the border content.
    case layer(_ layer: CALayer)

    public static func == (lhs: BorderContent, rhs: BorderContent) -> Bool {
      switch (lhs, rhs) {
      case (.color(let lhsColor), .color(let rhsColor)):
        return lhsColor == rhsColor
      case (.gradient(let lhsGradient), .gradient(let rhsGradient)):
        return lhsGradient == rhsGradient
      case (.layer(let lhsLayer), .layer(let rhsLayer)):
        return lhsLayer === rhsLayer
      case (.color, _),
           (.gradient, _),
           (.layer, _):
        return false
      }
    }
  }

  /// The content of the border. The default value is a solid black color border.
  public var borderContent: BorderContent = .color(.black) {
    didSet {
      if borderContent != oldValue {
        setNeedsLayout()
      }
    }
  }

  /// The layer that the mask cuts the border from, `nil` when the layer's own border shows the content.
  private var contentLayer: CALayer? {
    didSet {
      if contentLayer !== oldValue {
        oldValue?.removeFromSuperlayer()
      }
    }
  }

  /// The content layer for `BorderContent.color` and `BorderContent.gradient`.
  private lazy var fillLayer = BaseCALayer()

  // MARK: - Border Mask

  /// The mask of the border.
  public enum BorderMask: Equatable {

    /// A corner radius border.
    ///
    /// - Parameters:
    ///   - cornerRadius: The corner radius in points.
    ///   - cornerCurve: The corner curve of the border. The default value is `continuous`.
    ///   - offset: The offset of the border in points. Positive value to make the border outward/bigger, negative value
    ///     to make the border inward/smaller. The default value is `0`.
    case cornerRadius(_ cornerRadius: CGFloat, cornerCurve: CALayerCornerCurve = .continuous, offset: CGFloat = 0)

    /// A shape border.
    ///
    /// - Parameters:
    ///   - shape: The shape of the border. If the offset is not 0, the shape should be preferably an `OffsetableShape`.
    ///   - offset: The offset of the border in points. Positive value to make the border outward/bigger, negative value
    ///     to make the border inward/smaller. The default value is 0.
    case shape(_ shape: any Shape, offset: CGFloat = 0)

    fileprivate var offset: CGFloat {
      switch self {
      case .cornerRadius(_, _, let offset),
           .shape(_, let offset):
        return offset
      }
    }

    public static func == (lhs: BorderMask, rhs: BorderMask) -> Bool {
      switch (lhs, rhs) {
      case (.cornerRadius(let lhsCornerRadius, let lhsCornerCurve, let lhsOffset), .cornerRadius(let rhsCornerRadius, let rhsCornerCurve, let rhsOffset)):
        return lhsCornerRadius == rhsCornerRadius && lhsCornerCurve == rhsCornerCurve && lhsOffset == rhsOffset
      case (.shape(let lhsShape, let lhsOffset), .shape(let rhsShape, let rhsOffset)):
        return lhsShape.isEqual(to: rhsShape) && lhsOffset == rhsOffset
      case (.cornerRadius, .shape),
           (.shape, .cornerRadius):
        return false
      }
    }
  }

  /// The mask of the border. The default value is a zero corner radius border.
  public var borderMask: BorderMask = .cornerRadius(0) {
    didSet {
      if borderMask != oldValue {
        setNeedsLayout()
      }
    }
  }

  // MARK: - Host Edge

  /// The edge of the host layer, the layer that `CALayer.border` adds the border layer to.
  enum HostEdge {

    /// The host layer's round corners, which the border layer has too, see `FullSizeLayerTracker.Corners.host`.
    ///
    /// - Parameter isClipped: Whether the host layer clips its sublayers at the edge.
    case corners(isClipped: Bool)

    /// The shape that the host layer is cut to.
    case shape(_ shape: any Shape)
  }

  /// The edge that the border is inside of. It takes the place of `borderMask`.
  ///
  /// When the host layer cuts its sublayers at the edge, the border runs past it, so that only the host layer cuts it.
  /// Cut twice, the pixels along the edge would let the host layer's background through.
  var hostEdge: HostEdge? {
    didSet {
      setNeedsLayout()
    }
  }

  /// Keeps the border layer in line with the host layer.
  var hostObservation: NSKeyValueObservation?

  /// Makes a border layer that is inside of its host layer's edge.
  ///
  /// - Parameter hostEdge: The edge of the host layer.
  convenience init(hostEdge: HostEdge) {
    self.init()
    self.hostEdge = hostEdge
    super.borderColor = Color.clear.cgColor // the ring layer has the border
  }

  // MARK: - Initialization

  override public init() {
    super.init()

    // turn off implicit animations
    self.strongDelegate = CALayer.DisableImplicitAnimationDelegate.shared

    borderWidth = Constants.defaultBorderWidth
  }

  override public init(layer: Any) {
    super.init(layer: layer)
    hostEdge = (layer as? BorderLayer)?.hostEdge // a presentation layer gets the corner radius on screen too
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - Hit Testing

  override public func hitTest(_ p: CGPoint) -> CALayer? {
    // the border is a part of the host layer then, as a native border is
    hostEdge == nil ? super.hitTest(p) : nil
  }

  // MARK: - Layout

  override public func layoutSublayers() {
    super.layoutSublayers()

    if let hostEdge {
      updateRingLayer(hostEdge: hostEdge)
      return
    }

    switch (borderContent, borderMask) {
    case (.color(let color), .cornerRadius(let cornerRadius, let cornerCurve, let offset)) where usesNativeBorderOffset:
      setOwnBorder(color: color, cornerRadius: cornerRadius, cornerCurve: cornerCurve, offset: offset)
      contentLayer = nil
      mask = nil
    default:
      // clear, since the own border has the same width
      setOwnBorder(color: .clear, cornerRadius: 0, cornerCurve: .continuous, offset: 0)
      updateContentLayer()
      updateMaskLayer()
    }
  }

  // MARK: - Host Border

  /// Updates the layer that draws the border along the host layer's edge.
  ///
  /// It's the content layer for a solid color, so that the common border needs no mask. For another content, it's the mask.
  private func updateRingLayer(hostEdge: HostEdge) {
    let ringLayer: RingLayer
    let expansion: CGFloat
    let corners: FullSizeLayerTracker.Corners
    switch hostEdge {
    case .corners(let isClipped):
      expansion = isClipped ? Constants.hostEdgeExpansion : 0
      corners = .host
      ringLayer = self.ringLayer as? CornersRingLayer ?? CornersRingLayer()
      ringLayer.ringWidth = borderWidth + expansion
    case .shape(let shape):
      expansion = 0
      corners = .own
      let shapeRingLayer = self.ringLayer as? ShapeRingLayer ?? ShapeRingLayer(cutsOuterHalf: false)
      shapeRingLayer.ringWidth = borderWidth
      shapeRingLayer.outerPath = { shape.path(in: $0) }
      ringLayer = shapeRingLayer
    }
    ringLayer.contentsScale = contentsScale

    if case .color(let color) = borderContent {
      ringLayer.ringColor = color.cgColor
      mask = nil
      addFullSizeSublayer(ringLayer, expandedBy: expansion, corners: corners)
      contentLayer = ringLayer
    } else {
      ringLayer.ringColor = Color.black.cgColor
      updateContentLayer()
      setFullSizeMask(ringLayer, expandedBy: expansion, corners: corners)
    }
  }

  /// The layer that draws the border along the host layer's edge. `nil` when it has to be made, since a content layer can't
  /// become the mask or the other way around.
  private var ringLayer: RingLayer? {
    if case .color = borderContent {
      return contentLayer as? RingLayer
    } else {
      return mask as? RingLayer
    }
  }

  /// Animates the border along with the host layer's shape.
  ///
  /// - Parameters:
  ///   - fromPath: Returns the path of the shape to start from, for a size. If `nil`, it starts from the shape on screen.
  ///   - toPath: Returns the path of the shape to end at, for a size.
  ///   - timing: The timing of the animation.
  func animateHostShape(from fromPath: ((CGSize) -> CGPath)?, to toPath: @escaping (CGSize) -> CGPath, timing: AnimationTiming) {
    if let hostEdge, needsLayout() {
      updateRingLayer(hostEdge: hostEdge) // the shape can be new
    }
    (ringLayer as? ShapeRingLayer)?.animateSizedPath(from: fromPath, to: toPath, timing: timing)
  }

  // MARK: - Helpers

  #if DEBUG
  /// Test override for `usesNativeBorderOffset`.
  fileprivate var testUsesNativeBorderOffset: Bool?
  #endif

  /// Whether to use the native "borderOffset" property for border.
  fileprivate var usesNativeBorderOffset: Bool {
    #if DEBUG
    if let testUsesNativeBorderOffset {
      return testUsesNativeBorderOffset
    }
    #endif

    if #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
      return true // CALayer supports native "borderOffset" property since macOS 15, iOS 18, tvOS 18, visionOS 2.0
    } else {
      return false
    }
  }

  /// Sets the border that Core Animation draws for the layer, with the layer's `borderWidth`.
  ///
  /// - Parameters:
  ///   - color: The color of the border.
  ///   - cornerRadius: The corner radius of the border.
  ///   - cornerCurve: The corner curve of the border.
  ///   - offset: The offset of the border.
  private func setOwnBorder(color: Color, cornerRadius: CGFloat, cornerCurve: CALayerCornerCurve, offset: CGFloat) {
    super.borderColor = color.cgColor
    super.cornerRadius = cornerRadius
    self.cornerCurve = cornerCurve
    if #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
      self.borderOffset = offset
    }
  }

  /// How far the content reaches past the layer's bounds, to be under a border with a positive offset. Under a border along
  /// the host layer's edge, it reaches past the edge, so that its own edge doesn't cut the border too.
  private var contentExpansion: CGFloat {
    hostEdge == nil ? max(0, borderMask.offset) : Constants.hostEdgeExpansion
  }

  private func updateContentLayer() {
    let contentLayer: CALayer
    switch borderContent {
    case .color(let color):
      fillLayer.background = .color(color)
      contentLayer = fillLayer
    case .gradient(let gradient):
      fillLayer.background = .gradient(gradient)
      contentLayer = fillLayer
    case .layer(let layer):
      disableImplicitAnimations(of: layer)
      contentLayer = layer
    }

    contentLayer.contentsScale = contentsScale
    addFullSizeSublayer(contentLayer, expandedBy: contentExpansion)
    self.contentLayer = contentLayer
  }

  private func disableImplicitAnimations(of layer: CALayer) {
    if layer.delegate == nil {
      layer.strongDelegate = CALayer.DisableImplicitAnimationDelegate.shared
    } else if layer.strongDelegate !== CALayer.DisableImplicitAnimationDelegate.shared {
      ChouTi.assertFailure("border content layer's delegate should be nil", metadata: [
        "layer": "\(layer)",
        "layer.delegate": String(describing: layer.delegate),
      ])
    }
  }

  private func updateMaskLayer() {
    switch borderMask {
    case .cornerRadius(let cornerRadius, let cornerCurve, let offset):
      let maskLayer = mask as? BaseCALayer ?? BaseCALayer()
      maskLayer.contentsScale = contentsScale
      maskLayer.borderWidth = borderWidth
      maskLayer.cornerCurve = cornerCurve
      if usesNativeBorderOffset, #available(macOS 15.0, iOS 18.0, tvOS 18.0, visionOS 2.0, *) {
        maskLayer.cornerRadius = cornerRadius
        maskLayer.borderOffset = offset
        setFullSizeMask(maskLayer)
      } else {
        // a border can't be offset on these systems, so the mask layer has the size and the corners of the offset border
        maskLayer.cornerRadius = max(0, cornerRadius + offset)
        setFullSizeMask(maskLayer, expandedBy: offset)
      }

    case .shape(let shape, let offset):
      let maskLayer = mask as? ShapeRingLayer ?? ShapeRingLayer()
      maskLayer.contentsScale = contentsScale
      maskLayer.ringWidth = borderWidth
      setFullSizeMask(maskLayer, expandedBy: contentExpansion)
      maskLayer.outerPath = { [contentExpansion] maskBounds in
        let bounds = maskBounds.expanded(by: -contentExpansion)
        if let shape = shape as? any OffsetableShape {
          return shape.path(in: bounds, offset: offset)
        } else {
          return shape.path(in: bounds.expanded(by: offset))
        }
      }
    }
  }

  // TODO: support animations
  // public func animate() {}

  // MARK: - Constants

  private enum Constants {

    static let defaultBorderWidth: CGFloat = 1

    /// How far a layer runs past the host layer's edge when another layer cuts it there. It covers the pixels along the edge
    /// at any scale.
    static let hostEdgeExpansion: CGFloat = 1
  }
}

// MARK: - Testing

#if DEBUG

extension BorderLayer.Test {

  var usesNativeBorderOffset: Bool {
    get {
      (self.host as! BorderLayer).usesNativeBorderOffset // swiftlint:disable:this force_cast
    }
    set {
      (self.host as! BorderLayer).testUsesNativeBorderOffset = newValue // swiftlint:disable:this force_cast
    }
  }
}

#endif

// MARK: - RingLayer

/// A layer that draws a ring along the inside of its edge.
private protocol RingLayer: CALayer {

  /// The width of the ring.
  var ringWidth: CGFloat { get set }

  var ringColor: CGColor? { get set }
}

/// A layer that draws a ring along its round corners.
private final class CornersRingLayer: BaseCALayer, RingLayer {

  var ringWidth: CGFloat {
    get { borderWidth }
    set { borderWidth = newValue }
  }

  var ringColor: CGColor? {
    get { borderColor }
    set { borderColor = newValue }
  }
}

/// A layer that draws a ring along the inside of a path. The path follows the layer's size.
private final class ShapeRingLayer: BaseCAShapeLayer, RingLayer {

  /// Returns the outer edge of the ring for the bounds of the layer.
  var outerPath: (CGRect) -> CGPath = { CGPath(rect: $0, transform: nil) } {
    didSet {
      updateSizedPaths()
    }
  }

  var ringWidth: CGFloat = 0 {
    didSet {
      lineWidth = 2 * ringWidth // the line is centered on the path, and the mask cuts off its outer half
    }
  }

  var ringColor: CGColor? {
    get { strokeColor }
    set { strokeColor = newValue }
  }

  override var contentsScale: CGFloat {
    didSet {
      mask?.contentsScale = contentsScale
    }
  }

  /// Makes a ring layer.
  ///
  /// - Parameter cutsOuterHalf: Whether the layer cuts off the outer half of the line. Pass `false` when another layer cuts
  ///   it along the same path.
  init(cutsOuterHalf: Bool = true) {
    super.init()

    fillColor = nil
    strokeColor = Color.black.cgColor

    // order matters here, the layer's own path comes before the mask, which observes the layer's properties, so that
    // the interceptor only changes this layer's class instead of `CALayer`'s methods, see `InstanceMethodInterceptor`
    updateSizedPaths()
    if cutsOuterHalf {
      setFullSizeMask(BaseCAShapeLayer())
      updateSizedPaths()
    }
  }

  override init(layer: Any) {
    super.init(layer: layer)
  }

  private func updateSizedPaths() {
    let sizedPath = { [outerPath] size in outerPath(CGRect(origin: .zero, size: size)) }
    self.sizedPath = sizedPath
    (mask as? BaseCAShapeLayer)?.sizedPath = sizedPath
  }
}
