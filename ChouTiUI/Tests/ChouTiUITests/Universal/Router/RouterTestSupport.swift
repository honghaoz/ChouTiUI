//
//  RouterTestSupport.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif
import Combine

import ComposeUI
@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

/// A view that can be shown as a page.
final class TestView: BaseView, RouterPageType {}

/// A page that can be pushed onto a navigation view.
final class PlainPage: BaseView, NavigationPageType {}

/// Records the appearance events a page receives.
final class AppearanceRecorder {

  private(set) var events: [RouterPageAppearance] = []

  private var observation: BindingObservation?

  init(_ page: RouterPageType) {
    observation = page.viewAppearance.observe { [weak self] in
      self?.events.append($0)
    }
  }

  /// Forgets the events received so far.
  func reset() {
    events = []
  }
}

/// A hosting view for a root router, with an appearance source that the test drives.
@MainActor
final class RouterTestHost {

  let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))

  /// The source to make the router with.
  let appearanceSource = MockAppearanceSource()

  /// Makes the hosting view appear.
  ///
  /// Call it after the router starts.
  func appear(rootPage: RouterPageType) {
    appearanceSource.send(.viewWillAppear)
    appearanceSource.send(.viewDidAppear)
    expect(rootPage.viewAppearance.value) == .viewDidAppear
  }
}

/// An appearance source whose events the test sends.
final class MockAppearanceSource: RouterAppearanceSource {

  private let subject: CurrentValueSubject<RouterPageAppearance, Never>

  /// - Parameter appearance: The current state, which each new subscriber gets.
  init(_ appearance: RouterPageAppearance = .viewDidDisappear) {
    subject = CurrentValueSubject(appearance)
  }

  var viewAppearancePublisher: AnyPublisher<RouterPageAppearance, Never> { subject.eraseToAnyPublisher() }

  /// Sends an appearance event.
  func send(_ appearance: RouterPageAppearance) {
    subject.send(appearance)
  }
}

#if canImport(UIKit)
/// A view controller that is the appearance source of its view.
final class MockRootViewController: UIViewController, RouterAppearanceSource {

  private let subject = CurrentValueSubject<RouterPageAppearance, Never>(.viewDidDisappear)

  var viewAppearancePublisher: AnyPublisher<RouterPageAppearance, Never> { subject.eraseToAnyPublisher() }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    subject.send(.viewWillAppear)
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    subject.send(.viewDidAppear)
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    subject.send(.viewWillDisappear)
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    subject.send(.viewDidDisappear)
  }
}
#endif

/// A window that shows a view, so that the view renders and animates.
@MainActor
final class RouterTestWindow {

  #if canImport(AppKit)
  private let window: NSWindow
  #endif

  #if canImport(UIKit)
  private let window: UIWindow
  #endif

  init(view: View) {
    let frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    #if canImport(AppKit)
    window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = view
    window.orderFront(nil)
    #endif

    #if canImport(UIKit)
    let viewController = UIViewController()
    viewController.view.frame = frame
    view.frame = frame
    viewController.view.addSubview(view)
    window = UIWindow(frame: frame)
    window.rootViewController = viewController
    window.isHidden = false
    #endif
  }

  /// Removes the window from the screen.
  func close() {
    #if canImport(AppKit)
    window.close()
    #endif

    #if canImport(UIKit)
    window.isHidden = true
    #endif
  }
}

// MARK: - Mock Container Views

extension View {

  /// The views that a router shows in this hosting view, which are in the router's content view.
  var routerSubviews: [View] {
    subviews.compactMap { $0 as? RouterContentView }.first?.subviews ?? []
  }
}

extension Router {

  /// Makes a root router that uses mock container views.
  convenience init(mockViewsIn hostingView: View, appearanceSource: RouterAppearanceSource? = nil) {
    self.init(hostingView: hostingView, viewFactory: MockRouterViewFactory(), appearanceSource: appearanceSource)
  }
}

/// A factory that makes mock container views and keeps them for the test.
final class MockRouterViewFactory: RouterViewFactory {

  /// Whether the views finish a transition right away. Otherwise, they wait for `completePendingTransitions()`.
  var completesImmediately = true

  /// Whether the views call their completions twice, which they must not do.
  var completesTwice = false

  /// Whether a presenting view adds its root page's view as soon as it is made, instead of leaving it for later.
  var presentingViewAddsRootViewWhenMade = false

  /// Whether a presenting view that adds its root page's view right away puts it in an inner container view.
  var presentingViewNestsRootView = false

  private(set) var presentingViews: [MockPresentingView] = []
  private(set) var navigationViews: [MockNavigationView] = []

  func makePresentingView(rootPage: RouterPageType) -> PresentingViewType {
    let view = MockPresentingView(rootPage: rootPage, factory: self)
    presentingViews.append(view)
    return view
  }

  func makeNavigationView(rootPage: NavigationPageType) -> NavigationViewType {
    let view = MockNavigationView(rootPage: rootPage, factory: self)
    navigationViews.append(view)
    return view
  }

  /// Finishes the transitions that are waiting.
  func completePendingTransitions() {
    for view in presentingViews {
      view.completePendingTransitions()
    }
    for view in navigationViews {
      view.completePendingTransitions()
    }
  }
}

/// A presenting view that records the pages a router presents, shows the top presented page, and sends the pages their
/// appearance events.
final class MockPresentingView: BaseView, PresentingViewType {

  let rootPage: RouterPageType
  private(set) var presentedPages: [RouterPageType] = []

  private unowned let factory: MockRouterViewFactory
  private var pendingCompletions: [BlockVoid] = []
  private var appearanceCoordinator: RouterPageAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  fileprivate init(rootPage: RouterPageType, factory: MockRouterViewFactory) {
    self.rootPage = rootPage
    self.factory = factory
    super.init(frame: .zero)
    if factory.presentingViewAddsRootViewWhenMade {
      if factory.presentingViewNestsRootView {
        let container = BaseView()
        addSubview(container)
        container.addSubview(rootPage)
      } else {
        addSubview(rootPage)
      }
    }
    appearanceCoordinator = RouterPageAppearanceCoordinator(container: self, page: rootPage)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  private var topPage: RouterPageType { presentedPages.last ?? rootPage }

  var pages: [RouterPageType] { [rootPage] + presentedPages }

  func present(_ page: RouterPageType, animated: Bool, completion: BlockVoid?) {
    let oldTopPage = topPage
    presentedPages.append(page)
    addSubview(page)
    transition(from: oldTopPage, to: page, completion: completion)
  }

  func dismiss(animated: Bool, completion: BlockVoid?) {
    guard let page = presentedPages.popLast() else {
      completion?()
      return
    }
    transition(from: page, to: topPage, completion: { [weak self] in
      // it can be presented again during the dismissal
      if self?.presentedPages.contains(where: { $0 === page }) != true {
        page.removeFromSuperview()
      }
      completion?()
    })
  }

  private func transition(from disappearingPage: RouterPageType, to appearingPage: RouterPageType, completion: BlockVoid?) {
    appearanceCoordinator.begin(from: disappearingPage, to: appearingPage)
    let completesTwice = factory.completesTwice
    let finish: BlockVoid = { [appearanceCoordinator] in
      appearanceCoordinator?.end(from: disappearingPage, to: appearingPage)
      completion?()
      if completesTwice {
        completion?()
      }
    }
    if factory.completesImmediately {
      finish()
    } else {
      pendingCompletions.append(finish)
    }
  }

  fileprivate func completePendingTransitions() {
    let completions = pendingCompletions
    pendingCompletions = []
    completions.forEach { $0() }
  }
}

/// A navigation view that records the pages a router pushes, adds its first page in layout, and sends the pages their
/// appearance events.
final class MockNavigationView: BaseView, NavigationViewType {

  private(set) var pages: [NavigationPageType]

  var onBack: (() -> Bool)?

  private unowned let factory: MockRouterViewFactory
  private var pendingCompletions: [BlockVoid] = []
  private var appearanceCoordinator: RouterPageAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  fileprivate init(rootPage: NavigationPageType, factory: MockRouterViewFactory) {
    self.pages = [rootPage]
    self.factory = factory
    super.init(frame: .zero)
    appearanceCoordinator = RouterPageAppearanceCoordinator(container: self, page: rootPage)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  private var topPage: NavigationPageType { pages[pages.count - 1] }

  override func layoutSubviews() {
    super.layoutSubviews()
    if pages[0].superview !== self {
      addSubview(pages[0])
    }
  }

  func push(_ page: NavigationPageType, animated: Bool, completion: BlockVoid?) {
    let oldTopPage = topPage
    pages.append(page)
    transition(from: oldTopPage, to: page, completion: completion)
  }

  /// Finishes the transition that has waited the longest.
  func completeFirstPendingTransition() {
    takeFirstPendingTransition()()
  }

  /// Takes the block that finishes the transition that has waited the longest, without calling it.
  ///
  /// - Returns: The block, which must be called to finish the transition.
  func takeFirstPendingTransition() -> BlockVoid {
    pendingCompletions.removeFirst()
  }

  func pop(animated: Bool, completion: BlockVoid?) {
    guard pages.count > 1 else {
      completion?()
      return
    }
    let page = pages.removeLast()
    transition(from: page, to: topPage, completion: completion)
  }

  private func transition(from disappearingPage: RouterPageType, to appearingPage: RouterPageType, completion: BlockVoid?) {
    appearanceCoordinator.begin(from: disappearingPage, to: appearingPage)
    let completesTwice = factory.completesTwice
    let finish: BlockVoid = { [appearanceCoordinator] in
      appearanceCoordinator?.end(from: disappearingPage, to: appearingPage)
      completion?()
      if completesTwice {
        completion?()
      }
    }
    if factory.completesImmediately {
      finish()
    } else {
      pendingCompletions.append(finish)
    }
  }

  fileprivate func completePendingTransitions() {
    let completions = pendingCompletions
    pendingCompletions = []
    completions.forEach { $0() }
  }
}

// MARK: - Navigation Sequences

/// Records the completions of the operations that a test starts.
final class CompletionLog {

  /// The names of the operations that completed, in the order they completed.
  private(set) var names: [String] = []

  /// Makes a completion that records an operation.
  ///
  /// - Parameter name: The operation's name.
  /// - Returns: The completion.
  func completion(_ name: String) -> BlockVoid {
    { [weak self] in
      self?.names.append(name)
    }
  }
}

extension NavigationBar {

  /// The views of the pages' titles and buttons in the bar.
  var itemsViews: [NavigationBarItemsView] {
    subviews.compactMap { $0 as? NavigationBarItemsView }
  }
}

extension View {

  /// The view and all the views in it.
  var allViews: [View] {
    [self] + subviews.flatMap(\.allViews)
  }
}

extension NavigationBarItemsView {

  /// The texts that the buttons on the left side, the buttons on the right side, and the title show, in this order.
  var shownTexts: [String] {
    allViews.compactMap { ($0 as? TextLabelView)?.attributedString.string }
  }
}

/// Waits for a navigation view with a bar to settle, then checks that it shows a stack the way it shows one at rest.
///
/// - Parameters:
///   - navigationView: The navigation view.
///   - pages: The pages of the stack, from the first page.
///   - completions: The log of the operations' completions.
///   - expectedCompletions: The operations that must complete, each once, in any order.
///   - isVisible: Whether the navigation view is visible.
@MainActor
func expectSettled(_ navigationView: NavigationView,
                   pages: [NavigationPageType],
                   completions: CompletionLog,
                   expectedCompletions: [String],
                   isVisible: Bool = true,
                   file: StaticString = #filePath,
                   line: UInt = #line)
{
  let hostViews = { navigationView.subviews.filter { $0 is PageHostView } }
  guard let bar = navigationView.subviews.lazy.compactMap({ $0 as? NavigationBar }).first else {
    fail("the navigation view has no bar", file: file, line: line)
    return
  }

  // the operations complete, and the pages and the bar's parts stop moving
  expect(completions.names.sorted(), file: file, line: line).toEventually(beEqual(to: expectedCompletions.sorted()))
  expect(hostViews().allSatisfy { $0.unsafeLayer.animationKeys() == nil }, file: file, line: line).toEventually(beTrue())
  expect(bar.itemsViews.count, file: file, line: line).toEventually(beEqual(to: 1))
  expect(bar.allViews.allSatisfy { $0.unsafeLayer.animationKeys() == nil }, file: file, line: line).toEventually(beTrue())

  // no operation completed twice by the time nothing moves
  expect(completions.names.sorted(), file: file, line: line) == expectedCompletions.sorted()

  // the stack has the same pages, each once
  expect(navigationView.pages.map { ObjectIdentifier($0) }, file: file, line: line) == pages.map { ObjectIdentifier($0) }

  // only the top page is in the view
  let topPage = pages[pages.count - 1]
  expect(hostViews().count, file: file, line: line) == 1
  expect(topPage.superview?.superview, file: file, line: line) === hostViews().first
  for page in pages.dropLast() {
    expect(page.isDescendant(of: navigationView), file: file, line: line) == false
  }

  // only the top page appears
  expect(topPage.viewAppearance.value, file: file, line: line) == (isVisible ? .viewDidAppear : .viewDidDisappear)
  for page in pages.dropLast() {
    expect(page.viewAppearance.value, file: file, line: line) == .viewDidDisappear
  }

  // the bar shows the top page's title, with the title of the page below in the back button
  let itemsView = bar.itemsViews.first
  expect(itemsView?.pageView, file: file, line: line) === topPage
  let backTitle = pages.dropLast().last.map { [$0.navigationTitle] } ?? []
  expect(itemsView?.shownTexts, file: file, line: line).toEventually(beEqual(to: backTitle + [topPage.navigationTitle]))

  #if os(iOS)
  // nothing follows a finger anymore
  expect(navigationView.swipe, file: file, line: line) == nil
  expect(navigationView.swipeDisplayLink, file: file, line: line) == nil
  expect(bar.itemsViews.allSatisfy { $0.onSwipeLayout == nil }, file: file, line: line) == true
  #endif
}
