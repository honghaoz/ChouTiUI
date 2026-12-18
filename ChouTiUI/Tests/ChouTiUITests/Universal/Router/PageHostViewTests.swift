//
//  PageHostViewTests.swift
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

import ComposeUI
@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

@MainActor
class PageHostViewTests: XCTestCase {

  func test_init() throws {
    // given: a host view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 12)

    // then: it has a shadow below the page, which stretches the middle of the shadow image
    expect(hostView.unsafeLayer.masksToBounds) == false
    let shadowLayer = try hostView.shadowLayer().unwrap()
    expect(hostView.subviews.first?.unsafeLayer) === shadowLayer
    expect(shadowLayer.contents as AnyObject?) === PageHostView.shadowImage(cornerRadius: 12)
    let side = PageHostView.shadowImageSide(cornerRadius: 12)
    expect(side) == 2 * 68 + 1
    expect(shadowLayer.contentsCenter) == CGRect(x: 68 / side, y: 68 / side, width: 1 / side, height: 1 / side)
    expect(shadowLayer.mask) == nil
    expect(shadowLayer.opacity) == 1

    // then: it clips the page to the rounded corners
    let clipView = try pageView.superview.unwrap()
    expect(clipView.superview) === hostView
    expect(hostView.subviews.last) === clipView
    expect(clipView.unsafeLayer.cornerRadius) == 12
    expect(clipView.unsafeLayer.cornerCurve) == .continuous
    expect(clipView.unsafeLayer.masksToBounds) == true
  }

  func test_layout() throws {
    // given: a host view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 12)
    let shadowView = try hostView.subviews.first.unwrap()

    for size in [CGSize(width: 100, height: 200), CGSize(width: 300, height: 150)] {
      // when: its size changes
      hostView.frame = CGRect(origin: CGPoint(x: 5, y: 6), size: size)
      hostView.layoutIfNeeded()

      // then: the page fills it, and the shadow reaches out around it
      let bounds = CGRect(origin: .zero, size: size)
      expect(pageView.frame) == bounds
      expect(shadowView.frame) == bounds.insetBy(dx: -24, dy: -24)
      expect(shadowView.unsafeLayer.contentsScale) == 3
    }
  }

  func test_layout_displayScaleChange() throws {
    // given: a host view in a window
    let hostView = PageHostView(pageView: BaseView(), cornerRadius: 12)
    let window = RouterTestWindow(view: hostView)
    defer { window.close() }
    hostView.layoutIfNeeded()
    let shadowLayer = try hostView.shadowLayer().unwrap()
    expect(shadowLayer.contentsScale) == 3

    // when: the window moves to a display with another scale, which sets the scale of the views' layers
    shadowLayer.contentsScale = 2
    #if canImport(AppKit)
    hostView.viewDidChangeBackingProperties()
    #endif
    #if canImport(UIKit)
    hostView.traitCollectionDidChange(UITraitCollection(displayScale: hostView.traitCollection.displayScale + 1))
    #endif
    hostView.layoutIfNeeded()

    // then: the shadow image keeps its scale, so its corners keep their size
    expect(shadowLayer.contentsScale) == 3
  }

  func test_layout_animated() throws {
    // given: a host view in a window
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let hostView = PageHostView(pageView: BaseView(), cornerRadius: 12)
    container.addSubview(hostView)
    hostView.frame = CGRect(x: 0, y: 0, width: 200, height: 300)
    hostView.layoutIfNeeded()
    CATransaction.flush()
    let shadowLayer = try hostView.shadowLayer().unwrap()

    // when: its size changes in an animation, such as a rotation
    #if canImport(AppKit)
    NSAnimationContext.runAnimationGroup { context in
      context.duration = 1
      context.allowsImplicitAnimation = true
      hostView.frame.size = CGSize(width: 100, height: 400)
      hostView.layoutSubtreeIfNeeded()
    }
    #endif
    #if canImport(UIKit)
    UIView.animate(withDuration: 1) {
      hostView.frame.size = CGSize(width: 100, height: 400)
      hostView.layoutIfNeeded()
    }
    #endif

    // then: the shadow's size animates with the page's
    expect(shadowLayer.animationKeys()?.contains { $0.hasPrefix("bounds") }) == true
    expect(shadowLayer.bounds.size) == CGSize(width: 148, height: 448)
  }

  func test_barShadow() throws {
    // given: a host view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 0)
    hostView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let clipView = try pageView.superview.unwrap()

    // then: it has no bar shadow
    expect(hostView.barShadowHeight) == nil
    expect(clipView.subviews.count) == 1

    // when: a bar over the top of the page has a shadow
    hostView.barShadowHeight = 44
    hostView.layoutIfNeeded()

    // then: the bar's shadow is over the page, at the bar's frame, and clipped with the page
    let barShadowView = try (clipView.subviews.last as? BarShadowView).unwrap()
    expect(clipView.subviews.count) == 2
    expect(clipView.subviews.first) === pageView
    expect(barShadowView.isHidden) == false
    expect(barShadowView.frame) == CGRect(x: 0, y: 0, width: 320, height: 44)
    barShadowView.refresh(animated: false)
    let shadowLayer = try barShadowLayer(in: barShadowView).unwrap()
    expect(shadowLayer.frame) == barShadowView.bounds
    expect(shadowLayer.shadowOffset.height) > 0

    // when: the host view's size changes
    hostView.frame = CGRect(x: 0, y: 0, width: 480, height: 320)
    hostView.layoutIfNeeded()

    // then: the shadow keeps the bar's height at the new width
    expect(barShadowView.frame) == CGRect(x: 0, y: 0, width: 480, height: 44)

    // when: the bar has no shadow
    hostView.barShadowHeight = nil
    hostView.layoutIfNeeded()

    // then: the shadow is hidden at once
    expect(barShadowView.isHidden) == true

    // when: the bar has a shadow again, at another height
    hostView.barShadowHeight = 50
    hostView.layoutIfNeeded()

    // then: the same view shows it again, at the bar's frame
    expect(clipView.subviews.count) == 2
    expect(clipView.subviews.last) === barShadowView
    expect(barShadowView.isHidden) == false
    expect(barShadowView.frame) == CGRect(x: 0, y: 0, width: 480, height: 50)
  }

  func test_barShadow_hitTest() throws {
    // given: a host view with a bar's shadow over the top of its page
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 0)
    hostView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let container = BaseView(frame: hostView.frame)
    container.addSubview(hostView)
    hostView.barShadowHeight = 44
    hostView.layoutIfNeeded()
    let barShadowView = try (pageView.superview?.subviews.last as? BarShadowView).unwrap()
    barShadowView.refresh(animated: false)

    // then: a tap or a click on the shadow goes to the page
    let point = barShadowView.convert(CGPoint(x: 24, y: 22), to: container)
    expect(hitView(hostView, at: point)) === pageView
  }

  #if canImport(AppKit)
  func test_barShadow_accessibility() throws {
    // given: a host view with a bar's shadow over the top of its page
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 0)
    hostView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    hostView.barShadowHeight = 44
    hostView.layoutIfNeeded()
    let clipView = try pageView.superview.unwrap()
    try (clipView.subviews.last as? BarShadowView).unwrap().refresh(animated: false)

    // then: VoiceOver doesn't see the shadow
    expect(clipView.accessibilityChildren()?.isEmpty ?? true) == true
  }
  #endif

  #if canImport(AppKit)
  func test_barShadow_animatedResize() throws {
    // given: a host view in a window, with a bar's shadow over the top of its page
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 0)
    hostView.frame = container.bounds
    container.addSubview(hostView)
    hostView.barShadowHeight = 44
    hostView.layoutSubtreeIfNeeded()
    let clipView = try pageView.superview.unwrap()
    try (clipView.subviews.last as? BarShadowView).unwrap().refresh(animated: false)
    let shadowLayer = try barShadowLayer(in: clipView).unwrap()

    // when: the host view's width animates, such as in an animated window resize
    NSAnimationContext.runAnimationGroup { context in
      context.duration = 2
      context.timingFunction = CAMediaTimingFunction(name: .linear)
      context.allowsImplicitAnimation = true
      hostView.frame = CGRect(x: 0, y: 0, width: 160, height: 480)
      hostView.layoutSubtreeIfNeeded()
    }
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5))

    // then: midway, the shadow on screen follows the page on screen instead of jumping to the new width
    let clipWidth = try clipView.unsafeLayer.presentation().unwrap().bounds.width
    let shadowWidth = try shadowLayer.presentation().unwrap().bounds.width
    expect(clipWidth) < 300
    expect(clipWidth) > 180
    expect(abs(shadowWidth - clipWidth)) < (clipWidth - 160) / 2
    expect(try shadowLayer.shadowPath.unwrap().boundingBoxOfPath.width) == shadowLayer.frame.width + 2 * (shadowLayer.shadowRadius + 2)
  }
  #endif

  #if canImport(UIKit)
  func test_barShadow_animatedResize() throws {
    // given: a host view in a window, with a bar's shadow over the top of its page
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 0)
    hostView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: hostView)
    defer { window.close() }
    hostView.barShadowHeight = 44
    hostView.layoutIfNeeded()
    let clipView = try pageView.superview.unwrap()
    let shadowLayer = try barShadowLayer(in: clipView).unwrap()
    CATransaction.flush()

    for width in [240, 400] as [CGFloat] {
      // when: the host view's width animates, such as in a rotation
      UIView.animate(withDuration: 0.5) {
        hostView.frame = CGRect(x: 0, y: 0, width: width, height: 480)
        hostView.layoutIfNeeded()
      }

      // then: the shadow's path animates along to the new width
      expect(shadowLayer.animationKeys()?.contains { $0.hasPrefix("shadowPath") }) == true
      expect(try shadowLayer.shadowPath.unwrap().boundingBoxOfPath.width) == width + 2 * (shadowLayer.shadowRadius + 2)
      CATransaction.flush()
    }
  }
  #endif

  func test_shadowImage() throws {
    for cornerRadius: CGFloat in [0, 12, 20] {
      // when: make the shadow image for a corner radius
      let image = try PageHostView.shadowImage(cornerRadius: cornerRadius).unwrap()

      // then: it's made once for the corner radius
      expect(PageHostView.shadowImage(cornerRadius: cornerRadius)) === image

      // then: it has its side at the scale of 3
      let side = PageHostView.shadowImageSide(cornerRadius: cornerRadius)
      let cap = Int((24 + cornerRadius * 1.6 + 24).rounded(.up)) * 3
      expect(image.width) == Int(side * 3)
      expect(image.height) == image.width

      let alphas = try Self.alphas(of: image)
      let middle = image.width / 2
      // then: the page is cut out, and the shadow fades out to the image's edge
      expect(alphas[middle][middle]) == 0
      expect(alphas[middle][24 * 3 - 1]) > 20
      expect(alphas[middle][24 * 3 - 1]) <= 77
      expect(alphas[middle][0]) <= 1
      expect(alphas[0][0]) == 0

      // then: no part is darker than the shadow next to the page's side, as the page's smoothed corners clear only
      // the shadow
      expect(alphas.joined().max()) <= alphas[middle][24 * 3 - 1] + 1

      // then: the corners end before the middle, which stretches, so the middle's sides are the same as the corners'
      // sides next to them
      for y in 0 ..< image.height {
        expect(abs(alphas[y][cap - 1] - alphas[y][middle])) <= 1
      }
    }
  }

  func test_layout_pageMoved() {
    // given: a host view whose page is in another view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 0)
    let otherView = BaseView()
    otherView.addSubview(pageView)
    pageView.frame = CGRect(x: 1, y: 2, width: 3, height: 4)

    // when: the host view lays out
    hostView.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    hostView.layoutIfNeeded()

    // then: it leaves the page alone
    expect(pageView.frame) == CGRect(x: 1, y: 2, width: 3, height: 4)
  }

  func test_setShadowVisible() throws {
    // given: a host view in a window, where a layer's change animates unless it says not to
    let hostView = PageHostView(pageView: BaseView(), cornerRadius: 0)
    let window = RouterTestWindow(view: hostView)
    defer { window.close() }
    CATransaction.flush()
    let layer = try hostView.shadowLayer().unwrap()

    // when: show the shadow, which is visible already
    hostView.setShadowVisible(true, animated: true)

    // then: nothing changes
    expect(layer.opacity) == 1
    expect(layer.animation(forKey: "opacity")) == nil

    // when: hide the shadow with animation
    hostView.setShadowVisible(false, animated: true)

    // then: it fades out for as long as a slide
    expect(layer.opacity) == 0
    let animation = try (layer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
    expect(animation.values as? [Float]) == [1, 1, 0]
    expect(animation.duration) == PageTransition.slideDuration(distance: hostView.bounds.width)

    // when: show the shadow without animation
    hostView.setShadowVisible(true, animated: false)

    // then: it's visible at once
    expect(layer.opacity) == 1
    expect(layer.animation(forKey: "opacity")) == nil
  }

  #if canImport(UIKit)
  func test_catchShadowForSwipe() throws {
    // given: a host view in a window whose shadow fades out
    let hostView = PageHostView(pageView: BaseView(), cornerRadius: 0)
    let window = RouterTestWindow(view: hostView)
    defer { window.close() }
    CATransaction.flush()
    let layer = try hostView.shadowLayer().unwrap()
    hostView.setShadowVisible(false, animated: true)

    // when: catch the shadow for a swipe
    let track = hostView.catchShadowForSwipe(isShowing: false)

    // then: it shows where it is without animations, and fades out with the swipe
    expect(track.layer) === layer
    expect(track.x == nil) == true
    expect(layer.animationKeys()) == nil
    track.apply(0.5, caughtAt: 0)
    expect(layer.opacity) == 0.5

    // when: let go of it, and show the shadow
    track.letGo(at: 0.5, caughtAt: 0, velocity: 0)
    hostView.setShadowVisible(true, animated: true)

    // then: it fades in from where it was let go
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.fromValue as? Float) == 0.5
    expect(fade.toValue as? Float) == 1
  }
  #endif

  func test_removePageView() {
    // given: a host view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 0)

    // when: remove the page's view
    hostView.removePageView()

    // then: the page's view is free
    expect(pageView.superview) == nil
  }

  func test_removePageView_pageMoved() {
    // given: a host view whose page is in another view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 0)
    let otherView = BaseView()
    otherView.addSubview(pageView)

    // when: remove the page's view
    hostView.removePageView()

    // then: the page stays in the other view
    expect(pageView.superview) === otherView
  }
}

extension PageHostViewTests {

  /// Returns the alpha of each pixel of an image, by row.
  ///
  /// - Parameter image: The image.
  /// - Returns: The alphas.
  static func alphas(of image: CGImage) throws -> [[Int]] {
    let width = image.width
    let height = image.height
    let context = try CGContext(
      data: nil,
      width: width,
      height: height,
      bitsPerComponent: 8,
      bytesPerRow: width,
      space: CGColorSpaceCreateDeviceGray(),
      bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
    ).unwrap()
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    let bytes = try context.data.unwrap().assumingMemoryBound(to: UInt8.self)
    return (0 ..< height).map { y in
      (0 ..< width).map { x in Int(bytes[y * width + x]) }
    }
  }
}

extension PageHostViewTests {

  /// The bar shadow layer in a view.
  ///
  /// - Parameter view: The view.
  /// - Returns: The layer.
  func barShadowLayer(in view: View) -> BarShadowLayer? {
    func layers(in layer: CALayer) -> [CALayer] {
      [layer] + (layer.sublayers ?? []).flatMap { layers(in: $0) }
    }
    func views(of view: View) -> [View] {
      [view] + view.subviews.flatMap { views(of: $0) }
    }
    return views(of: view).compactMap { $0.layer as CALayer? }.flatMap { layers(in: $0) }.compactMap { $0 as? BarShadowLayer }.first
  }

  /// The view that a hit test on a view finds.
  ///
  /// - Parameters:
  ///   - view: The view, at the origin of its superview.
  ///   - point: The point, in the view's coordinates.
  /// - Returns: The view that the hit test finds.
  private func hitView(_ view: View, at point: CGPoint) -> View? {
    #if canImport(AppKit)
    return view.hitTest(point)
    #endif
    #if canImport(UIKit)
    return view.hitTest(point, with: nil)
    #endif
  }
}

extension PageHostView {

  /// The layer that shows the page's shadow.
  func shadowLayer() -> CALayer? {
    subviews.first?.unsafeLayer
  }
}
