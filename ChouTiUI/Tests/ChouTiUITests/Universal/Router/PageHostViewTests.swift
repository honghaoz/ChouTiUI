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
import XCTest

@testable import ChouTiUI

@MainActor
class PageHostViewTests: XCTestCase {

  func test_init() throws {
    // given: a host view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 12)

    // then: it has a shadow below the page, and clips the page to the rounded corners
    expect(hostView.unsafeLayer.masksToBounds) == false
    let shadowLayer = try hostView.shadowLayer().unwrap()
    expect(hostView.unsafeLayer.sublayers?.first) === shadowLayer
    expect(shadowLayer.shadowColor) == Color.black.cgColor
    expect(shadowLayer.shadowOpacity) == 0.3
    expect(shadowLayer.shadowRadius) == 8
    expect(shadowLayer.shadowOffset) == .zero
    expect(shadowLayer.opacity) == 1
    let clipView = try pageView.superview.unwrap()
    expect(clipView.superview) === hostView
    expect(clipView.unsafeLayer.cornerRadius) == 12
    expect(clipView.unsafeLayer.cornerCurve) == .continuous
    expect(clipView.unsafeLayer.masksToBounds) == true
  }

  func test_layout() throws {
    // given: a host view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 12)
    let shadowLayer = try hostView.shadowLayer().unwrap()

    for size in [CGSize(width: 100, height: 200), CGSize(width: 10, height: 200), .zero] {
      // when: its size changes
      hostView.frame = CGRect(origin: CGPoint(x: 5, y: 6), size: size)
      hostView.layoutIfNeeded()

      // then: the page and the shadow fill it, and the shadow has the page's shape, which isn't more round than a side
      let bounds = CGRect(origin: .zero, size: size)
      expect(pageView.frame) == bounds
      expect(shadowLayer.frame) == bounds
      let shadowCornerRadius = min(12, size.width / 2, size.height / 2)
      expect(shadowLayer.shadowPath) == Rectangle(cornerRadius: shadowCornerRadius).path(in: bounds)

      // then: the shadow is cut out under the page
      let maskPath = try (shadowLayer.mask as? CAShapeLayer).unwrap().path.unwrap()
      if size != .zero {
        expect(maskPath.contains(CGPoint(x: size.width / 2, y: size.height / 2), using: .evenOdd)) == false
        expect(maskPath.contains(CGPoint(x: -4, y: size.height / 2), using: .evenOdd)) == true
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
    expect(animation.duration) == PageTransition.slideDuration

    // when: show the shadow without animation
    hostView.setShadowVisible(true, animated: false)

    // then: it's visible at once
    expect(layer.opacity) == 1
    expect(layer.animation(forKey: "opacity")) == nil
  }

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

extension PageHostView {

  /// The layer that draws the page's shadow.
  func shadowLayer() -> DropShadowLayer? {
    unsafeLayer.sublayers?.first(where: { $0 is DropShadowLayer }) as? DropShadowLayer
  }
}
