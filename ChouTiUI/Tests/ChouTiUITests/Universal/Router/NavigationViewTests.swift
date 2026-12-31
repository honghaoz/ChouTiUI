//
//  NavigationViewTests.swift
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
class NavigationViewTests: XCTestCase {

  // MARK: - Push and Pop

  func test_init() {
    // given: a navigation view
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)

    // then: it shows the root page
    navigationView.layoutIfNeeded()
    expect(navigationView.subviews.count) == 1
    expect(root.convert(root.bounds, to: navigationView)) == navigationView.bounds
    expect(navigationView.unsafeLayer.masksToBounds) == true
  }

  func test_push_pop() {
    // given: a visible navigation view
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let rootRecorder = AppearanceRecorder(root)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    var completions: [String] = []

    // when: push a page without animation
    navigationView.push(page, animated: false, completion: { completions.append("push") })

    // then: only the page is shown
    expect(completions) == ["push"]
    expect(navigationView.subviews.count) == 1
    expect(page.convert(page.bounds, to: navigationView)) == navigationView.bounds
    expect(root.isDescendant(of: navigationView)) == false
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: pop it without animation
    navigationView.pop(animated: false, completion: { completions.append("pop") })

    // then: only the root page is shown
    expect(completions) == ["push", "pop"]
    expect(navigationView.subviews.count) == 1
    expect(root.convert(root.bounds, to: navigationView)) == navigationView.bounds
    expect(page.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_push_twice_pop_twice() {
    // given: a visible navigation view
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let first = PlainPage()
    let second = PlainPage()

    // when: push two pages
    navigationView.push(first, animated: false, completion: nil)
    navigationView.push(second, animated: false, completion: nil)

    // then: only the second page is shown
    expect(second.isDescendant(of: navigationView)) == true
    expect(first.isDescendant(of: navigationView)) == false
    expect(second.viewAppearance.value) == .viewDidAppear
    expect(first.viewAppearance.value) == .viewDidDisappear

    // when: pop it
    navigationView.pop(animated: false, completion: nil)

    // then: the first page is shown
    expect(first.isDescendant(of: navigationView)) == true
    expect(root.isDescendant(of: navigationView)) == false
    expect(first.viewAppearance.value) == .viewDidAppear

    // when: pop it
    navigationView.pop(animated: false, completion: nil)

    // then: the root page is shown
    expect(root.isDescendant(of: navigationView)) == true
    expect(root.viewAppearance.value) == .viewDidAppear
  }

  func test_pop_rootPage() {
    // given: a visible navigation view that shows its root page
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let rootRecorder = AppearanceRecorder(root)

    // when: pop
    var isCompleted = false
    navigationView.pop(animated: true, completion: { isCompleted = true })

    // then: it completes, and nothing changes
    expect(isCompleted) == true
    expect(root.isDescendant(of: navigationView)) == true
    expect(rootRecorder.events) == []
  }

  func test_push_pageInStack() {
    // given: a navigation view with two pages
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: push the pages again
    var completedCount = 0
    navigationView.push(root, animated: false, completion: { completedCount += 1 })
    navigationView.push(page, animated: false, completion: { completedCount += 1 })

    // then: it asserts and completes
    expect(assertionMessages) == ["the page is already in the stack", "the page is already in the stack"]
    expect(completedCount) == 2
    expect(page.isDescendant(of: navigationView)) == true
  }

  func test_push_releasedAfterPop() {
    // given: a navigation view
    let navigationView = makeNavigationView(rootPage: PlainPage())

    // when: push a page that only the stack keeps
    weak var weakPage: PlainPage?
    autoreleasepool {
      let page = PlainPage()
      weakPage = page
      navigationView.push(page, animated: false, completion: nil)
    }

    // then: the page stays while it is in the stack
    expect(weakPage) != nil
    expect(weakPage?.isDescendant(of: navigationView)) == true

    // when: pop it
    autoreleasepool {
      navigationView.pop(animated: false, completion: nil)
    }

    // then: the page is released
    expect(weakPage) == nil
  }

  func test_push_animated_notInWindow() {
    // given: a navigation view that isn't in a window
    let navigationView = makeNavigationView(rootPage: PlainPage())

    // when: push a page with animation
    var isCompleted = false
    navigationView.push(PlainPage(), animated: true, completion: { isCompleted = true })

    // then: it completes right away
    expect(isCompleted) == true
  }

  // MARK: - Animation

  func test_push_pop_animated() throws {
    // given: a visible navigation view in a window
    let root = PlainPage()
    let (navigationView, window) = makeNavigationViewInWindow(rootPage: root)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let rootHost = try navigationView.subviews.first.unwrap()
    let rootRecorder = AppearanceRecorder(root)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    var completions: [String] = []

    // when: push a page with animation
    navigationView.push(page, animated: true, completion: { completions.append("push") })

    // then: the page slides in from the right, over the root page that moves left
    let pageHost = try navigationView.subviews.last.unwrap()
    expect(navigationView.subviews) == [rootHost, pageHost]
    expect(pageHost.frame) == CGRect(x: 0, y: 0, width: 300, height: 480)
    expect(slideOffsets(of: pageHost)) == [CGPoint(x: 300, y: 0)]
    expect(rootHost.frame) == CGRect(x: -100, y: 0, width: 300, height: 480)
    expect(slideOffsets(of: rootHost)) == [CGPoint(x: 100, y: 0)]
    expect(completions) == []
    expect(pageRecorder.events) == [.viewWillAppear]
    expect(rootRecorder.events) == [.viewWillDisappear]

    // then: the root page leaves once the page is in place
    expect(completions).toEventually(beEqual(to: ["push"]))
    expect(navigationView.subviews) == [pageHost]
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: pop it with animation
    navigationView.pop(animated: true, completion: { completions.append("pop") })

    // then: the page slides out to the right, and the root page comes back from the left
    expect(navigationView.subviews) == [rootHost, pageHost]
    expect(pageHost.frame) == CGRect(x: 300, y: 0, width: 300, height: 480)
    expect(slideOffsets(of: pageHost)) == [CGPoint(x: -300, y: 0)]
    expect(rootHost.frame) == CGRect(x: 0, y: 0, width: 300, height: 480)
    expect(slideOffsets(of: rootHost)) == [CGPoint(x: -100, y: 0)]

    // then: only the root page is left
    expect(completions).toEventually(beEqual(to: ["push", "pop"]))
    expect(navigationView.subviews) == [rootHost]
    expect(page.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_pop_animated_showsOnlyTwoPages() throws {
    // given: a navigation view in a window with three pages
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    let first = PlainPage()
    let second = PlainPage()
    navigationView.push(first, animated: false, completion: nil)
    navigationView.push(second, animated: false, completion: nil)

    // when: pop the top page
    var isCompleted = false
    navigationView.pop(animated: true, completion: { isCompleted = true })

    // then: the root page stays hidden
    expect(first.isDescendant(of: navigationView)) == true
    expect(second.isDescendant(of: navigationView)) == true
    expect(root.isDescendant(of: navigationView)) == false
    expect(isCompleted).toEventually(beEqual(to: true))
    expect(navigationView.subviews.count) == 1
  }

  func test_pop_whilePushing() throws {
    // given: a visible navigation view in a window that is pushing a page
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let rootRecorder = AppearanceRecorder(root)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    var completions: [String] = []
    navigationView.push(page, animated: true, completion: { completions.append("push") })
    let pageHost = try navigationView.subviews.last.unwrap()

    // when: pop it before it's in place
    navigationView.pop(animated: true, completion: { completions.append("pop") })

    // then: the same view turns around, and its slide in keeps running under the slide out
    expect(navigationView.subviews.last) === pageHost
    expect(slideOffsets(of: pageHost).count) == 2
    expect(pageRecorder.events) == [.viewWillAppear, .viewWillDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewWillAppear]

    // then: both complete, and the root page is shown
    expect(completions.sorted()).toEventually(beEqual(to: ["pop", "push"]))
    expect(root.isDescendant(of: navigationView)) == true
    expect(page.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_push_pageThatIsBeingPopped() throws {
    // given: a visible navigation view in a window that is popping a page
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let pageHost = try navigationView.subviews.last.unwrap()
    let pageRecorder = AppearanceRecorder(page)
    var completedCount = 0
    navigationView.pop(animated: true, completion: { completedCount += 1 })

    // when: push the page again
    navigationView.push(page, animated: true, completion: { completedCount += 1 })

    // then: the same view turns around
    expect(navigationView.subviews.last) === pageHost

    // then: the page is shown
    expect(completedCount).toEventually(beEqual(to: 2))
    expect(navigationView.subviews) == [pageHost]
    expect(root.isDescendant(of: navigationView)) == false
    expect(pageRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_push_whilePopping() throws {
    // given: a visible navigation view in a window that is popping a page
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let first = PlainPage()
    navigationView.push(first, animated: false, completion: nil)
    let firstRecorder = AppearanceRecorder(first)
    var completedCount = 0
    navigationView.pop(animated: true, completion: { completedCount += 1 })

    // when: push another page
    let second = PlainPage()
    let secondRecorder = AppearanceRecorder(second)
    navigationView.push(second, animated: true, completion: { completedCount += 1 })

    // then: all pages can be seen, with the new one on top
    expect(navigationView.subviews.count) == 3
    expect(root.isDescendant(of: navigationView.subviews[0])) == true
    expect(first.isDescendant(of: navigationView.subviews[1])) == true
    expect(second.isDescendant(of: navigationView.subviews[2])) == true

    // then: only the new page is left
    expect(completedCount).toEventually(beEqual(to: 2))
    expect(navigationView.subviews.count) == 1
    expect(second.isDescendant(of: navigationView)) == true
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  #if canImport(AppKit)
  func test_click_popping() throws {
    // given: a root page with a button that pushes a page, under a page that slides out
    let root = PlainPage()
    let (navigationView, window) = makeNavigationViewInWindow(rootPage: root)
    defer { window.close() }
    let nextPage = PlainPage()
    let button = ButtonView(frame: CGRect(x: 0, y: 200, width: 300, height: 44))
    button.configure(
      content: { _, _ in ColorNode(.red) },
      onTap: { [weak navigationView] in
        navigationView?.push(nextPage, animated: true, completion: nil)
      }
    )
    root.addSubview(button)
    navigationView.push(PlainPage(), animated: false, completion: nil)
    var isPopped = false
    navigationView.pop(animated: true, completion: { isPopped = true })
    root.layoutSubtreeIfNeeded()

    // when: the button is clicked right away
    let nsWindow = try button.window.unwrap()
    let location = button.convert(CGPoint(x: 150, y: 22), to: nil)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      let event = NSEvent.mouseEvent(
        with: type,
        location: location,
        modifierFlags: [],
        timestamp: ProcessInfo.processInfo.systemUptime,
        windowNumber: nsWindow.windowNumber,
        context: nil,
        eventNumber: 0,
        clickCount: 1,
        pressure: 1
      )
      try nsWindow.sendEvent(event.unwrap())
    }

    // then: it pushes its page before the pop ends
    expect(isPopped) == false
    expect(navigationView.pages.last) === nextPage
    expect(isPopped).toEventually(beTrue())
  }
  #endif

  func test_push_poppingPage_underPushedPage() throws {
    // given: a visible navigation view in a window, with a page that slides out under a page pushed after the pop
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let first = PlainPage()
    navigationView.push(first, animated: false, completion: nil)
    navigationView.pop(animated: true, completion: nil)
    let second = PlainPage()
    navigationView.push(second, animated: true, completion: nil)

    // when: push the page that slides out
    var isPushed = false
    navigationView.push(first, animated: true, completion: { isPushed = true })

    // then: it turns around over the page pushed after the pop
    expect(navigationView.pages.count) == 3
    expect(navigationView.pages[1]) === second
    expect(navigationView.pages[2]) === first
    expect(try first.isDescendant(of: navigationView.subviews.last.unwrap())) == true
    expect(isPushed).toEventually(beTrue())
    expect(navigationView.subviews.count) == 1
    expect(first.isDescendant(of: navigationView)) == true
  }

  func test_push_twice_animated() {
    // given: a visible navigation view in a window
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let first = PlainPage()
    let second = PlainPage()

    // when: push two pages
    var completedCount = 0
    navigationView.push(first, animated: true, completion: { completedCount += 1 })
    navigationView.push(second, animated: true, completion: { completedCount += 1 })

    // then: all of them can be seen
    expect(navigationView.subviews.count) == 3

    // then: the covered ones are removed once the second page is in place
    expect(completedCount).toEventually(beEqual(to: 2))
    expect(navigationView.subviews.count) == 1
    expect(second.isDescendant(of: navigationView)) == true
    expect(first.viewAppearance.value) == .viewDidDisappear
    expect(root.viewAppearance.value) == .viewDidDisappear
  }

  func test_pop_twice_animated() {
    // given: a visible navigation view in a window with three pages
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let first = PlainPage()
    let second = PlainPage()
    navigationView.push(first, animated: false, completion: nil)
    navigationView.push(second, animated: false, completion: nil)

    // when: pop both
    var completedCount = 0
    navigationView.pop(animated: true, completion: { completedCount += 1 })
    navigationView.pop(animated: true, completion: { completedCount += 1 })

    // then: all of them can be seen
    expect(navigationView.subviews.count) == 3

    // then: only the root page is left
    expect(completedCount).toEventually(beEqual(to: 2))
    expect(navigationView.subviews.count) == 1
    expect(root.isDescendant(of: navigationView)) == true
    expect(root.viewAppearance.value) == .viewDidAppear
    expect(first.viewAppearance.value) == .viewDidDisappear
    expect(second.viewAppearance.value) == .viewDidDisappear
  }

  func test_pop_notAnimated_whilePushing() throws {
    // given: a visible navigation view in a window that is pushing a page
    let root = PlainPage()
    let navigationView = makeNavigationView(rootPage: root)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let rootHost = try navigationView.subviews.first.unwrap()
    let page = PlainPage()
    var completions: [String] = []
    navigationView.push(page, animated: true, completion: { completions.append("push") })

    // when: pop it without animation before it's in place
    navigationView.pop(animated: false, completion: { completions.append("pop") })

    // then: both complete, and only the root page is left, in place
    expect(completions) == ["push", "pop"]
    expect(navigationView.subviews) == [rootHost]
    expect(rootHost.frame) == navigationView.bounds
    expect(slideOffsets(of: rootHost)) == []
    expect(page.superview) == nil
    expect(root.viewAppearance.value) == .viewDidAppear
    expect(page.viewAppearance.value) == .viewDidDisappear
  }

  func test_push_notAnimated_whilePushing() {
    // given: a visible navigation view in a window that is pushing a page
    let root = PlainPage()
    let (navigationView, window) = makeNavigationViewInWindow(rootPage: root)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let first = PlainPage()
    let firstRecorder = AppearanceRecorder(first)
    var completions: [String] = []
    navigationView.push(first, animated: true, completion: { completions.append("first") })

    // when: push another page without animation
    let second = PlainPage()
    let secondRecorder = AppearanceRecorder(second)
    var firstEventsAtCompletion: [RouterPageAppearance] = []
    navigationView.push(second, animated: false, completion: {
      completions.append("second")
      firstEventsAtCompletion = firstRecorder.events
    })

    // then: the second page is shown right away
    expect(completions) == ["second"]
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(firstEventsAtCompletion) == [.viewWillAppear, .viewWillDisappear]
    expect(navigationView.subviews.count) == 1
    expect(second.isDescendant(of: navigationView)) == true

    // then: the covered page completes once, and disappears
    expect(completions).toEventually(beEqual(to: ["second", "first"]))
    expect(firstRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    expect(root.viewAppearance.value) == .viewDidDisappear
  }

  func test_released_whilePushing() {
    // given: a navigation view in a window that is pushing a page
    weak var weakNavigationView: NavigationView?
    var completedCount = 0
    autoreleasepool {
      let container = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
      let window = RouterTestWindow(view: container)
      let navigationView = makeNavigationView(rootPage: PlainPage())
      weakNavigationView = navigationView
      container.addSubview(navigationView)
      navigationView.push(PlainPage(), animated: true, completion: { completedCount += 1 })

      // when: the navigation view goes away before the page is in place
      navigationView.removeFromSuperview()
      window.close()
    }

    // then: it completes once, and the navigation view is released
    expect(completedCount).toEventually(beEqual(to: 1))
    expect(weakNavigationView).toEventually(beNil())
  }

  // MARK: - Pages

  func test_pages_duringPop() {
    // given: a navigation view in a window with a pushed page
    let root = PlainPage()
    let navigationView = NavigationView(rootPage: root, bar: NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 300, height: 480)
    let window = RouterTestWindow(view: navigationView)
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [ObjectIdentifier(root), ObjectIdentifier(page)]

    // when: pop the page with animation
    var isPopped = false
    navigationView.pop(animated: true, completion: { isPopped = true })

    // then: the page that slides out isn't in the pages
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [ObjectIdentifier(root)]

    // when: push it again as it slides out
    navigationView.push(page, animated: true, completion: nil)

    // then: it's in the pages again
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [ObjectIdentifier(root), ObjectIdentifier(page)]
    expect(isPopped).toEventually(beTrue())
  }

  // MARK: - Layout

  func test_layout() throws {
    // given: a navigation view with two pages
    let navigationView = makeNavigationView(rootPage: PlainPage())
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    navigationView.layoutIfNeeded()

    // when: the navigation view's size changes
    navigationView.frame = CGRect(x: 0, y: 0, width: 200, height: 300)
    navigationView.layoutIfNeeded()

    // then: the top page fills it
    expect(page.convert(page.bounds, to: navigationView)) == CGRect(x: 0, y: 0, width: 200, height: 300)
  }

  func test_layout_whilePushing() throws {
    // given: a navigation view that is pushing a page
    let (navigationView, window) = makeNavigationViewInWindow()
    defer { window.close() }
    let rootHost = try navigationView.subviews.first.unwrap()
    navigationView.push(PlainPage(), animated: true, completion: nil)
    let pageHost = try navigationView.subviews.last.unwrap()

    // when: the navigation view's size changes
    for size in [CGSize(width: 600, height: 400), CGSize(width: 150, height: 500), CGSize(width: 0, height: 500)] {
      navigationView.frame.size = size
      navigationView.layoutIfNeeded()

      // then: the page gets the new size, and slides as far from the left edge as before
      expect(pageHost.frame) == CGRect(origin: .zero, size: size)
      expect(slideOffsets(of: pageHost)) == [CGPoint(x: 300, y: 0)]
      expect(rootHost.frame) == CGRect(x: -size.width / 3, y: 0, width: size.width, height: size.height)
    }
  }

  func test_layout_whilePopping() throws {
    // given: a navigation view that is popping a page
    let (navigationView, window) = makeNavigationViewInWindow()
    defer { window.close() }
    let rootHost = try navigationView.subviews.first.unwrap()
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let pageHost = try navigationView.subviews.last.unwrap()
    navigationView.pop(animated: true, completion: nil)

    // when: the navigation view's size changes
    for size in [CGSize(width: 150, height: 400), CGSize(width: 0, height: 500), CGSize(width: 600, height: 500)] {
      navigationView.frame.size = size
      navigationView.layoutIfNeeded()

      // then: the page gets the new height but keeps its width, and slides as far from the right edge as before
      expect(pageHost.frame) == CGRect(x: size.width, y: 0, width: 300, height: size.height)
      expect(slideOffsets(of: pageHost)) == [CGPoint(x: -300, y: 0)]
      expect(rootHost.frame) == CGRect(origin: .zero, size: size)
    }

    // when: push the page again
    navigationView.push(page, animated: true, completion: nil)

    // then: the page gets the new size, and its left edge continues from where it is
    expect(pageHost.frame) == CGRect(x: 0, y: 0, width: 600, height: 500)
    expect(slideOffsets(of: pageHost).sorted { $0.x < $1.x }) == [CGPoint(x: -300, y: 0), CGPoint(x: 600, y: 0)]
  }

  func test_shadow_whilePopping() throws {
    // given: a navigation view with a pushed page
    let (navigationView, window) = makeNavigationViewInWindow()
    defer { window.close() }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let shadowLayer = try (navigationView.subviews.last as? PageHostView).unwrap().shadowLayer().unwrap()
    expect(shadowLayer.opacity) == 1

    // when: pop the page
    navigationView.pop(animated: true, completion: nil)

    // then: its shadow fades out while it slides, so no shadow is left at the navigation view's edge
    expect(shadowLayer.opacity) == 0
    expect(shadowLayer.animation(forKey: "opacity")) != nil

    // when: push the page again
    navigationView.push(page, animated: true, completion: nil)

    // then: its shadow fades back in
    expect(shadowLayer.opacity) == 1
    expect((shadowLayer.animation(forKey: "opacity") as? CAKeyframeAnimation)?.values?.last as? Float) == 1
  }

  func test_layout_beforeAppearance() {
    // given: a visible navigation view in a window
    let (navigationView, window) = makeNavigationViewInWindow()
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)

    for animated in [false, true] {
      // given: a page that records its size when it is about to appear
      let page = PlainPage()
      var pageSizes: [CGSize] = []
      let observation = page.viewAppearance.observe { [weak page] appearance in
        if let page, appearance == .viewWillAppear {
          pageSizes.append(page.bounds.size)
        }
      }
      defer { observation.cancel() }

      // when: push the page
      navigationView.push(page, animated: animated, completion: nil)

      // then: the page has its size by then
      expect(pageSizes) == [navigationView.bounds.size]
      navigationView.pop(animated: false, completion: nil)
    }
  }

  // MARK: - Appearance

  func test_viewAppearance_hidden() {
    // given: a navigation view that hasn't appeared
    let navigationView = makeNavigationView(rootPage: PlainPage())
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)

    // when: push a page
    navigationView.push(page, animated: false, completion: nil)

    // then: the page gets no event
    expect(pageRecorder.events) == []

    // when: the navigation view appears and disappears
    navigationView.updateViewAppearance(to: .viewDidAppear)
    navigationView.updateViewAppearance(to: .viewDidDisappear)

    // then: the page gets the same events
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_viewAppearance_disappearsWhilePushing() {
    // given: a visible navigation view in a window that is pushing a page
    let (navigationView, window) = makeNavigationViewInWindow()
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    var isCompleted = false
    navigationView.push(page, animated: true, completion: { isCompleted = true })

    // when: the navigation view disappears before the push ends
    navigationView.updateViewAppearance(to: .viewWillDisappear)
    navigationView.updateViewAppearance(to: .viewDidDisappear)

    // then: the page disappears step by step, and never appeared
    expect(isCompleted).toEventually(beEqual(to: true))
    expect(pageRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
  }

  // MARK: - Sequences

  func test_sequence_pushPushPopPush() {
    // given: a visible navigation view with a bar, at page A
    let (navigationView, window) = makeNavigationViewInWindow(rootPage: makePage("A"), bar: NavigationBar())
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let a = navigationView.pages[0]
    let (b, c, d) = (makePage("B"), makePage("C"), makePage("D"))
    let completions = CompletionLog()

    // when: push B, push C, pop C and push D, each before the one before it ends
    navigationView.push(b, animated: true, completion: completions.completion("push B"))
    navigationView.push(c, animated: true, completion: completions.completion("push C"))
    navigationView.pop(animated: true, completion: completions.completion("pop C"))
    navigationView.push(d, animated: true, completion: completions.completion("push D"))

    // then: the stack changes right away, while C still slides out and nothing has ended
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [a, b, d].map { ObjectIdentifier($0) }
    expect(c.isDescendant(of: navigationView)) == true
    expect(completions.names) == []

    // then: it settles at A, B, D
    expectSettled(navigationView, pages: [a, b, d], completions: completions, expectedCompletions: ["push B", "push C", "pop C", "push D"])
    expect(c.superview) == nil
  }

  func test_sequence_pushPopPushPop_samePage() {
    // given: a visible navigation view with a bar, at page A
    let (navigationView, window) = makeNavigationViewInWindow(rootPage: makePage("A"), bar: NavigationBar())
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let a = navigationView.pages[0]
    let b = makePage("B")
    let bRecorder = AppearanceRecorder(b)
    let completions = CompletionLog()

    // when: push B, pop it, and push it again, each before the one before it ends
    navigationView.push(b, animated: true, completion: completions.completion("push B"))
    navigationView.pop(animated: true, completion: completions.completion("pop B"))
    let bHost = b.superview?.superview
    navigationView.push(b, animated: true, completion: completions.completion("push B again"))

    // then: B turns around in the view it slides in, and is in the stack once
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [a, b].map { ObjectIdentifier($0) }
    expect(b.superview?.superview) === bHost
    expect(navigationView.subviews.filter { $0 === bHost }.count) == 1

    // when: pop it again before it's in place
    navigationView.pop(animated: true, completion: completions.completion("pop B again"))

    // then: it settles at A, and B ends up hidden
    expectSettled(navigationView, pages: [a], completions: completions, expectedCompletions: ["push B", "pop B", "push B again", "pop B again"])
    expect(b.superview) == nil
    expect(bRecorder.events.last) == .viewDidDisappear
  }

  func test_sequence_popPopPush() {
    // given: a visible navigation view with a bar, with pages A, B and C
    let (navigationView, window) = makeNavigationViewInWindow(rootPage: makePage("A"), bar: NavigationBar())
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let a = navigationView.pages[0]
    let (b, c, d) = (makePage("B"), makePage("C"), makePage("D"))
    navigationView.push(b, animated: false, completion: nil)
    navigationView.push(c, animated: false, completion: nil)
    let completions = CompletionLog()

    // when: pop C, pop B and push D, each before the one before it ends
    navigationView.pop(animated: true, completion: completions.completion("pop C"))
    navigationView.pop(animated: true, completion: completions.completion("pop B"))
    navigationView.push(d, animated: true, completion: completions.completion("push D"))

    // then: the stack changes right away, while nothing has ended
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [a, d].map { ObjectIdentifier($0) }
    expect(completions.names) == []

    // then: it settles at A, D
    expectSettled(navigationView, pages: [a, d], completions: completions, expectedCompletions: ["pop C", "pop B", "push D"])

    // when: the titles of the popped pages change, and the bar lays out
    b.navigationTitle = "B2"
    c.navigationTitle = "C2"
    let bar = navigationView.subviews.compactMap { $0 as? NavigationBar }.first
    bar?.layoutIfNeeded()

    // then: the bar still shows D, with A in the back button
    expectSettled(navigationView, pages: [a, d], completions: completions, expectedCompletions: ["pop C", "pop B", "push D"])
  }

  func test_sequence_pushPop_settlesWhileHidden() {
    // given: a visible navigation view with a bar, at page A
    let (navigationView, window) = makeNavigationViewInWindow(rootPage: makePage("A"), bar: NavigationBar())
    defer { window.close() }
    navigationView.updateViewAppearance(to: .viewDidAppear)
    let a = navigationView.pages[0]
    let b = makePage("B")
    let aRecorder = AppearanceRecorder(a)
    let bRecorder = AppearanceRecorder(b)
    let completions = CompletionLog()

    // when: push B and pop it, and the navigation view disappears before they end
    navigationView.push(b, animated: true, completion: completions.completion("push B"))
    navigationView.pop(animated: true, completion: completions.completion("pop B"))
    navigationView.updateViewAppearance(to: .viewWillDisappear)
    navigationView.updateViewAppearance(to: .viewDidDisappear)
    expect(completions.names) == []

    // then: it settles at A while hidden, and neither page appears
    expectSettled(navigationView, pages: [a], completions: completions, expectedCompletions: ["push B", "pop B"], isVisible: false)
    expect(aRecorder.events.contains(.viewDidAppear)) == false
    expect(bRecorder.events.contains(.viewDidAppear)) == false
    expect(bRecorder.events.last) == .viewDidDisappear

    // when: it appears again
    navigationView.updateViewAppearance(to: .viewWillAppear)
    navigationView.updateViewAppearance(to: .viewDidAppear)

    // then: A appears, and B doesn't
    expectSettled(navigationView, pages: [a], completions: completions, expectedCompletions: ["push B", "pop B"])
    expect(aRecorder.events.suffix(2)) == [.viewWillAppear, .viewDidAppear]
    expect(bRecorder.events.last) == .viewDidDisappear
  }

  // MARK: - Router

  func test_router() throws {
    // given: a router in a window that starts with a navigation view
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(hostingView: hostingView, viewFactory: Factory(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = PlainPage()
    router.start(navigationView: root)
    let navigationView = try (router.navigationView as? NavigationView).unwrap()
    let page = PlainPage()

    // when: push a page
    var isPushed = false
    router.push(page, completion: { isPushed = true })

    // then: the page appears
    expect(isPushed).toEventually(beEqual(to: true))
    expect(page.viewAppearance.value) == .viewDidAppear
    expect(root.viewAppearance.value) == .viewDidDisappear

    // when: present a page, and dismiss it
    let presented = TestView()
    expect(router.present(presented)) == true
    expect(presented.viewAppearance.value).toEventually(beEqual(to: .viewDidAppear))
    expect(page.viewAppearance.value) == .viewDidDisappear
    expect(router.dismiss()) == true

    // when: pop the page during the dismissal
    var isPopped = false
    expect(router.pop(completion: { isPopped = true })) == true

    // then: the navigation view is back in the hosting view, and shows the root page
    expect(isPopped).toEventually(beEqual(to: true))
    expect(hostingView.routerSubviews).toEventually(beEqual(to: [navigationView]))
    expect(root.viewAppearance.value).toEventually(beEqual(to: .viewDidAppear))
    expect(page.viewAppearance.value) == .viewDidDisappear
    expect(root.isDescendant(of: navigationView)) == true
    expect(page.superview) == nil
  }

  // MARK: - Helpers

  private struct Factory: RouterViewFactory {

    func makePresentingView(rootPage: RouterPageType) -> PresentingViewType {
      PresentingView(rootPage: rootPage)
    }

    func makeNavigationView(rootPage: NavigationPageType) -> NavigationViewType {
      NavigationView(rootPage: rootPage)
    }
  }

  /// Makes a page with a title.
  ///
  /// - Parameter title: The title.
  /// - Returns: The page.
  private func makePage(_ title: String) -> PlainPage {
    let page = PlainPage()
    page.navigationTitle = title
    return page
  }

  /// The offsets that a page's slides start from.
  ///
  /// - Parameter hostView: The view that slides.
  /// - Returns: The offsets.
  private func slideOffsets(of hostView: View) -> [CGPoint] {
    (hostView.unsafeLayer.animationKeys() ?? []).compactMap { key in
      guard let animation = hostView.unsafeLayer.animation(forKey: key) as? CABasicAnimation, animation.keyPath == "position" else {
        return nil
      }
      return animation.fromValue as? CGPoint
    }
  }

  private func makeNavigationView(rootPage: NavigationPageType, bar: NavigationBar? = nil) -> NavigationView {
    let navigationView = NavigationView(rootPage: rootPage, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 300, height: 480)
    navigationView.layoutIfNeeded()
    return navigationView
  }

  /// Makes a navigation view in a window that doesn't size it.
  ///
  /// - Parameters:
  ///   - rootPage: The first page, or `nil` to use a new `PlainPage`.
  ///   - bar: The bar, if any.
  /// - Returns: The navigation view, and its window, which must be closed.
  private func makeNavigationViewInWindow(rootPage: NavigationPageType? = nil, bar: NavigationBar? = nil) -> (navigationView: NavigationView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    let window = RouterTestWindow(view: container)
    let navigationView = makeNavigationView(rootPage: rootPage ?? PlainPage(), bar: bar)
    container.addSubview(navigationView)
    return (navigationView, window)
  }
}
