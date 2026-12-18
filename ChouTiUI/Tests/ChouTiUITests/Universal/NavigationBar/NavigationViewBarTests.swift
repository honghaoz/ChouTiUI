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

#if canImport(AppKit)
import Carbon.HIToolbox.Events
#endif

import ComposeUI
@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

@MainActor
class NavigationViewBarTests: XCTestCase {

  func test_pushAndPop() throws {
    // given: a navigation view with a bar
    let bar = NavigationBar()
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.layoutIfNeeded()

    // then: the bar is over the pages
    expect(navigationView.subviews.last) === bar
    expect(bar.frame) == CGRect(x: 0, y: 0, width: navigationView.bounds.width, height: NavigationBar.defaultHeight)
    let rootItemsView = try itemsViews(in: bar).first.unwrap()

    // when: push a page
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: true, completion: nil)

    // then: the bar is still over the pages, and shows the page's content
    expect(navigationView.subviews.last) === bar
    expect(itemsViews(in: bar).count) == 2
    expect(itemsViews(in: bar).first) !== rootItemsView
    expect(self.itemsViews(in: bar).count).toEventually(beEqual(to: 1))

    // when: the page's content changes, and the bar lays out
    let pageItemsView = try itemsViews(in: bar).first.unwrap()
    page.navigationTrailingBarButtonItems = [.title("Done", action: {})]
    bar.layoutIfNeeded()

    // then: the bar updates
    expect(itemsViews(in: bar).map { $0 === pageItemsView }) == [true]
    let trailing = pageItemsView.subviews[1]
    expect(trailing.frame.size) == BarButtonItem.title("Done", action: {}).size(at: trailing.displayScale)

    // when: the covered page's content changes, and the bar lays out
    root.navigationTrailingBarButtonItems = [.title("Edit this", action: {})]
    bar.layoutIfNeeded()

    // then: the bar doesn't
    expect(trailing.frame.size) == BarButtonItem.title("Done", action: {}).size(at: trailing.displayScale)
  }

  func test_pushAndPop_emptyItems() throws {
    #if os(iOS)
    let holds = [false, true]
    #else
    let holds = [false]
    #endif
    for isHeld in holds {
      // given: a navigation view with a bar, and pages without a title or buttons, whose items draw nothing
      let bar = NavigationBar()
      let navigationView = NavigationView(rootPage: BarPage(title: ""), bar: bar)
      navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
      let window = RouterTestWindow(view: navigationView)
      defer { window.close() }
      navigationView.layoutIfNeeded()
      var completions: [String] = []

      for index in 0 ..< 3 {
        // when: push a page and pop it, and a finger taps each one as it moves
        navigationView.push(BarPage(title: ""), animated: true, completion: { completions.append("push \(index)") })
        #if os(iOS)
        if isHeld {
          tap(navigationView)
        }
        #endif
        expect(completions.count, "\(isHeld)").toEventually(beEqual(to: index * 2 + 1))
        navigationView.pop(animated: true, completion: { completions.append("pop \(index)") })
        #if os(iOS)
        if isHeld {
          tap(navigationView)
        }
        #endif
        expect(completions.count, "\(isHeld)").toEventually(beEqual(to: index * 2 + 2))
      }

      // then: every transition ends, and the items that left are gone
      expect(completions, "\(isHeld)") == ["push 0", "pop 0", "push 1", "pop 1", "push 2", "pop 2"]
      expect(self.itemsViews(in: bar).count, "\(isHeld)").toEventually(beEqual(to: 1))
    }
  }

  func test_pushAndPop_itemsLeaveFromWhereTheyAre() throws {
    // given: a navigation view with a bar, and a pushed page with buttons on both sides
    let bar = NavigationBar()
    let navigationView = NavigationView(rootPage: BarPage(title: "Home"), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.push(makePage(title: "Settings"), animated: false, completion: nil)
    navigationView.layoutIfNeeded()

    for isPush in [true, false] {
      let itemsView = try itemsViews(in: bar).last.unwrap()
      let frames = itemsView.subviews.map(\.frame)
      expect(frames.count) == 3

      // when: push another page, or pop it
      if isPush {
        navigationView.push(makePage(title: "Sounds"), animated: true, completion: nil)
      } else {
        navigationView.pop(animated: true, completion: nil)
      }
      navigationView.layoutIfNeeded()

      // then: the buttons and the title that leave are where they were, and only animations move them
      expect(itemsView.superview) === bar
      expect(itemsView.subviews.map(\.frame)) == frames
      for part in itemsView.subviews {
        let slide = try ((part.unsafeLayer.animation(forKey: "position") as? CABasicAnimation)?.fromValue as? CGPoint).unwrap()
        let away = try ((part.unsafeLayer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint).unwrap()
        expect(slide.x + away.x) == 0
        expect(away.x < 0) == isPush
      }
      expect(self.itemsViews(in: bar).count).toEventually(beEqual(to: 1))
      // the items that came in slide farther than the ones that left, and end later
      expect(try self.itemsViews(in: bar).flatMap(\.subviews).allSatisfy { $0.unsafeLayer.animationKeys() == nil }).toEventually(beEqual(to: true))
    }
  }

  func test_push_beforeLayout() throws {
    // given: a navigation view with a bar in a window, before its first layout
    let bar = NavigationBar()
    let navigationView = NavigationView(rootPage: BarPage(title: "Home"), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    let rootItemsView = try itemsViews(in: bar).first.unwrap()

    // when: push a page
    navigationView.push(makePage(title: "Settings"), animated: true, completion: nil)

    // then: the bar has its size, and both pages' items have it too
    let frame = CGRect(x: 0, y: 0, width: 320, height: NavigationBar.defaultHeight)
    expect(bar.frame) == frame
    expect(itemsViews(in: bar).map(\.frame)) == [frame, frame]

    // then: the leaving title moves from where it is, beside the back button
    let title = rootItemsView.subviews[2]
    expect(abs(title.frame.midX - 160) <= 1) == true
    let away = try ((title.unsafeLayer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint).unwrap().x
    expect(title.frame.minX + away) == Sizing.iOS.navigationBarButtonEdgeInsets + 8

    // then: the new title slides in from the right edge
    let newTitle = try itemsViews(in: bar).first.unwrap().subviews[2]
    let slide = try ((newTitle.unsafeLayer.animation(forKey: "position") as? CABasicAnimation)?.fromValue as? CGPoint).unwrap().x
    expect(newTitle.frame.minX + slide) == 320
  }

  func test_previousPageTitleChanges() throws {
    // given: a navigation view with a bar and a pushed page
    let bar = NavigationBar()
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)
    navigationView.layoutIfNeeded()
    let leading = try itemsViews(in: bar).first.unwrap().subviews[0]
    expect(leading.frame.size) == BarButtonItem.back("Home", action: {}).size(at: leading.displayScale)

    // when: the previous page's title changes, and the bar lays out
    root.navigationTitle = "Inbox"
    bar.layoutIfNeeded()

    // then: the back button shows it
    expect(leading.frame.size) == BarButtonItem.back("Inbox", action: {}).size(at: leading.displayScale)

    // when: the page's own content changes, and the bar lays out
    page.navigationTitle = "Sounds"
    bar.layoutIfNeeded()

    // then: the back button stays
    expect(leading.frame.size) == BarButtonItem.back("Inbox", action: {}).size(at: leading.displayScale)

    // when: the page has its own button, the previous page's title changes, and the bar lays out
    let ownItem = BarButtonItem.title("Cancel", action: {})
    page.navigationLeadingBarButtonItems = [ownItem]
    root.navigationTitle = "Home"
    bar.layoutIfNeeded()

    // then: its own button stays
    expect(leading.frame.size) == ownItem.size(at: leading.displayScale)
  }

  func test_previousPageTitleChanges_afterPop() throws {
    // given: a navigation view with a bar and two pushed pages
    let bar = NavigationBar()
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)
    navigationView.push(BarPage(title: "Sounds"), animated: false, completion: nil)
    navigationView.layoutIfNeeded()

    // when: the title of the first page changes, and the bar lays out
    root.navigationTitle = "Inbox"
    bar.layoutIfNeeded()

    // then: the back button still shows the page in between
    expect(try itemsViews(in: bar).first.unwrap().subviews[0].frame.size) == BarButtonItem.back("Settings", action: {}).size(at: bar.displayScale)

    // when: pop to the page in between, the title of the first page changes again, and the bar lays out
    navigationView.pop(animated: false, completion: nil)
    root.navigationTitle = "Favorites"
    bar.layoutIfNeeded()

    // then: the back button shows it
    expect(try itemsViews(in: bar).first.unwrap().subviews[0].frame.size) == BarButtonItem.back("Favorites", action: {}).size(at: bar.displayScale)
  }

  func test_contentChangesInViewWillAppear() throws {
    // given: a navigation view with a bar, and a page that changes its bar content when it's about to appear
    let bar = NavigationBar()
    let navigationView = NavigationView(rootPage: BarPage(title: "Home"), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    navigationView.layoutIfNeeded()
    let page = BarPage(title: "Settings")
    let observation = page.viewAppearance.observe { [weak page] in
      if $0 == .viewWillAppear {
        page?.navigationTrailingBarButtonItems = [.title("Done", action: {})]
      }
    }
    defer { observation.cancel() }

    // when: push the page, and the bar lays out
    navigationView.push(page, animated: true, completion: nil)
    bar.layoutIfNeeded()

    // then: the bar shows the new content, and still animates to it
    expect(itemsViews(in: bar).count) == 2
    let itemsView = try itemsViews(in: bar).first.unwrap()
    expect(itemsView.subviews[1].isHidden) == false
    for part in [itemsView.subviews[1], itemsView.subviews[2]] {
      let slide = try (part.unsafeLayer.animation(forKey: "position") as? CASpringAnimation).unwrap()
      expect(try (slide.fromValue as? CGPoint).unwrap().x > 0) == true
      expect((part.unsafeLayer.animation(forKey: "opacity") as? CAKeyframeAnimation)?.values as? [Float]) == [0, 0, 1]
    }
  }

  func test_turnAround() throws {
    // given: a navigation view with a bar that is popping a page
    let bar = NavigationBar()
    let navigationView = NavigationView(rootPage: BarPage(title: "Home"), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)
    let pageItemsView = try itemsViews(in: bar).first.unwrap()
    navigationView.pop(animated: true, completion: nil)
    let rootItemsView = try itemsViews(in: bar).first.unwrap()
    expect(itemsViews(in: bar).last) === pageItemsView

    // when: push it again
    page.navigationTrailingBarButtonItems = [.title("Done", action: {})]
    navigationView.push(page, animated: true, completion: nil)

    // then: the page's items come back with its new content, under the ones that leave
    expect(itemsViews(in: bar).count) == 2
    expect(itemsViews(in: bar).first) === pageItemsView
    expect(itemsViews(in: bar).last) === rootItemsView
    expect(pageItemsView.subviews[1].frame.size) == BarButtonItem.title("Done", action: {}).size(at: pageItemsView.displayScale)

    // then: the bar is still over the pages
    expect(navigationView.subviews.last) === bar

    // when: pop it again
    navigationView.pop(animated: true, completion: nil)

    // then: the first page's items come back
    expect(itemsViews(in: bar).first) === rootItemsView
    expect(itemsViews(in: bar).last) === pageItemsView

    // then: only they are left once the animations end
    expect(self.itemsViews(in: bar).count).toEventually(beEqual(to: 1))
    expect(itemsViews(in: bar).first) === rootItemsView
  }

  func test_plainPages() throws {
    // given: a navigation view with a bar, and pages that have no bar content
    let bar = NavigationBar()
    let navigationView = NavigationView(rootPage: PlainPage(), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)

    // then: the first page has no back button
    navigationView.layoutIfNeeded()
    expect(try itemsViews(in: bar).first.unwrap().subviews[0].isHidden) == true

    // when: push a page
    navigationView.push(PlainPage(), animated: false, completion: nil)
    navigationView.layoutIfNeeded()

    // then: the bar has one view for it, with a back button
    expect(itemsViews(in: bar).count) == 1
    let leading = try itemsViews(in: bar).first.unwrap().subviews[0]
    expect(leading.isHidden) == false
    expect(leading.frame.size) == BarButtonItem.back("Back", action: {}).size(at: leading.displayScale)
  }

  // MARK: - Shadow

  func test_shadow() throws {
    // given: a navigation view with a bar, and a page with a shadow under the bar
    let bar = NavigationBar()
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()

    // then: the page shows the bar's shadow at the bar's frame, and the bar draws none
    let shadowView = try barShadowView(over: root).unwrap()
    expect(shadowView.isHidden) == false
    expect(shadowView.convert(shadowView.bounds, to: navigationView)) == bar.frame
    shadowView.refresh(animated: false)
    expect(allLayers(of: shadowView).contains { $0 is BarShadowLayer }) == true
    expect(allLayers(of: bar).contains { $0 is DropShadowLayer }) == false
  }

  func test_shadow_pageWithoutShadow() throws {
    // given: a page without a shadow under the bar
    let root = BarPage(title: "Home")
    root.navigationBarHasShadow = false

    // when: a navigation view with a bar shows it
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()

    // then: the page shows no shadow
    expect(barShadowView(over: root)) == nil
  }

  func test_shadow_change() throws {
    // given: a navigation view with a bar, and a page with a shadow under the bar
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()
    let shadowView = try barShadowView(over: root).unwrap()

    // when: the page turns its shadow off
    root.navigationBarHasShadow = false

    // then: the shadow goes at once
    expect(shadowView.isHidden) == true
    expect(shadowView.unsafeLayer.animationKeys()) == nil

    // when: the page's other content changes
    root.navigationTitle = "Start"

    // then: the shadow stays off
    expect(shadowView.isHidden) == true

    // when: the page turns its shadow on
    root.navigationBarHasShadow = true

    // then: the shadow is back at once
    expect(shadowView.isHidden) == false
    expect(shadowView.unsafeLayer.animationKeys()) == nil
  }

  func test_shadow_pushAndPop() throws {
    // given: a navigation view with a bar in a window, and a page with a shadow under the bar
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.layoutIfNeeded()

    // when: push a page without a shadow
    let page = BarPage(title: "Settings")
    page.navigationBarHasShadow = false
    navigationView.push(page, animated: true, completion: nil)

    // then: while the page slides in, the covered page keeps its shadow and slides with it, and the new page has none
    let pageHostView = try self.pageHostView(of: page).unwrap()
    let rootHostView = try self.pageHostView(of: root).unwrap()
    expect(pageHostView.unsafeLayer.animationKeys()?.isEmpty) == false
    expect(rootHostView.unsafeLayer.animationKeys()?.isEmpty) == false
    expect(barShadowView(over: page)) == nil
    expect(try barShadowView(over: root).unwrap().isHidden) == false

    // when: the covered page turns its shadow off while the new page slides in
    root.navigationBarHasShadow = false

    // then: its shadow goes
    expect(try barShadowView(over: root).unwrap().isHidden) == true

    // when: the covered page turns its shadow on again, and the push ends
    root.navigationBarHasShadow = true
    expect(rootHostView.superview).toEventually(beNil())

    // when: pop the page
    navigationView.pop(animated: true, completion: nil)

    // then: while the page slides out, it still has no shadow, and the page that comes back has its own
    expect(pageHostView.unsafeLayer.animationKeys()?.isEmpty) == false
    expect(barShadowView(over: page)) == nil
    expect(rootHostView.superview) === navigationView
    expect(try barShadowView(over: root).unwrap().isHidden) == false
    expect(pageHostView.superview).toEventually(beNil())
  }

  func test_shadow_turnAround() throws {
    // given: a navigation view with a bar in a window, and a pushed page that slides out
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.layoutIfNeeded()
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)
    navigationView.pop(animated: true, completion: nil)

    // when: push the page again while it slides out
    navigationView.push(page, animated: true, completion: nil)

    // then: the page keeps its shadow, which still follows its content
    let shadowView = try barShadowView(over: page).unwrap()
    expect(shadowView.isHidden) == false
    page.navigationBarHasShadow = false
    expect(shadowView.isHidden) == true
  }

  func test_shadow_noBar() throws {
    // given: a navigation view without a bar
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()

    // when: push a page
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)
    navigationView.layoutIfNeeded()

    // then: no page shows a bar's shadow
    expect(barShadowView(over: root)) == nil
    expect(barShadowView(over: page)) == nil
  }

  func test_shadow_pushAndPop_notAnimated() throws {
    // given: a navigation view with a bar, and a page with a shadow under the bar
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()

    // when: push a page without a shadow, then one with a shadow
    let page = BarPage(title: "Settings")
    page.navigationBarHasShadow = false
    navigationView.push(page, animated: false, completion: nil)
    let shadowPage = BarPage(title: "Details")
    navigationView.push(shadowPage, animated: false, completion: nil)

    // then: each page shows its own shadow
    expect(hasShadow(root)) == true
    expect(hasShadow(page)) == false
    expect(hasShadow(shadowPage)) == true

    // when: pop the pages
    navigationView.pop(animated: false, completion: nil)
    navigationView.pop(animated: false, completion: nil)

    // then: the pages keep their shadows
    expect(hasShadow(root)) == true
    expect(hasShadow(page)) == false
  }

  func test_shadow_changeWhileCovered() throws {
    // given: a navigation view with a bar, and two pages over a root page with a shadow
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()
    navigationView.push(BarPage(title: "Settings"), animated: false, completion: nil)
    navigationView.push(BarPage(title: "Details"), animated: false, completion: nil)

    // when: the root page turns its shadow off, and the pages over it are popped
    root.navigationBarHasShadow = false
    navigationView.pop(animated: false, completion: nil)
    navigationView.pop(animated: false, completion: nil)

    // then: it has no shadow
    expect(hasShadow(root)) == false
  }

  func test_shadow_replacedContentWhileCovered() throws {
    // given: a navigation view with a bar, and a page over a root page that keeps its own bar content
    let root = OwnBarContentPage()
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()
    navigationView.push(BarPage(title: "Settings"), animated: false, completion: nil)

    // when: the root page replaces its bar content with one without a shadow, and comes back to the top
    root.navigationBarContent = Binding(wrappedValue: NavigationBarContent(title: "New", hasShadow: false))
    navigationView.pop(animated: false, completion: nil)

    // then: it has no shadow
    expect(hasShadow(root)) == false

    // when: the new content turns the shadow on
    root.navigationBarContent.value.hasShadow = true

    // then: the shadow follows it
    expect(hasShadow(root)) == true
  }

  func test_shadow_replacedContentOnTop() throws {
    // given: a navigation view with a bar, and a root page that keeps its own bar content
    let root = OwnBarContentPage()
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()

    // when: the root page replaces its bar content with one without a shadow, and a page is pushed and popped
    root.navigationBarContent = Binding(wrappedValue: NavigationBarContent(title: "New", hasShadow: false))
    navigationView.push(BarPage(title: "Settings"), animated: false, completion: nil)
    navigationView.pop(animated: false, completion: nil)

    // then: it has no shadow
    expect(hasShadow(root)) == false
  }

  func test_shadow_replacedContentThenPushed() throws {
    // given: a navigation view with a bar in a window, and a root page that keeps its own bar content
    let root = OwnBarContentPage()
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.layoutIfNeeded()

    // when: the root page replaces its bar content with one without a shadow, and a page slides in over it
    root.navigationBarContent = Binding(wrappedValue: NavigationBarContent(title: "New", hasShadow: false))
    navigationView.push(BarPage(title: "Settings"), animated: true, completion: nil)

    // then: the root page, which still shows while the page slides in, has no shadow
    expect(hasShadow(root)) == false

    // when: the new content turns the shadow on while the page slides in
    root.navigationBarContent.value.hasShadow = true

    // then: the shadow follows it
    expect(hasShadow(root)) == true
  }

  func test_shadow_overlappingTransitions() throws {
    // given: a navigation view with a bar in a window, and a page with a shadow under the bar
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.layoutIfNeeded()

    // when: push a page with a shadow, and one without a shadow while the first one slides in
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: true, completion: nil)
    let plainPage = BarPage(title: "Details")
    plainPage.navigationBarHasShadow = false
    navigationView.push(plainPage, animated: true, completion: nil)

    // then: each page shows its own shadow
    expect(hasShadow(root)) == true
    expect(hasShadow(page)) == true
    expect(hasShadow(plainPage)) == false

    // when: pop the page without a shadow while it slides in, and the page under it turns its shadow off
    navigationView.pop(animated: true, completion: nil)
    page.navigationBarHasShadow = false

    // then: the page that comes back follows its content, and the one that slides out keeps none
    expect(hasShadow(page)) == false
    expect(hasShadow(plainPage)) == false
    expect(hasShadow(root)) == true
  }

  func test_hiddenBar() {
    // given: a navigation view with a bar
    let bar = NavigationBar()
    let navigationView = NavigationView(rootPage: BarPage(title: "Home"), bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    navigationView.layoutIfNeeded()
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: the bar is hidden, and the view lays out
    bar.isHidden = true
    navigationView.setNeedsLayout()
    navigationView.layoutIfNeeded()

    // then: it asserts
    expect(assertionMessages) == ["the navigation bar can't be hidden"]
  }

  // MARK: - Back

  func test_back_popsThroughRouter() throws {
    // given: a router on a navigation view with a bar, and two pushed pages
    let fixture = BarRouterFixture()
    defer { fixture.close() }
    let page = BarPage(title: "Settings")
    let topPage = BarPage(title: "Sounds")
    fixture.router.push(page, animated: false)
    fixture.router.push(topPage, animated: false)
    expect(topPage.viewAppearance.value) == .viewDidAppear

    // when: the back button is tapped twice at once
    fixture.bar.onBack?()
    fixture.bar.onBack?()

    // then: both pages are popped
    expect(topPage.superview).toEventually(beNil())
    expect(page.superview).toEventually(beNil())
    expect(fixture.root.viewAppearance.value) == .viewDidAppear
  }

  func test_back_rightAfterPush() throws {
    // given: a router on a navigation view with a bar
    let fixture = BarRouterFixture()
    defer { fixture.close() }

    // when: push a page, then tap the back button right away
    let page = BarPage(title: "Settings")
    fixture.router.push(page, animated: false)
    fixture.bar.onBack?()

    // then: the page is popped
    expect(page.superview).toEventually(beNil())
    expect(fixture.root.viewAppearance.value) == .viewDidAppear
  }

  func test_back_isRunningPop() throws {
    // given: a router on a navigation view with a bar, and a pushed page
    let fixture = BarRouterFixture()
    defer { fixture.close() }
    let page = BarPage(title: "Settings")
    fixture.router.push(page, animated: false)

    // when: the back button is tapped
    fixture.bar.onBack?()

    // then: a presentation is ignored until the pop finishes
    expect(fixture.router.present(TestView(), animated: false)) == false
    expect(fixture.root.viewAppearance.value).toEventually(beEqual(to: .viewDidAppear))
    expect(fixture.router.present(TestView(), animated: false)) == true
  }

  func test_back_duringPresentation() throws {
    // given: a router that presents a view over a navigation view with a bar and a pushed page
    let fixture = BarRouterFixture()
    defer { fixture.close() }
    let page = BarPage(title: "Settings")
    fixture.router.push(page, animated: false)
    fixture.router.present(TestView(), animated: false)

    // when: the back button is tapped
    fixture.bar.onBack?()

    // then: the tap is ignored, and the page appears again after the dismissal
    fixture.router.dismiss(animated: false)
    expect(page.viewAppearance.value).toEventually(beEqual(to: .viewDidAppear))
    expect(fixture.root.viewAppearance.value) == .viewDidDisappear
  }

  #if canImport(AppKit)
  func test_back_leftArrowKey() throws {
    // given: a router on a navigation view with a bar
    let fixture = BarRouterFixture()
    defer { fixture.close() }
    let window = try fixture.navigationView.window.unwrap()

    // when: press the left arrow key on the first page
    // then: nothing takes it, since the first page has no back button
    expect(window.performKeyEquivalent(with: .arrowKey(in: window))) == false

    // when: push a page, and press the key
    let page = BarPage(title: "Settings")
    fixture.router.push(page, animated: false)
    let isHandled = window.performKeyEquivalent(with: .arrowKey(in: window))

    // then: the page is popped through the router
    expect(isHandled) == true
    expect(page.superview).toEventually(beNil())
    expect(fixture.root.viewAppearance.value).toEventually(beEqual(to: .viewDidAppear))
  }

  func test_back_leftArrowKey_keyboardFocus() throws {
    // given: a router with a pushed page that has a text field, a row that scrolls left and right, and a list that
    // scrolls up and down
    let fixture = BarRouterFixture()
    defer { fixture.close() }
    let window = try fixture.navigationView.window.unwrap()
    let page = BarPage(title: "Settings")
    let field = NSTextField(frame: CGRect(x: 0, y: 70, width: 200, height: 24))
    page.addSubview(field)
    let row = ComposeView {
      ColorNode(.blue).frame(width: 1000, height: 40)
    }
    row.frame = CGRect(x: 0, y: 410, width: 320, height: 40)
    page.addSubview(row)
    let list = ComposeView {
      VStack {
        for _ in 0 ..< 50 {
          ColorNode(.red).frame(width: .flexible, height: 40)
        }
      }
    }
    list.frame = CGRect(x: 0, y: 100, width: 320, height: 300)
    page.addSubview(list)
    fixture.router.push(page, animated: false)
    row.refresh(animated: false)
    list.refresh(animated: false)

    // when: press the left arrow key while the text field has the focus
    window.makeFirstResponder(field)
    press(.arrowKey(in: window), in: window)

    // then: the text field keeps it, and the page doesn't go back, also after a pressed back button would tap
    expect(window.firstResponder) === field.currentEditor()
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(fixture.backCount) == 0

    // when: press it while the row has the focus, scrolled to the middle
    row.contentOffset = CGPoint(x: 200, y: 0)
    window.makeFirstResponder(row.documentView)
    press(.arrowKey(in: window), in: window)

    // then: the row scrolls left, and the page doesn't go back
    expect(row.contentOffset.x < 200).toEventually(beTrue())
    expect(fixture.backCount) == 0

    // when: press it while the row has the focus at its left edge
    row.contentOffset = .zero
    press(.arrowKey(in: window), in: window)

    // then: the row keeps it, and the page doesn't go back
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(fixture.backCount) == 0

    // when: hold it while the list has the focus, which can't scroll left
    window.makeFirstResponder(list.documentView)
    press(.arrowKey(isARepeat: true, in: window), in: window)

    // then: a repeat alone doesn't go back
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(fixture.backCount) == 0

    // when: press it
    press(.arrowKey(in: window), in: window)

    // then: the list passes it on, and the navigation view goes back through the bar's back button
    expect(fixture.backCount).toEventually(beEqual(to: 1))
    expect(page.isDescendant(of: fixture.navigationView)).toEventually(beFalse())

    // when: the action comes on the first page, which has no back button
    dispatch(.arrowKey(in: window)) {
      fixture.navigationView.moveLeft(nil)
    }

    // then: the first page stays, and the action goes on to the views around
    expect(fixture.root.isDescendant(of: fixture.navigationView)) == true
  }

  func test_keys_otherArrowKeys() throws {
    // given: a router with a pushed page that has a button that the right, up and down arrow keys tap, and a view that
    // has the focus and takes no keys
    let fixture = BarRouterFixture()
    defer { fixture.close() }
    let window = try fixture.navigationView.window.unwrap()
    var tapCount = 0
    let page = BarPage(title: "Settings")
    page.navigationTrailingBarButtonItems = [
      .title("Next", keyEquivalents: [.rightArrow, .upArrow, .downArrow], action: { tapCount += 1 }),
    ]
    let focusView = FocusView(frame: CGRect(x: 0, y: 100, width: 100, height: 100))
    page.addSubview(focusView)
    fixture.router.push(page, animated: false)
    window.makeFirstResponder(focusView)

    // when: press each key, which the focused view passes on as its action
    let keys: [(keyCode: Int, character: Int, action: Selector)] = [
      (kVK_RightArrow, NSRightArrowFunctionKey, #selector(NSResponder.moveRight(_:))),
      (kVK_UpArrow, NSUpArrowFunctionKey, #selector(NSResponder.moveUp(_:))),
      (kVK_DownArrow, NSDownArrowFunctionKey, #selector(NSResponder.moveDown(_:))),
    ]
    for key in keys {
      press(.arrowKey(key.keyCode, character: key.character, in: window), action: key.action, in: window)
    }

    // then: each one taps the button through the navigation view
    expect(tapCount).toEventually(beEqual(to: 3))
  }

  func test_keys_presentedOver() throws {
    // given: a router with a pushed page that has a button that Command-R taps, and a view that has the focus
    let fixture = BarRouterFixture()
    defer { fixture.close() }
    let window = try fixture.navigationView.window.unwrap()
    var tapCount = 0
    let page = BarPage(title: "Settings")
    page.navigationTrailingBarButtonItems = [
      .title("Edit", keyEquivalents: [KeyEquivalent("r", .command)], action: { tapCount += 1 }),
    ]
    let focusView = FocusView(frame: CGRect(x: 0, y: 100, width: 100, height: 100))
    page.addSubview(focusView)
    fixture.router.push(page, animated: false)
    window.makeFirstResponder(focusView)

    // when: a page slides up over the navigation view
    fixture.router.present(BarPage(title: "Sheet"), animated: true)
    expect(fixture.navigationView.viewAppearance.value) == .viewWillDisappear

    // then: the bar takes no keys while the navigation view goes away, also those that come up to it
    let commandR = NSEvent.characterKey("r", keyCode: kVK_ANSI_R, modifierFlags: .command, in: window)
    expect(window.performKeyEquivalent(with: commandR)) == false
    press(.arrowKey(in: window), in: window)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(tapCount) == 0
    expect(fixture.backCount) == 0
  }

  func test_back_leftArrowKey_sentByTheWindow() throws {
    // given: a router with a pushed page that has a row that scrolls left and right, with the focus, scrolled to the
    // middle
    let fixture = BarRouterFixture()
    defer { fixture.close() }
    let window = try fixture.navigationView.window.unwrap()
    let page = BarPage(title: "Settings")
    let row = ComposeView {
      ColorNode(.blue).frame(width: 1000, height: 40)
    }
    row.frame = CGRect(x: 0, y: 100, width: 320, height: 40)
    page.addSubview(row)
    fixture.router.push(page, animated: false)
    row.refresh(animated: false)
    row.contentOffset = CGPoint(x: 200, y: 0)
    window.makeFirstResponder(row.documentView)

    // when: the row gets the left arrow key, which goes up from it before the window turns it into an action
    let event = NSEvent.arrowKey(in: window)
    dispatch(event) {
      row.documentView?.keyDown(with: event)
    }

    // then: the page doesn't go back, since only the action does
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(fixture.backCount) == 0
  }
  #endif

  func test_back_withoutRouter() throws {
    // given: a navigation view with a bar and a pushed page, without a router
    let bar = NavigationBar()
    let root = BarPage(title: "Home")
    let navigationView = NavigationView(rootPage: root, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    let page = BarPage(title: "Settings")
    navigationView.push(page, animated: false, completion: nil)

    // when: the back button is tapped
    bar.onBack?()

    // then: nothing moves, since the navigation view doesn't pop by itself
    expect(page.isDescendant(of: navigationView)) == true
    expect(root.isDescendant(of: navigationView)) == false

    // when: the back button is tapped once the block pops
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: false, completion: nil)
      return true
    }
    bar.onBack?()

    // then: the page is popped
    expect(page.superview) == nil
    expect(root.isDescendant(of: navigationView)) == true
  }

  // MARK: - Helpers

  #if canImport(AppKit)
  /// Presses a key as AppKit does: the window's views get it as a key equivalent first, then the window sends its
  /// action from the focused view.
  ///
  /// The window turns a key that no view takes into its action only in a user's session, so tests send the action, as
  /// the window does.
  ///
  /// - Parameters:
  ///   - event: The key event.
  ///   - action: The key's action, such as `moveLeft(_:)` for the left arrow key.
  ///   - window: The window.
  private func press(_ event: NSEvent, action: Selector = #selector(NSResponder.moveLeft(_:)), in window: NSWindow) {
    dispatch(event) {
      if !window.performKeyEquivalent(with: event) {
        window.firstResponder?.tryToPerform(action, with: nil)
      }
    }
  }

  /// Runs a block while the application dispatches a key event, so the event is the application's current event.
  ///
  /// - Parameters:
  ///   - event: The key event.
  ///   - block: The block.
  private func dispatch(_ event: NSEvent, _ block: () -> Void) {
    let application = NSApplication.shared
    application.postEvent(event, atStart: true)
    _ = application.nextEvent(matching: .keyDown, until: Date(timeIntervalSinceNow: 1), inMode: .default, dequeue: true)
    block()
  }
  #endif

  /// Makes a page with a button on the right side of the bar.
  ///
  /// - Parameter title: The title.
  /// - Returns: The page.
  #if os(iOS)
  /// Taps a navigation view's page as it moves.
  ///
  /// - Parameter navigationView: The navigation view.
  private func tap(_ navigationView: NavigationView) {
    CATransaction.flush()
    wait(timeout: 0.1)
    navigationView.touchDown(at: CGPoint(x: 200, y: 240))
    navigationView.touchUp()
  }
  #endif

  private func makePage(title: String) -> BarPage {
    let page = BarPage(title: title)
    page.navigationTrailingBarButtonItems = [.title("Done", action: {})]
    return page
  }

  private func itemsViews(in bar: NavigationBar) -> [NavigationBarItemsView] {
    bar.subviews.compactMap { $0 as? NavigationBarItemsView }
  }

  /// The view that shows the bar's shadow over a page.
  ///
  /// - Parameter page: The page.
  /// - Returns: The view, or `nil` if the page never showed the shadow.
  private func barShadowView(over page: View) -> BarShadowView? {
    page.superview?.subviews.compactMap { $0 as? BarShadowView }.first
  }

  /// Whether a page shows the bar's shadow.
  ///
  /// - Parameter page: The page.
  /// - Returns: Whether the page shows the shadow.
  private func hasShadow(_ page: View) -> Bool {
    barShadowView(over: page)?.isHidden == false
  }

  /// The host view of a page.
  ///
  /// - Parameter page: The page.
  /// - Returns: The host view.
  private func pageHostView(of page: View) -> PageHostView? {
    page.superview?.superview as? PageHostView
  }

  /// The layers in a view, with the layers of its subviews.
  ///
  /// - Parameter view: The view.
  /// - Returns: The layers.
  private func allLayers(of view: View) -> [CALayer] {
    func layers(in layer: CALayer) -> [CALayer] {
      [layer] + (layer.sublayers ?? []).flatMap { layers(in: $0) }
    }
    func views(of view: View) -> [View] {
      [view] + view.subviews.flatMap { views(of: $0) }
    }
    return views(of: view).compactMap { $0.layer as CALayer? }.flatMap { layers(in: $0) }
  }
}

/// A router on a navigation view with a bar, in a window.
@MainActor
private final class BarRouterFixture {

  let bar = NavigationBar()
  let root = BarPage(title: "Home")
  let router: Router
  let navigationView: NavigationView

  /// The number of times the bar's back button went back.
  private(set) var backCount = 0

  private let window: RouterTestWindow

  init() {
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    window = RouterTestWindow(view: hostingView)
    let factory = Factory(bar: bar)
    router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(navigationView: root)
    navigationView = factory.navigationViews[0]
    hostingView.layoutIfNeeded()
    expect(root.viewAppearance.value) == .viewDidAppear

    let onBack = navigationView.onBack
    navigationView.onBack = { [weak self] in
      self?.backCount += 1
      return onBack?() ?? false
    }
  }

  func close() {
    window.close()
  }

  private final class Factory: RouterViewFactory {

    private let bar: NavigationBar
    private(set) var navigationViews: [NavigationView] = []

    init(bar: NavigationBar) {
      self.bar = bar
    }

    func makePresentingView(rootPage: RouterPageType) -> PresentingViewType {
      PresentingView(rootPage: rootPage)
    }

    func makeNavigationView(rootPage: NavigationPageType) -> NavigationViewType {
      let navigationView = NavigationView(rootPage: rootPage, bar: bar)
      navigationViews.append(navigationView)
      return navigationView
    }
  }
}

private final class BarPage: BaseView, NavigationPageType {

  init(title: String) {
    super.init(frame: .zero)
    navigationTitle = title
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }
}

#if canImport(AppKit)
/// A view that can have the keyboard focus, and passes keys on.
private final class FocusView: NSView {

  override var acceptsFirstResponder: Bool { true }
}
#endif

/// A page that keeps its own bar content.
private final class OwnBarContentPage: BaseView, NavigationPageType {

  var navigationBarContent = Binding(wrappedValue: NavigationBarContent(title: "Home"))
}
