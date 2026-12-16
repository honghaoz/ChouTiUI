//
//  NavigationPageTypeTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/1/26.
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
class NavigationPageTypeTests: XCTestCase {

  func test_navigationId() {
    // given: two pages
    let page = PlainPage()
    let otherPage = PlainPage()

    // then: each page keeps one id, different from the other page's
    expect(page.navigationId) == page.navigationId
    expect(page.navigationId) != otherPage.navigationId
  }

  func test_navigationBarContent() {
    // given: a page that keeps its bar content on its view
    let page = PlainPage()

    // then: the content is empty, and it's the same binding every time
    expect(page.navigationBarContent.value.title) == ""
    expect(page.navigationBarContent) === page.navigationBarContent

    // when: set each part
    var changeCount = 0
    let observation = page.navigationBarContent.observe { _ in changeCount += 1 }
    defer { observation.cancel() }
    page.navigationTitle = "Settings"
    page.navigationTitleView = NavigationBarTitleView { Spacer() }
    page.navigationLeadingBarButtonItems = [.title("Cancel", action: {})]
    page.navigationTrailingBarButtonItems = [.title("Done", action: {}), .title("Edit", action: {})]
    page.navigationBarHasShadow = false

    // then: each one is in the content, and reads back
    let content = page.navigationBarContent.value
    expect(content.title) == "Settings"
    expect(content.titleView != nil) == true
    expect(content.leadingItems.count) == 1
    expect(content.trailingItems.count) == 2
    expect(content.hasShadow) == false
    expect(page.navigationTitle) == "Settings"
    expect(page.navigationTitleView != nil) == true
    expect(page.navigationLeadingBarButtonItems.count) == 1
    expect(page.navigationTrailingBarButtonItems.count) == 2
    expect(page.navigationBarHasShadow) == false
    expect(changeCount) == 5

    // when: clear the title view
    page.navigationTitleView = nil

    // then: it's gone
    expect(page.navigationBarContent.value.titleView == nil) == true
  }

  func test_navigationCanSwipeBack() {
    // given: two pages
    let page = PlainPage()
    let otherPage = PlainPage()

    // then: they can swipe back
    expect(page.navigationCanSwipeBack) == true

    // when: opt one out
    page.navigationCanSwipeBack = false

    // then: only that one can't
    expect(page.navigationCanSwipeBack) == false
    expect(otherPage.navigationCanSwipeBack) == true

    // when: opt it in again
    page.navigationCanSwipeBack = true

    // then: it can
    expect(page.navigationCanSwipeBack) == true
  }

  func test_navigationBarContent_ownContent() {
    // given: a page that keeps its own bar content
    let page = OwnContentPage()

    // when: set the title
    page.navigationTitle = "Settings"

    // then: it goes to the page's own content
    expect(page.content.value.title) == "Settings"
  }
}

private final class OwnContentPage: BaseView, NavigationPageType {

  let content = Binding(wrappedValue: NavigationBarContent(title: "Home"))

  var navigationBarContent: Binding<NavigationBarContent> { content }
}
