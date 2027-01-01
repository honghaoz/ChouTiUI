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

    init(_ color: UnifiedColor) {
      switch color {
      case .color(let color):
        self = .color(color)
      case .gradient(let gradient):
        self = .gradient(gradient)
      }
    }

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
    ///
    /// - Parameter pathTracker: The tracker that makes the path of the shape.
    case shape(_ pathTracker: SizedPathTracker)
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

    if hostEdge != nil {
      updateRing()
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

  /// The ring that draws the border along the host layer's edge.
  private var ring: BorderRing?

  /// Whether the ring is the mask of the content. Otherwise, the ring has the solid color of the content itself, so that
  /// the common border needs no mask.
  private var isRingMask: Bool = false

  /// Whether the border along the host layer's edge is animating.
  var isAnimating: Bool {
    ring?.isAnimating == true
  }

  /// The solid color on screen while it's animating, otherwise `nil`.
  var animatingColor: Color? {
    isRingMask ? nil : ring?.animatingColor
  }

  /// Called when an animation of the border along the host layer's edge ends or is removed.
  var onAnimationEnd: (() -> Void)?

  /// Animates the border along the host layer's edge.
  ///
  /// - Parameters:
  ///   - solidColor: The solid color on screen. If `nil`, the current color is used.
  ///   - color: The color to animate to.
  ///   - width: The width to animate to, from the one on screen.
  ///   - timing: The timing of the animation.
  func animate(from solidColor: Color?, to color: UnifiedColor, width: CGFloat, timing: AnimationTiming) {
    updateRing()

    switch (borderContent, color) {
    case (.color(let fromColor), .color(let toColor)) where !isRingMask:
      ring?.animateColor(from: solidColor ?? fromColor, to: toColor, timing: timing)
    case (.color(let fromColor), .gradient) where !isRingMask:
      updateRing(isMask: true)
      fillLayer.animateBackground(from: .color(solidColor ?? fromColor), to: color, timing: timing)
    default:
      if isAnimating || borderContent != BorderContent(color) {
        fillLayer.animateBackground(to: color, timing: timing)
      }
    }
    borderContent = BorderContent(color)

    borderWidth = width
    ring?.animateWidth(to: ringWidth, timing: timing, completion: { [weak self] in self?.onAnimationEnd?() })
  }

  /// Moves the running animations of the host layer's native border to this border, which takes its place.
  ///
  /// - Parameter nativeBorder: The host layer's native border.
  func takeOverAnimations(from nativeBorder: BorderRing) {
    updateRing()
    ring?.takeOverAnimations(from: nativeBorder, includesColor: !isRingMask, completion: { [weak self] in self?.onAnimationEnd?() })
  }

  /// Updates the ring for the host layer's edge and the content. Running animations go on.
  private func updateRing() {
    if case .color = borderContent {
      updateRing(isMask: isRingMask && isAnimating) // a gradient can be animating to the solid color
    } else {
      updateRing(isMask: true)
    }
  }

  private func updateRing(isMask: Bool) {
    guard let hostEdge else {
      return
    }
    isRingMask = isMask

    let color: Color
    if case .color(let solidColor) = borderContent, !isMask {
      color = solidColor
    } else {
      color = .black
    }

    // a content layer can't become the mask or the other way around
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
    ring.set(width: ringWidth, color: color.cgColor)
    self.ring = ring

    if isMask {
      updateContentLayer()
      setFullSizeMask(ring.layer, expandedBy: ringExpansion, corners: corners)
    } else {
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
    borderWidth + ringExpansion
  }

  /// How far the ring runs past the host layer's edge.
  private var ringExpansion: CGFloat {
    if case .corners(isClipped: true) = hostEdge {
      return Constants.hostEdgeExpansion
    } else {
      return 0
    }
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
      BorderRing(strokeOf: maskLayer).set(width: borderWidth, color: Color.black.cgColor)
      setFullSizeMask(maskLayer, expandedBy: contentExpansion)
      maskLayer.setOuterPath { [contentExpansion] size in
        let bounds = CGRect(origin: .zero, size: size).expanded(by: -contentExpansion)
        if let shape = shape as? any OffsetableShape {
          return shape.path(in: bounds, offset: offset)
        } else {
          return shape.path(in: bounds.expanded(by: offset))
        }
      }
    }
  }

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

// MARK: - Ring Layers

/// A layer that draws a ring along its round corners.
private final class CornersRingLayer: BaseCALayer {}

/// A layer that draws a ring along the inside of its path.
///
/// Another layer cuts off the ring's outer half: the layer that the ring is in, along the same path, or the ring layer's
/// own mask, see `setOuterPath(_:)`.
private final class ShapeRingLayer: BaseCAShapeLayer {

  /// The tracker that the layer gets its path from, when it doesn't keep a path of its own.
  var pathTracker: SizedPathTracker? {
    didSet {
      guard pathTracker !== oldValue else {
        return
      }
      oldValue?.removePathLayer(self)
      pathTracker?.addPathLayer(self)
    }
  }

  override var contentsScale: CGFloat {
    didSet {
      mask?.contentsScale = contentsScale
    }
  }

  override init() {
    super.init()

    fillColor = nil
  }

  override init(layer: Any) {
    super.init(layer: layer)
  }

  /// Makes the layer keep a path of its own, and cut off the ring's outer half along it.
  ///
  /// - Parameter outerPath: Returns the outer edge of the ring for the size of the layer.
  func setOuterPath(_ outerPath: @escaping (CGSize) -> CGPath) {
    // order matters here, the layer's own path comes before the mask, which observes the layer's properties, so that
    // the interceptor only changes this layer's class instead of `CALayer`'s methods, see `InstanceMethodInterceptor`
    sizedPath = outerPath
    if mask == nil {
      let maskLayer = BaseCAShapeLayer()
      maskLayer.contentsScale = contentsScale
      setFullSizeMask(maskLayer)
      sizedPathTracker?.addPathLayer(maskLayer)
    }
  }
}
