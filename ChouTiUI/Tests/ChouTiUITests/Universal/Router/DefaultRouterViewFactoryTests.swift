//
//  DefaultRouterViewFactoryTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/4/26.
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

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class DefaultRouterViewFactoryTests: XCTestCase {

  func test_makePresentingView() throws {
    // given: a root page
    let root = PlainPage()

    // when: make a presenting view for it
    let presentingView = DefaultRouterViewFactory().makePresentingView(rootPage: root)

    // then: it's a presenting view that shows the page
    expect(presentingView is PresentingView) == true
    expect(root.isDescendant(of: presentingView)) == true
  }

  func test_makeNavigationView() throws {
    // given: a root page
    let root = PlainPage()

    // when: make a navigation view for it
    let navigationView = DefaultRouterViewFactory().makeNavigationView(rootPage: root)

    // then: it's a navigation view with a bar, which shows the page under the bar
    expect(navigationView is NavigationView) == true
    expect(navigationView.subviews.last is NavigationBar) == true
    expect(root.isDescendant(of: navigationView)) == true
  }

  func test_router() throws {
    // given: a router that isn't given a factory
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(hostingView: hostingView, appearanceSource: MockAppearanceSource(.viewDidAppear))

    // when: start it with a page
    let root = PlainPage()
    router.start(navigationView: root)

    // then: it uses the default factory's navigation view
    expect(router.navigationView is NavigationView) == true
    expect(root.isDescendant(of: hostingView)) == true
  }
}
