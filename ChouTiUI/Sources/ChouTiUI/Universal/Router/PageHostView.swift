//
//  PageHostView.swift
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

/// A view that shows a page with rounded corners and a shadow, and the shadow of a bar over the top of the page.
///
/// A page is expected to be bigger than its corners and the shadow next to them, which is about 90 points a side for a
/// corner radius of 12. The shadow of a smaller page shrinks with it.
final class PageHostView: BaseView {

  private let pageView: View
  private let cornerRadius: CGFloat

  /// Shows the shadow around the page, but not under it, so that a page with a clear background doesn't show the shadow.
  ///
  /// The shadow is a small image whose middle stretches to the page's size, so it draws without an offscreen pass, and
  /// it follows the page when the page's size animates, such as in a rotation.
  private let shadowView = BaseView()

  /// Clips the page to the rounded corners, so that the shadow isn't clipped.
  private let clipView = BaseView()

  /// Shows the shadow of the bar over the top of the page.
  ///
  /// It's over the page and clipped with it, so it slides along with the page.
  private var barShadowView: BarShadowView?

  /// The height of the bar over the top of the page, whose shadow falls on the page, or `nil` for no shadow.
  var barShadowHeight: CGFloat? {
    didSet {
      guard barShadowHeight != oldValue else {
        return
      }

      if barShadowHeight != nil, barShadowView == nil {
        let barShadowView = BarShadowView()
        barShadowView.clippingBehavior = .never // for the shadow, which falls past the bar's bottom edge
        barShadowView.setContent {
          BarShadowNode(edge: .bottom)
        }
        barShadowView.setNeedsRefresh(animated: false)
        clipView.addSubview(barShadowView)
        self.barShadowView = barShadowView
      }
      barShadowView?.isHidden = barShadowHeight == nil
      setNeedsLayout()
    }
  }

  init(pageView: View, cornerRadius: CGFloat) {
    self.pageView = pageView
    self.cornerRadius = cornerRadius

    super.init(frame: .zero)

    let shadowLayer = shadowView.unsafeLayer
    shadowLayer.contents = Self.shadowImage(cornerRadius: cornerRadius)
    shadowLayer.contentsCenter = Self.shadowImageCenter(cornerRadius: cornerRadius)
    addSubview(shadowView)

    clipView.unsafeLayer.cornerRadius = cornerRadius
    clipView.unsafeLayer.cornerCurve = .continuous
    clipView.unsafeLayer.masksToBounds = true
    addSubview(clipView)
    clipView.addSubview(pageView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    clipView.frame = bounds
    if pageView.superview === clipView {
      pageView.frame = clipView.bounds
    }
    if let barShadowView, let barShadowHeight {
      barShadowView.frame = CGRect(x: 0, y: 0, width: clipView.bounds.width, height: barShadowHeight)
    }

    shadowView.frame = bounds.insetBy(dx: -Constants.shadowMargin, dy: -Constants.shadowMargin)
    // the image's corners keep their size only at the image's scale, which the window sets to the display's on a
    // display change
    shadowView.unsafeLayer.contentsScale = Constants.shadowImageScale
  }

  #if canImport(AppKit)
  override func viewDidChangeBackingProperties() {
    super.viewDidChangeBackingProperties()
    setNeedsLayout()
  }
  #endif

  #if canImport(UIKit)
  override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
    super.traitCollectionDidChange(previousTraitCollection)
    if previousTraitCollection?.displayScale != traitCollection.displayScale {
      setNeedsLayout()
    }
  }
  #endif

  /// Shows or hides the shadow.
  ///
  /// - Parameters:
  ///   - isVisible: Whether the shadow is visible.
  ///   - animated: Whether to fade the shadow, along with a slide of this view.
  func setShadowVisible(_ isVisible: Bool, animated: Bool) {
    let shadowLayer = shadowView.unsafeLayer
    let opacity: Float = isVisible ? 1 : 0
    guard shadowLayer.opacity != opacity else {
      return
    }

    guard animated else {
      PageTransition.stopFade(shadowLayer)
      shadowLayer.disableActions(for: "opacity") {
        shadowLayer.opacity = opacity
      }
      return
    }
    PageTransition.fade(shadowLayer, to: opacity, duration: PageTransition.slideDuration(distance: bounds.width), curve: .linear)
  }

  #if canImport(UIKit)
  /// Catches the shadow where it shows on screen, for a swipe of the page's push, which shows the shadow, or of its pop,
  /// which hides it.
  ///
  /// - Parameter isShowing: Whether the transition shows the shadow, or hides it.
  /// - Returns: How the shadow fades from where the transition starts to where it ends.
  func catchShadowForSwipe(isShowing: Bool) -> SwipeTrack {
    .catching(shadowView.unsafeLayer, opacity: isShowing ? (0, 1) : (1, 0))
  }
  #endif

  /// Lets the page's view go, so that another view can have it.
  func removePageView() {
    if pageView.superview === clipView {
      pageView.removeFromSuperview()
    }
  }

  // MARK: - Shadow Image

  /// The shadow images by the corner radius, which pages with the same corners share.
  private static var shadowImages: [CGFloat: CGImage] = [:]

  /// Returns the shadow image for a page's corner radius: the page's shape with the shadow around it, cut out under
  /// the page.
  ///
  /// The image has the shadow around a square page that is just big enough for the corners and the shadow next to them,
  /// plus one point between them, which stretches to the page's size.
  ///
  /// - Parameter cornerRadius: The page's corner radius.
  /// - Returns: The image.
  static func shadowImage(cornerRadius: CGFloat) -> CGImage? {
    if let image = shadowImages[cornerRadius] {
      return image
    }

    let side = shadowImageSide(cornerRadius: cornerRadius)
    let scale = Constants.shadowImageScale
    let pixelSide = Int((side * scale).rounded(.up))
    guard let context = CGContext(
      data: nil,
      width: pixelSide,
      height: pixelSide,
      bitsPerComponent: 8,
      bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
      return nil
    }
    context.scaleBy(x: scale, y: scale)

    let imageFrame = CGRect(x: 0, y: 0, width: side, height: side)
    let pageFrame = imageFrame.insetBy(dx: Constants.shadowMargin, dy: Constants.shadowMargin)
    let pagePath = Rectangle(cornerRadius: cornerRadius).path(in: pageFrame)

    // the page is drawn outside the image and only its shadow is moved in, so the cutout's smoothed edge clears the
    // shadow alone. a shadow's offset and blur are in pixels, whatever the context's scale
    let distance = 2 * side
    context.setShadow(
      offset: CGSize(width: distance * scale, height: 0),
      blur: Constants.shadowBlur * scale,
      color: CGColor(gray: 0, alpha: Constants.shadowOpacity)
    )
    context.translateBy(x: -distance, y: 0)
    context.addPath(pagePath)
    context.fillPath()
    context.translateBy(x: distance, y: 0)

    // cut the shadow out under the page
    context.setShadow(offset: .zero, blur: 0, color: nil)
    context.setBlendMode(.clear)
    context.addPath(pagePath)
    context.fillPath()

    let image = context.makeImage()
    shadowImages[cornerRadius] = image
    return image
  }

  /// Returns the side of the shadow image for a page's corner radius, in points.
  ///
  /// - Parameter cornerRadius: The page's corner radius.
  /// - Returns: The side.
  static func shadowImageSide(cornerRadius: CGFloat) -> CGFloat {
    2 * shadowImageCap(cornerRadius: cornerRadius) + 1
  }

  /// Returns the part of the shadow image that stretches: the point in the middle.
  ///
  /// - Parameter cornerRadius: The page's corner radius.
  /// - Returns: The part, in the unit coordinates of the image.
  private static func shadowImageCenter(cornerRadius: CGFloat) -> CGRect {
    let side = shadowImageSide(cornerRadius: cornerRadius)
    let cap = shadowImageCap(cornerRadius: cornerRadius)
    return CGRect(x: cap / side, y: cap / side, width: 1 / side, height: 1 / side)
  }

  /// Returns how far the shadow image's corners reach from its sides, in points: the shadow outside the page, the
  /// page's continuous corner, and the shadow that the corner changes along the page's side.
  ///
  /// - Parameter cornerRadius: The page's corner radius.
  /// - Returns: The length.
  private static func shadowImageCap(cornerRadius: CGFloat) -> CGFloat {
    (Constants.shadowMargin + cornerRadius * Constants.continuousCornerLength + Constants.shadowMargin).rounded(.up)
  }

  // MARK: - Constants

  private enum Constants {

    static let shadowOpacity: CGFloat = 0.3

    /// The blur of the shadow, in points, which matches a Core Animation shadow with a radius of 8.
    static let shadowBlur: CGFloat = 17

    /// How far the shadow reaches out from the page, in points.
    static let shadowMargin: CGFloat = 24

    /// The scale of the shadow image, which is drawn once for all screens, at the highest scale.
    static let shadowImageScale: CGFloat = 3

    /// How far a continuous corner bends along a side, as a multiple of its radius.
    static let continuousCornerLength: CGFloat = 1.6
  }
}

/// A view that shows the shadow of a bar. It's a compose view, so the shadow follows the page's animated resizes.
final class BarShadowView: ComposeView {

  #if canImport(AppKit)
  override func hitTest(_ point: NSPoint) -> NSView? {
    nil
  }

  override func isAccessibilityElement() -> Bool {
    false
  }
  #endif

  #if canImport(UIKit)
  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    nil
  }
  #endif
}
