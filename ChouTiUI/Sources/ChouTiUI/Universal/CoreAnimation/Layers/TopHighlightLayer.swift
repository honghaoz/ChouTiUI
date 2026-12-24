//
//  TopHighlightLayer.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/6/26.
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

/// A layer that draws a thin bright line along the top edge of a rounded rectangle that fills it, as if light falls on
/// the edge.
///
/// The line is 1 point tall and follows the top corners. It's white, and on iOS 26, macOS 26 and later it's brighter
/// than white on a display with high dynamic range. Add the layer to a view's layer with `add(to:)` to light up the
/// view's top edge.
///
/// Example:
/// ```swift
/// let highlightLayer = TopHighlightLayer()
/// highlightLayer.topCornerRadius = 12
/// highlightLayer.add(to: view.layer)
/// ```
open class TopHighlightLayer: BaseCAShapeLayer {

  /// The radius of the top corners that the line follows.
  ///
  /// The default value is 0.
  open var topCornerRadius: CGFloat = 0 {
    didSet {
      if topCornerRadius != oldValue {
        path = Self.path(size: pathSize ?? bounds.size, cornerRadius: topCornerRadius)
      }
    }
  }

  /// The size that the line was last made for.
  private var pathSize: CGSize?

  /// Whether the size got an animation that the line doesn't have yet.
  private var hasNewSizeAnimation = false

  override public init() {
    super.init()

    setUp()
  }

  override public init(layer: Any) {
    super.init(layer: layer)

    if let layer = layer as? TopHighlightLayer {
      topCornerRadius = layer.topCornerRadius
    }
  }

  private func setUp() {
    // the rounded rectangles run past the bottom edge, so their bottom corners don't show
    masksToBounds = true
    fillRule = .evenOdd
    fillColor = Self.color()
    if #available(iOS 26.0, macOS 26.0, tvOS 26.0, visionOS 26.0, *) {
      preferredDynamicRange = .high
    }
  }

  /// Adds the layer above a layer's sublayers, at its size.
  ///
  /// The layer keeps the host layer's size, and the line follows when the size animates. On macOS, the line is along the
  /// top edge whether the host's view is flipped or not. To take the layer away, call `removeFromSuperlayer()` on it.
  ///
  /// - Parameter hostLayer: The layer to light up the top edge of.
  open func add(to hostLayer: CALayer) {
    // above the host layer's sublayers, which are at 0, such as the layers of a view's subviews
    zPosition = Constants.zPosition

    if superlayer !== hostLayer {
      // leave the resize of the previous host layer
      removeAnimation(forKey: Constants.pathKey)
      pathSize = nil
    }
    hostLayer.addFullSizeSublayer(self)
    updatePath()
  }

  override open func add(_ animation: CAAnimation, forKey key: String?) {
    super.add(animation, forKey: key)

    // the animation can come after a layout that already moved the line to the new size
    if let keyPath = (animation as? CABasicAnimation)?.keyPath, keyPath.hasPrefix("bounds.size") {
      hasNewSizeAnimation = true
      setNeedsLayout()
    }
  }

  override open func layoutSublayers() {
    super.layoutSublayers()

    #if os(macOS)
    // the path goes down from the top edge, so the layer's y-axis goes down, also in an unflipped view whose y-axis goes up
    let isHostFlipped = superlayer?.contentsAreFlipped() ?? true
    if isGeometryFlipped == isHostFlipped {
      isGeometryFlipped = !isHostFlipped
    }
    #endif

    updatePath()
  }

  /// Updates the line to the layer's size, with an animation like the size's when the size animates.
  private func updatePath() {
    let oldSize = pathSize
    pathSize = bounds.size
    let path = Self.path(size: bounds.size, cornerRadius: topCornerRadius)

    if let oldSize, oldSize != bounds.size || hasNewSizeAnimation, let animation = sizeAnimation()?.copy() as? CABasicAnimation {
      animation.keyPath = Constants.pathKey
      animation.isAdditive = false
      // the line on screen, or the line at the old size when the layer isn't on screen yet
      animation.fromValue = presentation()?.path ?? Self.path(size: oldSize, cornerRadius: topCornerRadius)
      animation.toValue = path
      animation.byValue = nil
      add(animation, forKey: Constants.pathKey)
    }
    hasNewSizeAnimation = false

    self.path = path
  }

  /// Returns the path of the line.
  ///
  /// The line is the part of a rounded rectangle that the same rectangle 1 point lower doesn't cover. Both rectangles
  /// run past the bottom edge by more than their corner radius, so the line is only along the top edge and the top corners.
  /// The path has the same elements at any size, so it can animate from one size to another, also from no width.
  ///
  /// - Parameters:
  ///   - size: The size of the layer.
  ///   - cornerRadius: The radius of the top corners.
  /// - Returns: The path, to fill with the even-odd rule.
  static func path(size: CGSize, cornerRadius: CGFloat) -> CGPath {
    let shape = Rectangle(cornerRadius: cornerRadius)
    // a rounded rectangle with no width has no path, so the rectangles stay a bit wider, which the layer's bounds cut
    let width = max(size.width, Constants.minimumWidth)
    let rect = CGRect(x: 0, y: 0, width: width, height: size.height + 2 * cornerRadius + Constants.lineHeight)
    let path = CGMutablePath()
    path.addPath(shape.path(in: rect))
    path.addPath(shape.path(in: rect.offsetBy(dx: 0, dy: Constants.lineHeight)))
    return path
  }

  /// Returns the color of the line.
  ///
  /// - Parameter allowsHighDynamicRange: Whether the color can be brighter than white, on a system that supports it.
  /// - Returns: A color brighter than white when it's allowed and the system supports it, otherwise white.
  static func color(allowsHighDynamicRange: Bool = true) -> CGColor {
    if allowsHighDynamicRange,
       #available(iOS 26.0, macOS 26.0, tvOS 26.0, visionOS 26.0, *),
       let colorSpace = CGColorSpace(name: CGColorSpace.extendedLinearSRGB),
       let color = CGColor(
         headroom: Constants.headroom,
         colorSpace: colorSpace,
         red: CGFloat(Constants.headroom),
         green: CGFloat(Constants.headroom),
         blue: CGFloat(Constants.headroom),
         alpha: 1
       )
    {
      return color
    }
    return CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
  }

  // MARK: - Constants

  private enum Constants {

    /// The height of the line.
    static let lineHeight: CGFloat = 1

    /// The smallest width of the rounded rectangles that make the line.
    static let minimumWidth: CGFloat = 1

    /// How many times brighter than white the line is on a display with high dynamic range.
    static let headroom: Float = 2

    /// The z position that keeps the layer above its host layer's sublayers.
    static let zPosition: CGFloat = 1000

    /// The key of the line's path, for its animation.
    static let pathKey = "path"
  }
}
