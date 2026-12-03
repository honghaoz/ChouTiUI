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

    // then: it has a shadow, and clips the page to the rounded corners
    let layer = hostView.unsafeLayer
    expect(layer.shadowColor) == Color.black.cgColor
    expect(layer.shadowOpacity) == 0.3
    expect(layer.shadowRadius) == 8
    expect(layer.shadowOffset) == .zero
    expect(layer.masksToBounds) == false
    let clipView = try pageView.superview.unwrap()
    expect(clipView.superview) === hostView
    expect(clipView.unsafeLayer.cornerRadius) == 12
    expect(clipView.unsafeLayer.cornerCurve) == .continuous
    expect(clipView.unsafeLayer.masksToBounds) == true
  }

  func test_layout() {
    // given: a host view
    let pageView = BaseView()
    let hostView = PageHostView(pageView: pageView, cornerRadius: 12)

    for size in [CGSize(width: 100, height: 200), CGSize(width: 10, height: 200), .zero] {
      // when: its size changes
      hostView.frame = CGRect(origin: CGPoint(x: 5, y: 6), size: size)
      hostView.layoutIfNeeded()

      // then: the page and the shadow fill it
      expect(pageView.frame) == CGRect(origin: .zero, size: size)
      expect(hostView.unsafeLayer.shadowPath?.boundingBox ?? .zero) == CGRect(origin: .zero, size: size)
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
