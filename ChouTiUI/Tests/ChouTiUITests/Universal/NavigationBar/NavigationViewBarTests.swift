//
//  NavigationViewBarTests.swift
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
class NavigationViewBarTests: XCTestCase {

  func test_pushAndPop() throws {
    // given: a navigation view with a bar
    let bar = NavigationBar(cornerRadius: 0)
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootItem: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.layoutIfNeeded()

    // then: the bar is over the pages
    expect(navigationView.subviews.last) === bar
    expect(bar.frame) == CGRect(x: 0, y: 0, width: navigationView.bounds.width, height: NavigationBar.defaultHeight)
    let rootItems = try itemsViews(in: bar).first.unwrap()

    // when: push a page
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: true, completion: nil)

    // then: the bar is still over the pages, and shows the page's content
    expect(navigationView.subviews.last) === bar
    expect(itemsViews(in: bar).count) == 1
    expect(itemsViews(in: bar).first) !== rootItems

    // when: the page's content changes
    let pageItems = try itemsViews(in: bar).first.unwrap()
    page.navigationBarContent.value.trailingItems = [.title("Done", action: {})]

    // then: the bar updates
    expect(itemsViews(in: bar).map { $0 === pageItems }) == [true]
    let trailing = try pageItems.subviews.last.unwrap()
    expect(trailing.frame.size) == NavigationBarButtonItem.title("Done", action: {}).size

    // when: the covered page's content changes
    root.navigationBarContent.value.trailingItems = [.title("Edit this", action: {})]

    // then: the bar doesn't
    expect(trailing.frame.size) == NavigationBarButtonItem.title("Done", action: {}).size
  }

  func test_back_tappedTwice() throws {
    // given: a navigation view with a bar and two pushed pages
    let bar = NavigationBar(cornerRadius: 0)
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootItem: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    let page = BarPage(title: "Settings")
    let topPage = BarPage(title: "Sounds")
    navigationView.push(page, animated: false, completion: nil)
    navigationView.push(topPage, animated: false, completion: nil)

    // when: the back button is tapped twice at once
    bar.onBack?()
    bar.onBack?()

    // then: only the top page is popped
    expect(topPage.superview).toEventually(beNil())
    expect(page.isDescendant(of: navigationView)) == true
    expect(root.isDescendant(of: navigationView)) == false
  }

  func test_previousPageTitleChanges() throws {
    // given: a navigation view with a bar and a pushed page
    let bar = NavigationBar(cornerRadius: 0)
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootItem: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)
    navigationView.layoutIfNeeded()
    let leading = try itemsViews(in: bar).first.unwrap().subviews[1]
    expect(leading.frame.size) == NavigationBarButtonItem.back("Home", action: {}).size

    // when: the previous page's title changes
    root.navigationBarContent.value.title = "Inbox"

    // then: the back button shows it
    expect(leading.frame.size) == NavigationBarButtonItem.back("Inbox", action: {}).size

    // when: the page's own content changes
    page.navigationBarContent.value.title = "Sounds"

    // then: the back button stays
    expect(leading.frame.size) == NavigationBarButtonItem.back("Inbox", action: {}).size

    // when: the page has its own button, and the previous page's title changes
    let ownItem = NavigationBarButtonItem.title("Cancel", action: {})
    page.navigationBarContent.value.leadingItems = [ownItem]
    root.navigationBarContent.value.title = "Home"

    // then: its own button stays
    expect(leading.frame.size) == ownItem.size
  }

  func test_previousPageTitleChanges_afterPop() throws {
    // given: a navigation view with a bar and two pushed pages
    let bar = NavigationBar(cornerRadius: 0)
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootItem: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)
    navigationView.push(BarPage(title: "Sounds"), animated: false, completion: nil)
    navigationView.layoutIfNeeded()

    // when: the title of the first page changes
    root.navigationBarContent.value.title = "Inbox"

    // then: the back button still shows the page in between
    expect(try itemsViews(in: bar).first.unwrap().subviews[1].frame.size) == NavigationBarButtonItem.back("Settings", action: {}).size

    // when: pop to the page in between, and the title of the first page changes again
    navigationView.pop(animated: false, completion: nil)
    root.navigationBarContent.value.title = "Favorites"

    // then: the back button shows it
    expect(try itemsViews(in: bar).first.unwrap().subviews[1].frame.size) == NavigationBarButtonItem.back("Favorites", action: {}).size
  }

  func test_contentChangesInViewWillAppear() throws {
    // given: a navigation view with a bar, and a page that changes its bar content when it's about to appear
    let bar = NavigationBar(cornerRadius: 0)
    let navigationView = NavigationView(rootItem: BarPage(title: "Home"), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let page = BarPage(title: "Settings")
    let observation = page.viewAppearance.observe { [weak page] in
      if $0 == .viewWillAppear {
        page?.navigationBarContent.value.trailingItems = [.title("Done", action: {})]
      }
    }
    defer { observation.cancel() }

    // when: push the page
    navigationView.push(page, animated: true, completion: nil)

    // then: the bar shows the new content
    let items = try itemsViews(in: bar).last.unwrap()
    expect(items.subviews[2].isHidden) == false
  }

  func test_turnAround() {
    // given: a navigation view with a bar that is popping a page
    let bar = NavigationBar(cornerRadius: 0)
    let navigationView = NavigationView(rootItem: BarPage(title: "Home"), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)
    navigationView.pop(animated: true, completion: nil)

    // when: push it again
    navigationView.push(page, animated: true, completion: nil)

    // then: the bar is still over the pages
    expect(navigationView.subviews.last) === bar
  }

  func test_plainPages() throws {
    // given: a navigation view with a bar, and pages that have no bar content
    let bar = NavigationBar(cornerRadius: 0)
    let navigationView = NavigationView(rootItem: PlainPage(), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)

    // then: the first page has no back button
    navigationView.layoutIfNeeded()
    expect(try itemsViews(in: bar).first.unwrap().subviews[1].isHidden) == true

    // when: push a page
    navigationView.push(PlainPage(), animated: false, completion: nil)
    navigationView.layoutIfNeeded()

    // then: the bar has one view for it, with a back button
    expect(itemsViews(in: bar).count) == 1
    let leading = try itemsViews(in: bar).first.unwrap().subviews[1]
    expect(leading.isHidden) == false
    expect(leading.frame.size) == NavigationBarButtonItem.back("Back", action: {}).size
  }

  // MARK: - Helpers

  private func itemsViews(in bar: NavigationBar) -> [NavigationBarItemsView] {
    bar.subviews.compactMap { $0 as? NavigationBarItemsView }
  }
}

private final class BarPage: BaseView, NavigationBarItemType {

  let navigationBarContent: Binding<NavigationBarContent>

  init(title: String) {
    navigationBarContent = Binding(wrappedValue: NavigationBarContent(title: title))
    super.init(frame: .zero)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }
}
