//
//  RouterTests.swift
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

@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

@MainActor
class RouterTests: XCTestCase {

  // MARK: - Start

  func test_start_rootView() {
    // given: a router
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)

    // when: start with a root view
    router.start(rootView: root)
    host.appear(rootPage: root)

    // then: the root view fills the hosting view and appears
    expect(host.hostingView.routerSubviews) == [root]
    expect(router.presentationView) === root
    expect(router.navigationView) == nil
    expect(router.isChildRouter) == false
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_start_navigationView() throws {
    // given: a router
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)

    // when: start with a navigation page
    router.start(navigationView: page)
    host.appear(rootPage: page)

    // then: a navigation view fills the hosting view and its root page appears
    let navigationView = try router.navigationView.unwrap()
    expect(host.hostingView.routerSubviews) == [navigationView]
    expect(router.presentationView) === navigationView
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  // MARK: - Present

  func test_present_dismiss() throws {
    // given: a router showing a root view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)
    host.appear(rootPage: root)
    rootRecorder.reset()

    // when: present a view
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: a presenting view wraps the root view, the presented view appears and the root view disappears
    let presentingView = try (host.hostingView.routerSubviews.first as? MockPresentingView).unwrap()
    expect(host.hostingView.routerSubviews.count) == 1
    expect(router.presentationView) === presentingView
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: dismiss
    rootRecorder.reset()
    presentedRecorder.reset()
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the root view is back in the hosting view and appears again
    expect(host.hostingView.routerSubviews) == [root]
    expect(router.presentationView) === root
    expect(presentedRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_present_twice() throws {
    // given: a router that presented a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    host.appear(rootPage: root)
    let first = TestView()
    let firstRecorder = AppearanceRecorder(first)
    clock.advancePastDebounce()
    router.present(first, animated: false)
    let presentingView = try (host.hostingView.routerSubviews.first as? MockPresentingView).unwrap()
    firstRecorder.reset()

    // when: present another view
    let second = TestView()
    let secondRecorder = AppearanceRecorder(second)
    clock.advancePastDebounce()
    router.present(second, animated: false)

    // then: the same presenting view shows the second view
    expect(host.hostingView.routerSubviews) == [presentingView]
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: dismiss
    firstRecorder.reset()
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the first view shows again, still presented
    expect(host.hostingView.routerSubviews) == [presentingView]
    expect(router.presentationView) === presentingView
    expect(firstRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]

    // when: dismiss again
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the root view is back
    expect(host.hostingView.routerSubviews) == [root]
    expect(router.presentationView) === root
  }

  func test_present_fromNavigationView() throws {
    // given: a router showing a navigation view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    router.start(navigationView: page)
    host.appear(rootPage: page)
    let navigationView = try router.navigationView.unwrap()
    pageRecorder.reset()

    // when: present a view
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: a presenting view wraps the navigation view, and the navigation view's page disappears
    expect(host.hostingView.routerSubviews.first is MockPresentingView) == true
    expect(router.navigationView) == nil
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(pageRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: dismiss
    pageRecorder.reset()
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the navigation view is back and its page appears again
    expect(host.hostingView.routerSubviews) == [navigationView]
    expect(router.navigationView === navigationView) == true
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_dismiss_rightAfterPresent() {
    // given: a router that just presented a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    host.appear(rootPage: root)
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // when: dismiss after the router's debounce interval
    clock.advance(by: 0.2)
    router.dismiss(animated: false)

    // then: the presented view is dismissed
    expect(host.hostingView.routerSubviews) == [root]
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_present_withinDebounceInterval() {
    // given: a router that just presented a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    host.appear(rootPage: root)
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)

    // when: present another view within the debounce interval
    let second = TestView()
    let secondRecorder = AppearanceRecorder(second)
    clock.advance(by: 0.1)
    router.present(second, animated: false)

    // then: the second view is not presented
    expect(secondRecorder.events) == []
  }

  // MARK: - Push and Pop

  func test_push_pop() throws {
    // given: a router showing a navigation view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let first = PlainPage()
    let firstRecorder = AppearanceRecorder(first)
    router.start(navigationView: first)
    host.appear(rootPage: first)
    firstRecorder.reset()

    // when: push a page
    let second = PlainPage()
    let secondRecorder = AppearanceRecorder(second)
    var isPushCompleted = false
    clock.advancePastDebounce()
    router.push(second, animated: false, completion: { isPushCompleted = true })

    // then: the pushed page appears and the first page disappears
    expect(isPushCompleted).toEventually(beTrue())
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: pop
    firstRecorder.reset()
    secondRecorder.reset()
    var isPopCompleted = false
    clock.advancePastDebounce()
    router.pop(animated: false, completion: { isPopCompleted = true })

    // then: the first page appears again
    expect(isPopCompleted).toEventually(beTrue())
    expect(secondRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(firstRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_push_withinDebounceInterval() {
    // given: a router that just pushed a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let first = PlainPage()
    router.start(navigationView: first)
    host.appear(rootPage: first)
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)

    // when: push another page within the debounce interval
    let third = PlainPage()
    let thirdRecorder = AppearanceRecorder(third)
    var isCompleted = false
    clock.advance(by: 0.1)
    router.push(third, animated: false, completion: { isCompleted = true })

    // then: the page is not pushed
    expect(thirdRecorder.events) == []
    expect(isCompleted) == false
  }

  func test_push_twiceInQuickSuccession() {
    // given: a router that just pushed a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let first = PlainPage()
    router.start(navigationView: first)
    host.appear(rootPage: first)
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)

    // when: push another page right after the router's debounce interval
    let third = PlainPage()
    let thirdRecorder = AppearanceRecorder(third)
    clock.advance(by: 0.2)
    router.push(third, animated: false)

    // then: the page is pushed
    expect(thirdRecorder.events).toEventually(beEqual(to: [.viewWillAppear, .viewDidAppear]))

    // when: present a view
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: the view is presented
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_pop_atRootPage() {
    // given: a router showing a navigation view with one page
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    router.start(navigationView: page)
    host.appear(rootPage: page)
    pageRecorder.reset()

    // when: pop
    var isCompleted = false
    clock.advancePastDebounce()
    router.pop(animated: false, completion: { isCompleted = true })

    // then: nothing is popped and the pop completes
    expect(isCompleted) == true
    expect(pageRecorder.events) == []

    // when: present a view
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: the view is presented
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_pop_atRootPage_duringPop() throws {
    // given: a router that is popping back to the root page
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    let root = PlainPage()
    router.start(navigationView: root)
    host.appear(rootPage: root)
    let navigationView = try router.navigationView.unwrap()
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)
    factory.completesImmediately = false
    var isPopCompleted = false
    clock.advancePastDebounce()
    router.pop(animated: true, completion: { isPopCompleted = true })
    expect(isPopCompleted) == false

    // when: pop at the root page and present a view before the first pop finishes
    clock.advancePastDebounce()
    router.pop(animated: true)
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)

    // then: the present is ignored, since the first pop hasn't finished
    expect(router.presentationView) === navigationView
    factory.completePendingTransitions()
    expect(isPopCompleted) == true
  }

  // MARK: - Back

  func test_back() throws {
    // given: a router that pushed a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = PlainPage()
    router.start(navigationView: root)
    let navigationView = try factory.navigationViews.first.unwrap()
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)
    factory.completesImmediately = false

    // when: the user asks the navigation view to go back
    clock.advancePastDebounce()
    expect(navigationView.onBack?()) == true

    // then: the router pops, and ignores a presentation until the pop finishes
    expect(navigationView.pages.map { $0 as View }) == [root]
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: false)) == false
    factory.completePendingTransitions()
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: false)) == true
  }

  func test_back_tooFast() throws {
    // given: a router on a navigation view
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(navigationView: PlainPage())
    let navigationView = try factory.navigationViews.first.unwrap()

    // when: push a page, and go back right away
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)
    expect(navigationView.onBack?()) == false

    // then: going back is ignored
    expect(navigationView.pages.count) == 2

    // when: go back once the debounce interval passed
    clock.advancePastDebounce()
    expect(navigationView.onBack?()) == true

    // then: the router pops
    expect(navigationView.pages.count) == 1
  }

  func test_back_whilePresenting() throws {
    // given: a router that presents a view over a pushed page
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(navigationView: PlainPage())
    let navigationView = try factory.navigationViews.first.unwrap()
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)

    // when: the user asks the navigation view to go back
    clock.advancePastDebounce()
    expect(navigationView.onBack?()) == false

    // then: it is ignored
    expect(navigationView.pages.count) == 2

    // when: the router presents a child router instead
    clock.advancePastDebounce()
    router.dismiss(animated: false)
    let childRouter = Router(parentRouter: router)
    childRouter.start(rootView: TestView())
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    clock.advancePastDebounce()
    expect(navigationView.onBack?()) == false

    // then: it is ignored too
    expect(navigationView.pages.count) == 2

    // when: the child router is dismissed
    clock.advancePastDebounce()
    router.dismiss(animated: false)
    clock.advancePastDebounce()
    expect(navigationView.onBack?()) == true

    // then: the router pops
    expect(navigationView.pages.count) == 1
  }

  func test_back_afterRouterIsGone() throws {
    // given: a navigation view whose router is gone
    let factory = MockRouterViewFactory()
    var router: Router? = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router?.start(navigationView: PlainPage())
    let navigationView = try factory.navigationViews.first.unwrap()
    weak var weakRouter = router
    router = nil
    expect(weakRouter) == nil

    // when: the user asks the navigation view to go back
    expect(navigationView.onBack?()) == false

    // then: nothing happens
    expect(navigationView.pages.count) == 1
  }

  // MARK: - Child Router

  func test_childRouter() throws {
    // given: a router showing a root view, and a started child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)
    host.appear(rootPage: root)
    rootRecorder.reset()

    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)

    // when: present the child router
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)

    // then: the child router's root view appears and the root view disappears
    expect(childRouter.isChildRouter) == true
    expect(host.hostingView.routerSubviews.first is MockPresentingView) == true
    expect(childRoot.isDescendant(of: host.hostingView)) == true
    expect(childRootRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: the child router dismisses
    rootRecorder.reset()
    childRootRecorder.reset()
    clock.advancePastDebounce()
    childRouter.dismiss(animated: false)

    // then: the parent router dismisses the child router
    expect(host.hostingView.routerSubviews) == [root]
    expect(childRootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_childRouter_presentsItsOwnView() throws {
    // given: a router that presented a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    host.appear(rootPage: root)
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    childRootRecorder.reset()

    // when: the child router presents a view
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    childRouter.present(presented, animated: false)

    // then: the view is presented over the child router's root view
    expect(childRouter.presentationView is MockPresentingView) == true
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(childRootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: the child router dismisses
    childRootRecorder.reset()
    clock.advancePastDebounce()
    childRouter.dismiss(animated: false)

    // then: the child router dismisses its own view, and stays presented
    expect(childRouter.presentationView) === childRoot
    expect(host.hostingView.routerSubviews.first is MockPresentingView) == true
    expect(childRootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  // MARK: - Appearance

  #if canImport(UIKit)
  func test_rootViewControllerAppearance() {
    // given: a router for a view controller's view, without an explicit source, that presented a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let viewController = MockRootViewController()
    viewController.loadViewIfNeeded()
    let router = Router(mockViewsIn: viewController.view)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)

    // when: the view controller appears
    viewController.viewWillAppear(false)
    viewController.viewDidAppear(false)

    // then: the root view appears
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]

    // when: present a view, then the view controller disappears
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)
    rootRecorder.reset()
    presentedRecorder.reset()
    viewController.viewWillDisappear(false)
    viewController.viewDidDisappear(false)

    // then: the presented view disappears, and the covered root view gets nothing
    expect(presentedRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == []
  }
  #endif

  // MARK: - View Factory

  func test_viewFactory() throws {
    // given: a router with a view factory
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    let page = PlainPage()

    // when: start with a navigation page
    router.start(navigationView: page)

    // then: the factory makes the navigation view
    let navigationView = try factory.navigationViews.first.unwrap()
    expect(factory.navigationViews.count) == 1
    expect(navigationView.pages.map { $0 as View }) == [page]
    expect(host.hostingView.routerSubviews) == [navigationView]
    expect(router.navigationView) === navigationView

    // when: push a page
    let pushed = PlainPage()
    clock.advancePastDebounce()
    router.push(pushed, animated: false)

    // then: the navigation view pushes it
    expect(navigationView.pages.map { $0 as View }) == [page, pushed]

    // when: present a view
    let presented = TestView()
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: the factory makes a presenting view that wraps the navigation view
    let presentingView = try factory.presentingViews.first.unwrap()
    expect(presentingView.rootPage) === navigationView
    expect(presentingView.presentedPages.map { $0 as View }) == [presented]
    expect(host.hostingView.routerSubviews) == [presentingView]

    // when: dismiss
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the navigation view is back
    expect(presentingView.presentedPages.isEmpty) == true
    expect(host.hostingView.routerSubviews) == [navigationView]
  }

  func test_viewFactory_childRouter() throws {
    // given: a router with a view factory, and a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)

    // when: start the child router with a navigation page and present it
    childRouter.start(navigationView: PlainPage())
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)

    // then: the child router uses the parent's factory, and the presenting view presents the child router's view
    expect(factory.navigationViews.count) == 1
    let presentingView = try factory.presentingViews.first.unwrap()
    let childNavigationView = try factory.navigationViews.first.unwrap()
    let presentedView = try presentingView.presentedPages.first.unwrap()
    expect(presentedView.routerSubviews) == [childNavigationView]
  }

  func test_viewFactory_plainRootView() throws {
    // given: a router with a view factory, showing a root view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)

    // when: present a view
    let presented = TestView()
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: the factory makes a presenting view that wraps the root view
    let presentingView = try factory.presentingViews.first.unwrap()
    expect(presentingView.rootPage) === root
    expect(presentingView.presentedPages.map { $0 as View }) == [presented]
    expect(host.hostingView.routerSubviews) == [presentingView]

    // when: dismiss
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the root view is back in the hosting view
    expect(host.hostingView.routerSubviews) == [root]
  }

  func test_viewFactory_presentingViewAddsRootViewWhenMade() throws {
    // given: a router whose factory makes presenting views that add their root view as soon as they are made
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    factory.presentingViewAddsRootViewWhenMade = true
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)

    // when: present a view
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)

    // then: the presenting view is the root view of the hosting view and keeps the old root view
    let presentingView = try factory.presentingViews.first.unwrap()
    expect(host.hostingView.routerSubviews) == [presentingView]
    expect(root.superview) === presentingView

    // when: dismiss
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the root view is back in the hosting view
    expect(host.hostingView.routerSubviews) == [root]
  }

  func test_present_whilePresenting() throws {
    // given: a router whose presenting view is still presenting a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    factory.completesImmediately = false
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    router.start(rootView: TestView())
    let first = TestView()
    clock.advancePastDebounce()
    router.present(first, animated: false)
    let presentingView = try factory.presentingViews.first.unwrap()

    // when: present another view before the presentation finishes
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)

    // then: it is ignored
    expect(presentingView.presentedPages.map { $0 as View }) == [first]

    // when: the presentation finishes, then present another view
    factory.completePendingTransitions()
    let second = TestView()
    clock.advancePastDebounce()
    router.present(second, animated: false)

    // then: the view is presented
    expect(presentingView.presentedPages.map { $0 as View }) == [first, second]
  }

  func test_push_whilePushing() throws {
    // given: a router whose navigation view is still pushing a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    factory.completesImmediately = false
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    let root = PlainPage()
    router.start(navigationView: root)
    let navigationView = try factory.navigationViews.first.unwrap()
    let first = PlainPage()
    clock.advancePastDebounce()
    router.push(first, animated: false)

    // when: push another page before the push finishes
    let second = PlainPage()
    clock.advancePastDebounce()
    router.push(second, animated: false)

    // then: the navigation view pushes it, since a navigation view handles overlapping pushes
    expect(navigationView.pages.map { $0 as View }) == [root, first, second]

    // when: present a view before the pushes finish
    let presented = TestView()
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: it is ignored
    expect(factory.presentingViews.isEmpty) == true

    // when: one push finishes, then present again
    navigationView.completeFirstPendingTransition()
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: it is ignored until both pushes finish
    expect(factory.presentingViews.isEmpty) == true
    navigationView.completeFirstPendingTransition()
    clock.advancePastDebounce()
    router.present(presented, animated: false)
    expect(factory.presentingViews.first?.presentedPages.map { $0 as View }) == [presented]
  }

  func test_viewFactory_presentingViewNestsRootView() throws {
    // given: a router whose factory makes presenting views that keep their root view in an inner container view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    factory.presentingViewAddsRootViewWhenMade = true
    factory.presentingViewNestsRootView = true
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    let presentingView = try factory.presentingViews.first.unwrap()
    expect(root.superview?.superview) === presentingView

    // when: dismiss
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the root view is back in the hosting view
    expect(host.hostingView.routerSubviews) == [root]
  }

  // MARK: - Appearance Source

  func test_appearanceSource() {
    // given: a router with an appearance source, showing a root view
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource()
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)

    // when: the source's view appears, then disappears
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)

    // then: the root view gets the same events
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_appearanceSource_childRouter() {
    // given: a router with an appearance source that presented a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource()
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    let root = TestView()
    router.start(rootView: root)
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    expect(childRoot.viewAppearance.value) == .viewDidAppear
    childRootRecorder.reset()

    // when: the source's view disappears
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)

    // then: the child router's root view disappears too
    expect(childRootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
  }

  func test_appearanceSource_alreadyVisible() {
    // given: a source whose view is already visible
    let source = MockAppearanceSource(.viewDidAppear)

    // when: make a router with it and start it
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)

    // then: the root view appears
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_appearanceSource_alreadyVisible_navigationView() {
    // given: a source whose view is already visible
    let source = MockAppearanceSource(.viewDidAppear)

    // when: make a router with it and start it with a page
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    router.start(navigationView: page)

    // then: the page appears
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_appearanceSource_appearing() {
    // given: a source whose view is appearing
    let source = MockAppearanceSource(.viewWillAppear)

    // when: make a router with it and start it
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)

    // then: the root view is appearing
    expect(rootRecorder.events) == [.viewWillAppear]

    // when: the source's view appears
    source.send(.viewDidAppear)

    // then: the root view appears
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_appearanceSource_notVisible() {
    // given: sources whose views are disappearing and disappeared
    for appearance in [RouterPageAppearance.viewWillDisappear, .viewDidDisappear] {
      let source = MockAppearanceSource(appearance)

      // when: make a router with it and start it
      let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
      let root = TestView()
      let rootRecorder = AppearanceRecorder(root)
      router.start(rootView: root)

      // then: the root view gets nothing
      expect(rootRecorder.events) == []
    }
  }

  #if canImport(UIKit)
  func test_viewControllerAlreadyVisible() {
    // given: a view controller whose view already appeared
    let viewController = MockRootViewController()
    viewController.loadViewIfNeeded()
    viewController.viewWillAppear(false)
    viewController.viewDidAppear(false)

    // when: make a router for its view and start it
    let router = Router(mockViewsIn: viewController.view)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)

    // then: the root view appears
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }
  #endif

  func test_appearanceSource_alreadyVisible_navigationView_inWindow() {
    // given: a router for a visible view in a window
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(mockViewsIn: hostingView, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let page = PlainPage()
    var isInWindow: [Bool] = []
    let observation = page.viewAppearance.observe { [unowned page] _ in // swiftlint:disable:this unowned_variable_capture
      isInWindow.append(page.window != nil)
    }

    // when: start it with a page
    router.start(navigationView: page)

    // then: the page is in the window when it appears
    expect(isInWindow) == [true, true]
    _ = observation
  }

  func test_appearanceSource_appearsAfterStart_navigationView_inWindow() {
    // given: a started router in a window, whose source hasn't appeared
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let source = MockAppearanceSource()
    let router = Router(mockViewsIn: hostingView, appearanceSource: source)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    var isInWindow: [Bool] = []
    let observation = page.viewAppearance.observe { [unowned page] _ in // swiftlint:disable:this unowned_variable_capture
      isInWindow.append(page.window != nil)
    }
    router.start(navigationView: page)
    expect(pageRecorder.events) == []

    // when: the source appears
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the page appears, in the window for both events
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(isInWindow) == [true, true]
    _ = observation
  }

  func test_appearanceSource_presentFromFirstViewDidAppear() {
    // given: a router with a visible source, and a root view that presents a view once it appears
    let clock = DebounceClock()
    defer { clock.reset() }
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    let observation = root.viewAppearance.observe { [unowned router] in // swiftlint:disable:this unowned_variable_capture
      if $0 == .viewDidAppear {
        router.present(presented, animated: false)
      }
    }
    clock.advancePastDebounce()

    // when: the router starts
    router.start(rootView: root)

    // then: the view is presented and the root view is covered, without an assertion
    expect(factory.presentingViews.first?.presentedPages.first) === presented
    expect(assertionMessages) == []
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
    _ = observation
  }

  func test_appearanceSource_presentFromFirstViewWillAppear() {
    // given: a router with a visible source, and a root view that presents a view when it is about to appear
    let clock = DebounceClock()
    defer { clock.reset() }
    let router = Router(mockViewsIn: BaseView(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    let observation = root.viewAppearance.observe { [unowned router] in // swiftlint:disable:this unowned_variable_capture
      if $0 == .viewWillAppear {
        router.present(presented, animated: false)
      }
    }
    clock.advancePastDebounce()

    // when: the router starts
    router.start(rootView: root)

    // then: the presented view appears, and the covered root view doesn't finish appearing
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(rootRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    _ = observation
  }

  func test_appearanceSource_disappearsDuringDismiss() throws {
    for isNavigation in [false, true] {
      // given: a visible router that is dismissing its only presented view
      let clock = DebounceClock()
      defer { clock.reset() }
      let source = MockAppearanceSource(.viewDidAppear)
      let factory = MockRouterViewFactory()
      let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: source)
      let root = PlainPage()
      if isNavigation {
        router.start(navigationView: root)
      } else {
        router.start(rootView: root)
      }
      let presented = TestView()
      clock.advancePastDebounce()
      router.present(presented, animated: false)
      factory.completesImmediately = false
      clock.advancePastDebounce()
      router.dismiss(animated: true)
      let rootRecorder = AppearanceRecorder(root)

      // when: the source disappears, then the dismissal finishes
      source.send(.viewWillDisappear)
      source.send(.viewDidDisappear)
      factory.completePendingTransitions()

      // then: both views are hidden, and the root view doesn't appear
      expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
      expect(presented.viewAppearance.value) == .viewDidDisappear

      // when: the source appears again
      rootRecorder.reset()
      source.send(.viewWillAppear)
      source.send(.viewDidAppear)

      // then: the root view appears
      expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
    }
  }

  func test_appearanceSource_disappearsDuringDismiss_rootViewLetGoEarly() {
    // given: a visible router that is dismissing a view, whose presenting view lets the root view go before it completes
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource(.viewDidAppear)
    let factory = EarlyReleaseFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: source)
    let root = TestView()
    router.start(rootView: root)
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    clock.advancePastDebounce()
    router.dismiss(animated: true)
    expect(root.viewAppearance.value) == .viewDidAppear

    // when: the source disappears, then the dismissal finishes
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)
    factory.presentingView?.finishDismiss()

    // then: the root view has disappeared
    expect(root.viewAppearance.value) == .viewDidDisappear
  }

  func test_appearanceSource_presentBeforeAppearing() {
    // given: a router whose source hasn't appeared, which presented a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource()
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    expect(presentedRecorder.events) == []

    // when: the source appears
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the presented view has appeared once
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_appearanceSource_presentWhileAppearingOrDisappearing() {
    let clock = DebounceClock()
    defer { clock.reset() }

    // given: a router whose source is appearing, which presents a view
    do {
      let source = MockAppearanceSource()
      let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
      let root = TestView()
      let rootRecorder = AppearanceRecorder(root)
      router.start(rootView: root)
      source.send(.viewWillAppear)
      let presented = TestView()
      let presentedRecorder = AppearanceRecorder(presented)
      clock.advancePastDebounce()
      router.present(presented, animated: false)

      // when: the source appears
      source.send(.viewDidAppear)

      // then: the presented view has appeared once, and the covered root view has disappeared
      expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear]
      expect(rootRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    }

    // given: a router whose source is disappearing, which presents a view
    do {
      let source = MockAppearanceSource(.viewDidAppear)
      let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
      let root = TestView()
      router.start(rootView: root)
      let rootRecorder = AppearanceRecorder(root)
      source.send(.viewWillDisappear)
      let presented = TestView()
      let presentedRecorder = AppearanceRecorder(presented)
      clock.advancePastDebounce()
      router.present(presented, animated: false)

      // when: the source disappears
      source.send(.viewDidDisappear)

      // then: the presented view never appeared, and the covered root view has disappeared once
      expect(presentedRecorder.events) == []
      expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    }
  }

  func test_appearanceSource_presentChildRouterBeforeAppearing() {
    // given: a router whose source hasn't appeared, which presented a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource()
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)

    expect(childRootRecorder.events) == []

    // when: the source appears
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the child router's root view has appeared once
    expect(childRootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_appearanceSource_pushBeforeAppearing() {
    // given: a router whose source hasn't appeared, which pushed a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource()
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(navigationView: PlainPage())
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    clock.advancePastDebounce()
    router.push(page, animated: false)

    expect(pageRecorder.events) == []

    // when: the source appears
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the page has appeared once
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_appearanceSource_presentedView() {
    // given: a router with an appearance source that presented a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource()
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)
    presentedRecorder.reset()

    // when: the source's view disappears
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)

    // then: the presented view disappears too
    expect(presentedRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
  }

  func test_window_childRouter() {
    // given: a router without an appearance source in a window, whose root view appeared
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(mockViewsIn: hostingView)
    let root = TestView()
    router.start(rootView: root)
    expect(root.viewAppearance.value) == .viewDidAppear

    // when: make, start and present a child router in the same turn
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)

    // then: the child router's root view appears once
    expect(childRoot.viewAppearance.value).toEventually(beEqual(to: .viewDidAppear))
    wait(timeout: 0.1)
    expect(childRootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_window_startBeforeWindow_rootView() {
    // given: a started router without an appearance source, whose hosting view isn't in a window
    let hostingView = BaseView()
    let router = Router(mockViewsIn: hostingView)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    var isInWindow: [Bool] = []
    let observation = root.viewAppearance.observe { [unowned root] _ in // swiftlint:disable:this unowned_variable_capture
      isInWindow.append(root.window != nil)
    }
    router.start(rootView: root)
    expect(rootRecorder.events) == []

    // when: the hosting view enters a window
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }

    // then: the root view appears, in the window
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(isInWindow) == [true, true]
    _ = observation
  }

  func test_window_startBeforeWindow_navigationView() {
    // given: a started router without an appearance source, whose hosting view isn't in a window
    let hostingView = BaseView()
    let router = Router(mockViewsIn: hostingView)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    var isInWindow: [Bool] = []
    let observation = page.viewAppearance.observe { [unowned page] _ in // swiftlint:disable:this unowned_variable_capture
      isInWindow.append(page.window != nil)
    }
    router.start(navigationView: page)
    expect(pageRecorder.events) == []

    // when: the hosting view enters a window
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }

    // then: the page appears, in the window for both events
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(isInWindow) == [true, true]
    _ = observation
  }

  func test_window_plainHostingView() {
    // given: a started router in a plain view, which isn't in a window
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = View()
    let router = Router(mockViewsIn: hostingView)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)
    expect(rootRecorder.events) == []

    // when: the hosting view enters a window
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }

    // then: the root view appears
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]

    // when: the router presents a view
    let presented = TestView()
    let presentedRecorder = AppearanceRecorder(presented)
    clock.advancePastDebounce()
    router.present(presented, animated: false)

    // then: the presented view appears
    expect(presentedRecorder.events).toEventually(beEqual(to: [.viewWillAppear, .viewDidAppear]))

    // when: the hosting view leaves the window
    #if canImport(AppKit)
    hostingView.window?.contentView = NSView()
    #endif
    #if canImport(UIKit)
    hostingView.removeFromSuperview()
    #endif

    // then: the presented view disappears
    expect(presentedRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_window_leavesAndMoves() {
    // given: a router without an appearance source in a view in a window
    let container = BaseView()
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let hostingView = BaseView()
    container.addSubview(hostingView)
    let router = Router(mockViewsIn: hostingView)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
    rootRecorder.reset()

    // when: the hosting view leaves the window
    hostingView.removeFromSuperview()

    // then: the root view disappears
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    rootRecorder.reset()

    // when: the hosting view enters the window again
    container.addSubview(hostingView)

    // then: the root view appears again
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
    rootRecorder.reset()

    // when: the hosting view moves to another window
    let otherContainer = BaseView()
    let otherWindow = RouterTestWindow(view: otherContainer)
    defer { otherWindow.close() }
    otherContainer.addSubview(hostingView)

    // then: the root view ends appeared, with balanced calls
    expect(root.viewAppearance.value) == .viewDidAppear
    expect(rootRecorder.events.filter { $0 == .viewDidAppear }.count) == rootRecorder.events.filter { $0 == .viewDidDisappear }.count
  }

  func test_window_releasesRouter() {
    // given: a router without an appearance source, whose hosting view outlives it
    let hostingView = BaseView()
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    weak var weakRouter: Router?
    autoreleasepool {
      let router = Router(mockViewsIn: hostingView)
      weakRouter = router
      router.start(rootView: TestView())
    }

    // then: the router is released
    expect(weakRouter).toEventually(beNil())
  }

  func test_window_hostingViewSubviewsReplaced() {
    // given: a router without an appearance source in a view in a window
    let container = BaseView()
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let hostingView = BaseView()
    container.addSubview(hostingView)
    let router = Router(mockViewsIn: hostingView)
    let root = TestView()
    router.start(rootView: root)
    expect(root.viewAppearance.value) == .viewDidAppear
    let contentView = hostingView.subviews[0]

    // when: the hosting view's subviews are replaced, keeping the router's view
    #if canImport(AppKit)
    hostingView.subviews = [contentView, View()]
    #endif
    #if canImport(UIKit)
    let accessoryView = View()
    hostingView.addSubview(accessoryView)
    accessoryView.removeFromSuperview()
    hostingView.addSubview(View())
    #endif
    expect(contentView.superview) === hostingView

    // then: the root view stays appeared
    expect(root.viewAppearance.value) == .viewDidAppear

    // when: the hosting view leaves the window
    hostingView.removeFromSuperview()

    // then: the root view disappears
    expect(root.viewAppearance.value) == .viewDidDisappear

    // when: the hosting view enters the window again
    container.addSubview(hostingView)

    // then: the root view appears again
    expect(root.viewAppearance.value) == .viewDidAppear
  }

  func test_init_leavesHostingViewAlone() {
    // given: a router that never starts
    let hostingView = BaseView()
    autoreleasepool {
      _ = Router(mockViewsIn: hostingView)
    }

    // then: it adds nothing to the hosting view
    expect(hostingView.subviews.isEmpty) == true

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessage = message
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: another router starts in the hosting view
    let router = Router(mockViewsIn: hostingView)
    let root = TestView()
    router.start(rootView: root)

    // then: it shows its root view without asserting
    expect(assertionMessage) == nil
    expect(hostingView.routerSubviews) == [root]
  }

  func test_start_inWindow_fullSizeOnAppear() {
    // given: a router without an appearance source, for a hosting view in a window
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(mockViewsIn: hostingView)
    let root = TestView()
    var sizesOnEvents: [CGSize] = []
    let cancellable = root.viewAppearance.publisher.dropFirst().sink { _ in
      sizesOnEvents.append(root.bounds.size)
    }
    defer { cancellable.cancel() }

    // when: the router starts
    router.start(rootView: root)

    // then: the root view is full size when it appears
    expect(sizesOnEvents) == [hostingView.bounds.size, hostingView.bounds.size]
  }

  #if canImport(AppKit)
  func test_start_hostingViewSubviewsChangedBeforeStart() {
    // given: a router for a hosting view in a window, whose subviews change before the router starts
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(mockViewsIn: hostingView)
    hostingView.subviews = [View()]
    let background = View(frame: hostingView.bounds)
    hostingView.addSubview(background)

    // when: the router starts
    let root = TestView()
    router.start(rootView: root)
    hostingView.layoutSubtreeIfNeeded()

    // then: the root view is in front of the other subviews, and appears
    expect(hostingView.subviews.last) === root.superview
    expect(hostingView.hitTest(CGPoint(x: 50, y: 50))) === root
    expect(root.viewAppearance.value) == .viewDidAppear
  }
  #endif

  #if canImport(UIKit)
  func test_window_viewControllerNotASource() {
    // given: a hosting view in a window, whose view controller is not an appearance source
    let hostingView = BaseView()
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessage = message
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: make a router for it and start it
    let router = Router(mockViewsIn: hostingView)
    let root = TestView()
    let rootRecorder = AppearanceRecorder(root)
    router.start(rootView: root)

    // then: it doesn't assert, and the root view appears as the hosting view is in a window
    expect(assertionMessage) == nil
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }
  #endif

  // MARK: - Child Router Appearance

  func test_childRouterAppearance_notPresented() {
    // given: a visible router, and a started child router that isn't presented
    let source = MockAppearanceSource(.viewDidAppear)
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)

    // when: the source's view disappears and appears
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the child router's root view gets nothing
    expect(childRootRecorder.events) == []
  }

  func test_childRouterAppearance_presentedAfterSourceAppears() {
    // given: a router whose source hasn't appeared, and a started child router that isn't presented
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource()
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)

    // when: the source appears
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the child router's root view gets nothing
    expect(childRootRecorder.events) == []

    // when: the router presents the child router
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)

    // then: the child router's root view appears once
    expect(childRootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_childRouterAppearance_dismissedWhileSourceDisappeared() {
    // given: a visible router that presented a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource(.viewDidAppear)
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    childRootRecorder.reset()

    // when: the source's view disappears, then the router dismisses the child router
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the child router's root view disappears once
    expect(childRootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
  }

  func test_childRouterAppearance_dismissed() {
    // given: a visible router that presented and dismissed a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource(.viewDidAppear)
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    clock.advancePastDebounce()
    childRouter.dismiss(animated: false)
    expect(childRootRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
    childRootRecorder.reset()

    // when: the source's view disappears and appears
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the child router's root view gets nothing
    expect(childRootRecorder.events) == []
  }

  func test_childRouterAppearance_presentedAgain() {
    // given: a visible router that presented and dismissed a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource(.viewDidAppear)
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    clock.advancePastDebounce()
    childRouter.dismiss(animated: false)
    childRootRecorder.reset()

    // when: the router presents the child router again
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)

    // then: the child router's root view appears again
    expect(childRootRecorder.events) == [.viewWillAppear, .viewDidAppear]
    childRootRecorder.reset()

    // when: the source's view disappears
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)

    // then: the child router's root view disappears once
    expect(childRootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
  }

  func test_childRouterAppearance_navigationView() {
    // given: a visible router that presented a child router with a navigation view
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource(.viewDidAppear)
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    childRouter.start(navigationView: page)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
    pageRecorder.reset()

    // when: the source's view disappears
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)

    // then: the child router's page disappears once
    expect(pageRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
  }

  func test_childRouterAppearance_presentedView() {
    // given: a visible router that presented a child router, which presented a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource(.viewDidAppear)
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    let presented = TestView()
    clock.advancePastDebounce()
    childRouter.present(presented, animated: false)
    let childRootRecorder = AppearanceRecorder(childRoot)
    let presentedRecorder = AppearanceRecorder(presented)

    // when: the source's view disappears and appears
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the presented view follows, and the covered root view gets nothing
    expect(presentedRecorder.events) == [.viewWillDisappear, .viewDidDisappear, .viewWillAppear, .viewDidAppear]
    expect(childRootRecorder.events) == []

    // when: the parent router dismisses the child router
    presentedRecorder.reset()
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the presented view disappears, and the covered root view gets nothing
    expect(presentedRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(childRootRecorder.events) == []
  }

  func test_childRouterAppearance_nestedChildRouter() {
    // given: a visible router that presented a child router, which presented its own child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource(.viewDidAppear)
    let router = Router(mockViewsIn: BaseView(), appearanceSource: source)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    let grandchildRouter = Router(parentRouter: childRouter)
    let grandchildRoot = TestView()
    grandchildRouter.start(rootView: grandchildRoot)
    clock.advancePastDebounce()
    childRouter.present(grandchildRouter, animated: false)
    let childRootRecorder = AppearanceRecorder(childRoot)
    let grandchildRootRecorder = AppearanceRecorder(grandchildRoot)

    // when: the source's view disappears
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)

    // then: the innermost root view disappears once, and the covered root view gets nothing
    expect(grandchildRootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(childRootRecorder.events) == []
  }

  func test_childRouterAppearance_dismissed_withoutOtherOwners() {
    // given: a router that presented a child router, which nothing else owns
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(rootView: TestView())
    let childRoot = TestView()
    let childRootRecorder = AppearanceRecorder(childRoot)
    weak var weakChildRouter: Router?
    autoreleasepool {
      let childRouter = Router(parentRouter: router)
      weakChildRouter = childRouter
      childRouter.start(rootView: childRoot)
      clock.advancePastDebounce()
      router.present(childRouter, animated: false)
    }
    expect(childRootRecorder.events) == [.viewWillAppear, .viewDidAppear]
    childRootRecorder.reset()

    // when: the router dismisses it, and the dismissal hasn't finished
    factory.completesImmediately = false
    autoreleasepool {
      clock.advancePastDebounce()
      router.dismiss(animated: true)
    }

    // then: the child router is alive, and its root view starts disappearing
    expect(weakChildRouter) != nil
    expect(childRootRecorder.events) == [.viewWillDisappear]

    // when: the dismissal finishes
    autoreleasepool {
      factory.completePendingTransitions()
    }

    // then: the child router's root view disappears, and the child router is released
    expect(childRootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(weakChildRouter).toEventually(beNil())
  }

  func test_dismiss_unfinished_releasesPresentingView_twoPresentedViews() {
    // given: a router that presented two views
    let clock = DebounceClock()
    defer { clock.reset() }
    weak var weakPresentingView: MockPresentingView?
    autoreleasepool {
      let factory = MockRouterViewFactory()
      let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
      router.start(rootView: TestView())
      for _ in 0 ..< 2 {
        clock.advancePastDebounce()
        router.present(TestView(), animated: false)
      }
      weakPresentingView = factory.presentingViews.first
      expect(weakPresentingView) != nil

      // when: the router dismisses the top view, and goes away before the dismissal finishes
      factory.completesImmediately = false
      clock.advancePastDebounce()
      router.dismiss(animated: false)
    }

    // then: the presenting view is released
    expect(weakPresentingView) == nil
  }

  func test_dismiss_finishesAfterRouterIsReleased() {
    // given: a router that is dismissing a view, and is released before the dismissal finishes
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    autoreleasepool {
      let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
      router.start(rootView: TestView())
      clock.advancePastDebounce()
      router.present(TestView(), animated: false)
      factory.completesImmediately = false
      clock.advancePastDebounce()
      router.dismiss(animated: false)
    }
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: the dismissal finishes
    factory.completePendingTransitions()

    // then: nothing asserts
    expect(assertionMessages) == []
  }

  func test_dismiss_unfinished_releasesPresentingView() {
    // given: a router that presented a view, with views that don't finish transitions by themselves
    let clock = DebounceClock()
    defer { clock.reset() }
    weak var weakRouter: Router?
    weak var weakPresentingView: MockPresentingView?
    autoreleasepool {
      let factory = MockRouterViewFactory()
      let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
      router.start(rootView: TestView())
      clock.advancePastDebounce()
      router.present(TestView(), animated: false)
      weakRouter = router
      weakPresentingView = factory.presentingViews.first
      expect(weakPresentingView) != nil

      // when: the router dismisses the view, and the router goes away before the dismissal finishes
      factory.completesImmediately = false
      clock.advancePastDebounce()
      router.dismiss(animated: false)
    }

    // then: the router and the presenting view are released
    expect(weakRouter) == nil
    expect(weakPresentingView) == nil
  }

  // MARK: - Logger

  func test_logger() {
    // given: a router
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    expect(router.logger == nil) == true

    // when: attach a logger
    let logger = Logger(tag: "test", isEnabled: false)
    router.logger(logger)

    // then: the router uses it
    expect(router.logger) === logger

    // when: attach a logger by its tag
    router.logger(tag: "router")

    // then: the router uses a logger with the tag
    expect(router.logger?.tag) == "router"

    // when: attach a logger without a tag
    router.logger()

    // then: the tag tells the router apart
    expect(router.logger?.tag) == "\(ChouTi.rawPointer(router))"

    // when: remove the logger
    router.logger(nil)

    // then: the router has none
    expect(router.logger == nil) == true
  }

  // MARK: - Accepted and Ignored Calls

  func test_results() {
    // given: a router showing a navigation view
    let clock = DebounceClock()
    defer { clock.reset() }
    let router = Router(mockViewsIn: BaseView(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(navigationView: PlainPage())

    // then: calls that come one after another are accepted
    clock.advancePastDebounce()
    expect(router.push(PlainPage(), animated: false)) == true
    clock.advancePastDebounce()
    expect(router.pop(animated: false)) == true
    clock.advancePastDebounce()
    expect(router.pop(animated: false)) == true // at the root page
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: false)) == true
    clock.advancePastDebounce()
    expect(router.dismiss(animated: false)) == true
    let childRouter = Router(parentRouter: router)
    childRouter.start(rootView: TestView())
    clock.advancePastDebounce()
    expect(router.present(childRouter, animated: false)) == true
    clock.advancePastDebounce()
    expect(childRouter.dismiss(animated: false)) == true
  }

  func test_results_withinDebounceInterval() {
    // given: a router that just pushed a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let router = Router(mockViewsIn: BaseView(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(navigationView: PlainPage())
    let childRouter = Router(parentRouter: router)
    childRouter.start(rootView: TestView())
    clock.advancePastDebounce()
    expect(router.push(PlainPage(), animated: false)) == true

    // then: calls that come right after it are ignored
    var isCompleted = false
    expect(router.push(PlainPage(), animated: false, completion: { isCompleted = true })) == false
    expect(router.pop(animated: false, completion: { isCompleted = true })) == false
    expect(router.present(TestView(), animated: false)) == false
    expect(router.present(childRouter, animated: false)) == false
    expect(isCompleted) == false

    // when: present a view
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: false)) == true

    // then: a dismissal that comes right after it is ignored, and a later one is accepted
    expect(router.dismiss(animated: false)) == false
    clock.advancePastDebounce()
    expect(router.dismiss(animated: false)) == true
  }

  func test_results_childRouterDismiss() {
    // given: a router that just presented a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    expect(router.present(childRouter, animated: false)) == true

    // when: the child router dismisses right after it
    let isAccepted = childRouter.dismiss(animated: false)

    // then: the parent router ignores it, and the child router stays
    expect(isAccepted) == false
    expect(childRoot.isDescendant(of: hostingView)) == true

    // when: the child router dismisses later
    clock.advancePastDebounce()

    // then: the parent router dismisses it
    expect(childRouter.dismiss(animated: false)) == true
    expect(childRoot.isDescendant(of: hostingView)) == false
  }

  func test_results_duringPresent() {
    // given: a router that is presenting a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    childRouter.start(rootView: TestView())
    factory.completesImmediately = false
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: true)) == true

    // then: other presentations and dismissals are ignored
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: true)) == false
    clock.advancePastDebounce()
    expect(router.present(childRouter, animated: true)) == false

    // then: a dismissal is accepted
    clock.advancePastDebounce()
    expect(router.dismiss(animated: true)) == true
    factory.completePendingTransitions()
  }

  func test_results_duringDismiss() {
    // given: a router that presented two views, and is dismissing the top one
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(rootView: TestView())
    for _ in 0 ..< 2 {
      clock.advancePastDebounce()
      router.present(TestView(), animated: false)
    }
    factory.completesImmediately = false
    clock.advancePastDebounce()
    expect(router.dismiss(animated: true)) == true

    // then: another dismissal is ignored
    clock.advancePastDebounce()
    expect(router.dismiss(animated: true)) == false

    // then: a presentation is accepted
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: true)) == true
    factory.completePendingTransitions()
  }

  func test_results_duringDismissOfLastView() {
    // given: a router that is dismissing its only presented view
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(rootView: TestView())
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    factory.completesImmediately = false
    clock.advancePastDebounce()
    router.dismiss(animated: true)

    // when: dismiss again before the dismissal finishes
    clock.advancePastDebounce()
    let isAccepted = router.dismiss(animated: true)

    // then: it is ignored without an assertion
    expect(isAccepted) == false
    factory.completePendingTransitions()
  }

  func test_results_duringDismiss_presentingViewAsRoot() {
    // given: a visible router whose root view is a presenting view, which is dismissing its only presented view
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = factory.makePresentingView(rootPage: TestView())
    router.start(rootView: root)
    expect(root.viewAppearance.value) == .viewDidAppear
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    factory.completesImmediately = false
    clock.advancePastDebounce()
    expect(router.dismiss(animated: true)) == true
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: dismiss again before the dismissal finishes
    clock.advancePastDebounce()
    let isAccepted = router.dismiss(animated: true)

    // then: it is ignored without an assertion
    expect(isAccepted) == false
    expect(assertionMessages) == []
    factory.completePendingTransitions()
  }

  // MARK: - Overlapping Presentations and Dismissals

  func test_dismiss_duringPresent() throws {
    for isNavigation in [false, true] {
      // given: a visible router that is presenting a view
      let clock = DebounceClock()
      defer { clock.reset() }
      let hostingView = BaseView()
      let factory = MockRouterViewFactory()
      let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
      let root = PlainPage()
      if isNavigation {
        router.start(navigationView: root)
      } else {
        router.start(rootView: root)
      }
      let rootView = try hostingView.routerSubviews.first.unwrap()
      let rootRecorder = AppearanceRecorder(root)
      let page = TestView()
      let pageRecorder = AppearanceRecorder(page)
      factory.completesImmediately = false
      clock.advancePastDebounce()
      router.present(page, animated: true)
      let presentingView = try factory.presentingViews.first.unwrap()

      // when: dismiss the view before it is in place
      clock.advancePastDebounce()
      expect(router.dismiss(animated: true)) == true

      // then: the same presenting view dismisses it
      expect(presentingView.presentedPages.isEmpty) == true
      expect(hostingView.routerSubviews) == [presentingView]
      expect(router.presentationView) === rootView

      // when: both transitions finish
      factory.completePendingTransitions()

      // then: the root view is back in the hosting view, and the page never appeared
      expect(hostingView.routerSubviews) == [rootView]
      expect(pageRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
      expect(rootRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
      expect(factory.presentingViews.count) == 1

      // then: the router can present again
      factory.completesImmediately = true
      clock.advancePastDebounce()
      expect(router.present(TestView(), animated: false)) == true
      expect(factory.presentingViews.count) == 2
    }
  }

  func test_present_duringDismiss() throws {
    for isNavigation in [false, true] {
      // given: a visible router that is dismissing a view
      let clock = DebounceClock()
      defer { clock.reset() }
      let hostingView = BaseView()
      let factory = MockRouterViewFactory()
      let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
      let root = PlainPage()
      if isNavigation {
        router.start(navigationView: root)
      } else {
        router.start(rootView: root)
      }
      let rootView = try hostingView.routerSubviews.first.unwrap()
      let first = TestView()
      clock.advancePastDebounce()
      router.present(first, animated: false)
      let presentingView = try factory.presentingViews.first.unwrap()
      factory.completesImmediately = false
      clock.advancePastDebounce()
      router.dismiss(animated: true)
      let rootRecorder = AppearanceRecorder(root)

      // when: present another view before the dismissal finishes
      let second = TestView()
      let secondRecorder = AppearanceRecorder(second)
      clock.advancePastDebounce()
      expect(router.present(second, animated: true)) == true

      // then: the same presenting view presents it
      expect(presentingView.presentedPages.map { $0 as View }) == [second]
      expect(factory.presentingViews.count) == 1

      // when: both transitions finish
      factory.completePendingTransitions()

      // then: the presenting view stays, and shows the second view
      expect(hostingView.routerSubviews) == [presentingView]
      expect(router.presentationView) === presentingView
      expect(first.superview) == nil
      expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
      expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

      // when: dismiss it
      factory.completesImmediately = true
      clock.advancePastDebounce()
      router.dismiss(animated: false)

      // then: the root view is back in the hosting view
      expect(hostingView.routerSubviews) == [rootView]
      expect(root.viewAppearance.value) == .viewDidAppear
    }
  }

  func test_present_sameView_duringDismiss() throws {
    // given: a visible router that is dismissing a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(rootView: TestView())
    let page = TestView()
    clock.advancePastDebounce()
    router.present(page, animated: false)
    let presentingView = try factory.presentingViews.first.unwrap()
    let pageRecorder = AppearanceRecorder(page)
    factory.completesImmediately = false
    clock.advancePastDebounce()
    router.dismiss(animated: true)

    // when: present the same view again, then both transitions finish
    clock.advancePastDebounce()
    expect(router.present(page, animated: true)) == true
    factory.completePendingTransitions()

    // then: the view is presented
    expect(hostingView.routerSubviews) == [presentingView]
    expect(page.isDescendant(of: presentingView)) == true
    expect(pageRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_presentAndDismiss_alternating() throws {
    // given: a router that is presenting a view
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    factory.completesImmediately = false
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let page = TestView()
    clock.advancePastDebounce()
    router.present(page, animated: true)

    // when: dismiss and present it in turn, before any transition finishes
    for _ in 0 ..< 3 {
      clock.advancePastDebounce()
      expect(router.dismiss(animated: true)) == true
      clock.advancePastDebounce()
      expect(router.present(page, animated: true)) == true
    }
    clock.advancePastDebounce()
    expect(router.dismiss(animated: true)) == true

    // when: all transitions finish
    factory.completePendingTransitions()

    // then: the root view is back, with one presenting view made
    expect(hostingView.routerSubviews) == [root]
    expect(root.viewAppearance.value) == .viewDidAppear
    expect(page.viewAppearance.value) == .viewDidDisappear
    expect(factory.presentingViews.count) == 1
  }

  func test_dismiss_duringPresent_overAnotherView() throws {
    // given: a router that presented a view, and is presenting another one over it
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let first = TestView()
    clock.advancePastDebounce()
    router.present(first, animated: false)
    let presentingView = try factory.presentingViews.first.unwrap()
    factory.completesImmediately = false
    clock.advancePastDebounce()
    router.present(TestView(), animated: true)

    // when: dismiss it before it is in place, then both transitions finish
    clock.advancePastDebounce()
    expect(router.dismiss(animated: true)) == true
    factory.completePendingTransitions()

    // then: the first view stays
    expect(hostingView.routerSubviews) == [presentingView]
    expect(presentingView.presentedPages.map { $0 as View }) == [first]
    expect(first.viewAppearance.value) == .viewDidAppear

    // when: dismiss the first view
    factory.completesImmediately = true
    clock.advancePastDebounce()
    expect(router.dismiss(animated: false)) == true

    // then: the root view is back
    expect(hostingView.routerSubviews) == [root]
  }

  func test_childRouter_dismiss_duringPresent() throws {
    // given: a router that is presenting a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    factory.completesImmediately = false
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    childRouter.start(rootView: childRoot)
    let childRecorder = AppearanceRecorder(childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: true)

    // when: the child router dismisses itself before it is in place, then both transitions finish
    clock.advancePastDebounce()
    expect(childRouter.dismiss(animated: true)) == true
    factory.completePendingTransitions()

    // then: the root view is back, and the child router's root never appeared
    expect(hostingView.routerSubviews) == [root]
    expect(childRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_childRouter_present_duringDismiss() throws {
    // given: a router that is dismissing a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    let childRecorder = AppearanceRecorder(childRoot)
    factory.completesImmediately = false
    clock.advancePastDebounce()
    childRouter.dismiss(animated: true)

    // when: present the child router again, then both transitions finish
    clock.advancePastDebounce()
    expect(router.present(childRouter, animated: true)) == true
    factory.completePendingTransitions()

    // then: the child router is presented, and can be dismissed
    expect(childRoot.isDescendant(of: hostingView)) == true
    expect(childRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
    factory.completesImmediately = true
    clock.advancePastDebounce()
    expect(childRouter.dismiss(animated: false)) == true
    expect(hostingView.routerSubviews) == [root]
  }

  func test_present_duringPushOrPop() throws {
    // given: a router that is dismissing a view over a navigation view
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(navigationView: PlainPage())
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    factory.completesImmediately = false
    clock.advancePastDebounce()
    router.dismiss(animated: true)

    // when: push a page during the dismissal
    clock.advancePastDebounce()
    expect(router.push(PlainPage(), animated: true)) == true

    // then: a presentation is ignored until the push finishes
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: true)) == false
    factory.completePendingTransitions()
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: true)) == true
    factory.completePendingTransitions()
  }

  func test_appearanceSource_disappearsDuringOverlap() throws {
    // given: a visible router that presents a view during a dismissal
    let clock = DebounceClock()
    defer { clock.reset() }
    let source = MockAppearanceSource(.viewDidAppear)
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: source)
    let root = TestView()
    router.start(rootView: root)
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    factory.completesImmediately = false
    clock.advancePastDebounce()
    router.dismiss(animated: true)
    let page = TestView()
    clock.advancePastDebounce()
    router.present(page, animated: true)
    clock.advancePastDebounce()
    router.dismiss(animated: true)

    // when: the source disappears, then all transitions finish
    source.send(.viewWillDisappear)
    source.send(.viewDidDisappear)
    factory.completePendingTransitions()

    // then: both views are hidden
    expect(root.viewAppearance.value) == .viewDidDisappear
    expect(page.viewAppearance.value) == .viewDidDisappear

    // when: the source appears again
    source.send(.viewWillAppear)
    source.send(.viewDidAppear)

    // then: the root view appears
    expect(root.viewAppearance.value) == .viewDidAppear
  }

  // MARK: - Routing From Did Appear

  func test_dismiss_fromViewDidAppear_ofPresentedView() {
    // given: a visible router, and a view that dismisses itself once it appeared
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    factory.completesImmediately = false
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)
    var isAccepted: Bool?
    let observation = page.viewAppearance.observe { appearance in
      if appearance == .viewDidAppear {
        clock.advancePastDebounce()
        isAccepted = router.dismiss(animated: true)
      }
    }
    defer { observation.cancel() }
    clock.advancePastDebounce()
    router.present(page, animated: true)

    // when: the presentation finishes, then the dismissal
    factory.completePendingTransitions()
    expect(isAccepted) == true
    factory.completePendingTransitions()

    // then: the root view is back
    expect(hostingView.routerSubviews) == [root]
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
    expect(root.viewAppearance.value) == .viewDidAppear
  }

  func test_present_fromViewDidAppear_ofRootView_afterDismiss() throws {
    // given: a visible router that presented a view, whose root view presents another one once it appears again
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    let presentingView = try factory.presentingViews.first.unwrap()
    let page = TestView()
    var isAccepted: Bool?
    let observation = root.viewAppearance.observe { appearance in
      if appearance == .viewDidAppear, isAccepted == nil {
        clock.advancePastDebounce()
        isAccepted = router.present(page, animated: true)
      }
    }
    defer { observation.cancel() }
    factory.completesImmediately = false
    clock.advancePastDebounce()
    router.dismiss(animated: true)

    // when: the dismissal finishes, then the presentation
    factory.completePendingTransitions()
    expect(isAccepted) == true
    factory.completePendingTransitions()

    // then: the same presenting view shows the view
    expect(factory.presentingViews.count) == 1
    expect(hostingView.routerSubviews) == [presentingView]
    expect(page.viewAppearance.value) == .viewDidAppear

    // when: dismiss it
    factory.completesImmediately = true
    clock.advancePastDebounce()
    expect(router.dismiss(animated: false)) == true

    // then: the root view is back
    expect(hostingView.routerSubviews) == [root]
  }

  func test_childRouter_presentAndDismiss_fromViewDidAppear() {
    // given: a visible router, and a child router whose root dismisses it once it appeared
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    factory.completesImmediately = false
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    childRouter.start(rootView: childRoot)
    var isAccepted: Bool?
    let observation = childRoot.viewAppearance.observe { appearance in
      if appearance == .viewDidAppear {
        clock.advancePastDebounce()
        isAccepted = childRouter.dismiss(animated: true)
      }
    }
    defer { observation.cancel() }
    clock.advancePastDebounce()
    router.present(childRouter, animated: true)

    // when: the presentation finishes, then the dismissal
    factory.completePendingTransitions()
    expect(isAccepted) == true
    factory.completePendingTransitions()

    // then: the root view is back
    expect(hostingView.routerSubviews) == [root]
    expect(root.viewAppearance.value) == .viewDidAppear
  }

  func test_pushAndPop_duringDismiss() throws {
    // given: a router that is dismissing a view over a navigation view
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: hostingView, viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = PlainPage()
    router.start(navigationView: root)
    let navigationView = try factory.navigationViews.first.unwrap()
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    factory.completesImmediately = false
    clock.advancePastDebounce()
    router.dismiss(animated: true)

    // when: push two pages and pop one
    let first = PlainPage()
    let second = PlainPage()
    var completedCount = 0
    clock.advancePastDebounce()
    expect(router.push(first, animated: true, completion: { completedCount += 1 })) == true
    clock.advancePastDebounce()
    expect(router.push(second, animated: true, completion: { completedCount += 1 })) == true
    clock.advancePastDebounce()
    expect(router.pop(animated: true, completion: { completedCount += 1 })) == true

    // then: the navigation view has the first page
    expect(navigationView.pages.map { $0 as View }) == [root, first]

    // when: all transitions finish
    factory.completePendingTransitions()

    // then: the navigation view is back in the hosting view, every call completed, and the router can present
    expect(hostingView.routerSubviews) == [navigationView]
    expect(completedCount) == 3
    clock.advancePastDebounce()
    expect(router.present(TestView(), animated: false)) == true
  }

  // MARK: - Misuse

  func test_notStarted() {
    // given: a router that hasn't started
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    expect(router.presentationView) == nil
    expect(router.navigationView == nil) == true
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }
    let message = "uninitialized router, must call start(rootView:) or start(navigationView:) first."

    // when: call the router
    let calls: [() -> Bool] = [
      { router.push(PlainPage()) },
      { router.pop() },
      { router.present(TestView()) },
      { router.dismiss() },
    ]
    for call in calls {
      assertionMessages = []
      clock.advancePastDebounce()
      let isAccepted = call()

      // then: it asserts and ignores the call
      expect(isAccepted) == false
      expect(assertionMessages.last) == message
    }
    expect(host.hostingView.routerSubviews) == []
  }

  func test_start_twice() {
    for isNavigation in [false, true] {
      // given: a router that started
      let host = RouterTestHost()
      let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
      router.start(rootView: TestView())
      var assertionMessages: [String] = []
      Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
        assertionMessages.append(message)
      }
      defer { Assert.resetTestAssertionFailureHandler() }

      // when: start it again
      host.hostingView.routerSubviews.forEach { $0.removeFromSuperview() }
      if isNavigation {
        router.start(navigationView: PlainPage())
      } else {
        router.start(rootView: TestView())
      }

      // then: it asserts
      expect(assertionMessages.first) == "router can only start once"
    }
  }

  func test_pop_withoutNavigationView() {
    // given: a router showing a root view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: pop
    clock.advancePastDebounce()
    let isAccepted = router.pop(animated: false)

    // then: it asserts and keeps the root view
    expect(isAccepted) == false
    expect(assertionMessages.last?.hasPrefix("can't pop with state: root(")) == true
    expect(host.hostingView.routerSubviews) == [root]
  }

  func test_present_overChildRouter() {
    // given: a router that presented a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    childRouter.start(rootView: childRoot)
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: present a view over it
    clock.advancePastDebounce()
    let isAccepted = router.present(TestView(), animated: false)

    // then: it asserts, and the child router stays
    expect(isAccepted) == false
    expect(assertionMessages.last?.hasSuffix("can't present over it.")) == true
    expect(childRoot.isDescendant(of: host.hostingView)) == true
  }

  func test_present_childRouterThatPresents() {
    // given: a router, and a child router that presents a view or another child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    let presentingChildRouter = Router(parentRouter: router)
    presentingChildRouter.start(rootView: TestView())
    clock.advancePastDebounce()
    presentingChildRouter.present(TestView(), animated: false)
    let nestingChildRouter = Router(parentRouter: router)
    nestingChildRouter.start(rootView: TestView())
    let nestedRouter = Router(parentRouter: nestingChildRouter)
    nestedRouter.start(rootView: TestView())
    clock.advancePastDebounce()
    nestingChildRouter.present(nestedRouter, animated: false)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: present the child routers
    clock.advancePastDebounce()
    router.present(presentingChildRouter, animated: false)
    clock.advancePastDebounce()
    router.present(nestingChildRouter, animated: false)

    // then: it asserts, and the root view stays
    expect(assertionMessages) == [
      "child router already in present state?",
      "can't present a child router with a child router",
    ]
    expect(host.hostingView.routerSubviews) == [root]
  }

  func test_completion_calledTwice() {
    // given: a router with container views that call their completions twice
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    factory.completesTwice = true
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(navigationView: PlainPage())
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: push a page
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)

    // then: it asserts
    expect(assertionMessages) == ["unbalanced transition count"]

    // when: present a view
    assertionMessages = []
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)

    // then: it asserts
    expect(assertionMessages) == ["unbalanced transition count"]

    // then: the router still accepts calls
    factory.completesTwice = false
    clock.advancePastDebounce()
    expect(router.dismiss(animated: false)) == true
    clock.advancePastDebounce()
    expect(router.pop(animated: false)) == true
  }

  func test_push_withoutNavigationView() {
    // given: a router showing a root view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    host.appear(rootPage: root)

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessage = message
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: push a page
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)

    // then: it asserts and keeps the root view
    expect(assertionMessage?.hasPrefix("can't push with state: root(")) == true
    expect(host.hostingView.routerSubviews) == [root]
  }

  func test_dismiss_childRouterThatIsNotPresented() {
    // given: a router that presented a child router, and another child router that isn't presented
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    let childRoot = TestView()
    childRouter.start(rootView: childRoot)
    let otherChildRouter = Router(parentRouter: router)
    otherChildRouter.start(rootView: TestView())
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: the child router that isn't presented dismisses
    clock.advancePastDebounce()
    otherChildRouter.dismiss(animated: false)

    // then: it asserts, and the presented child router stays
    expect(assertionMessages) == ["the parent router doesn't present this child router"]
    expect(childRoot.isDescendant(of: host.hostingView)) == true
  }

  func test_dismiss_childRouterThatIsBeingDismissed() {
    // given: a router that is dismissing a child router
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(rootView: TestView())
    let childRouter = Router(parentRouter: router)
    childRouter.start(rootView: TestView())
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)
    factory.completesImmediately = false
    clock.advancePastDebounce()
    childRouter.dismiss(animated: true)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: the child router dismisses again before the dismissal finishes
    clock.advancePastDebounce()
    childRouter.dismiss(animated: true)

    // then: it is ignored
    expect(assertionMessages) == []
    factory.completePendingTransitions()
  }

  func test_present_childRouterOfAnotherRouter() {
    // given: a router, and a started child router of another router
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    let otherRouter = Router(mockViewsIn: BaseView(), appearanceSource: MockAppearanceSource())
    let childRouter = Router(parentRouter: otherRouter)
    childRouter.start(rootView: TestView())
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: present the child router
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)

    // then: it asserts, and the root view stays
    expect(assertionMessages) == ["child router must have correct parent router"]
    expect(factory.presentingViews.isEmpty) == true
    expect(host.hostingView.routerSubviews) == [root]
  }

  func test_push_completesOffTheMainThread() throws {
    // given: a router that is pushing a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: BaseView(), viewFactory: factory, appearanceSource: MockAppearanceSource())
    router.start(navigationView: PlainPage())
    factory.completesImmediately = false
    clock.advancePastDebounce()
    router.push(PlainPage(), animated: false)
    let navigationView = try factory.navigationViews.first.unwrap()
    var assertionFiles: [String] = []
    Assert.setTestAssertionFailureHandler { _, _, file, _, _ in
      assertionFiles.append("\(file)")
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: the navigation view calls the completion on another thread
    let completion = navigationView.takeFirstPendingTransition()
    let expectation = expectation(description: "completed")
    DispatchQueue.global().async {
      completion()
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 5)

    // then: the router asserts
    expect(assertionFiles.contains { $0.hasSuffix("Router.swift") }) == true
  }

  func test_present_unstartedChildRouter() {
    // given: a router, and a child router that hasn't started
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let factory = MockRouterViewFactory()
    let router = Router(hostingView: host.hostingView, viewFactory: factory, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    let childRouter = Router(parentRouter: router)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: present the child router
    clock.advancePastDebounce()
    router.present(childRouter, animated: false)

    // then: it asserts, and the root view stays
    expect(assertionMessages) == ["child router must be started."]
    expect(factory.presentingViews.isEmpty) == true
    expect(host.hostingView.routerSubviews) == [root]
    expect(router.presentationView) === root
  }

  func test_dismiss_withoutPresentedView() {
    // given: a router showing a root view
    let clock = DebounceClock()
    defer { clock.reset() }
    let host = RouterTestHost()
    let router = Router(mockViewsIn: host.hostingView, appearanceSource: host.appearanceSource)
    let root = TestView()
    router.start(rootView: root)
    host.appear(rootPage: root)

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessage = message
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: dismiss
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: it asserts and keeps the root view
    expect(assertionMessage?.hasPrefix("root state: root(")) == true
    expect(host.hostingView.routerSubviews) == [root]
  }
}

/// A factory that makes presenting views that let their root view go before a dismissal completes.
private final class EarlyReleaseFactory: RouterViewFactory {

  private(set) var presentingView: EarlyReleasePresentingView?

  func makePresentingView(rootPage: RouterPageType) -> PresentingViewType {
    let view = EarlyReleasePresentingView(rootPage: rootPage)
    presentingView = view
    return view
  }

  func makeNavigationView(rootPage: NavigationPageType) -> NavigationViewType {
    MockRouterViewFactory().makeNavigationView(rootPage: rootPage)
  }
}

private final class EarlyReleasePresentingView: BaseView, PresentingViewType {

  private let rootPage: RouterPageType
  private var pendingCompletion: BlockVoid?

  init(rootPage: RouterPageType) {
    self.rootPage = rootPage
    super.init(frame: .zero)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  func present(_ page: RouterPageType, animated: Bool, completion: BlockVoid?) {
    rootPage.updateViewAppearance(to: .viewDidDisappear)
    page.updateViewAppearance(to: .viewDidAppear)
    completion?()
  }

  func dismiss(animated: Bool, completion: BlockVoid?) {
    rootPage.updateViewAppearance(to: .viewDidAppear)
    pendingCompletion = completion
  }

  func finishDismiss() {
    pendingCompletion?()
    pendingCompletion = nil
  }
}
