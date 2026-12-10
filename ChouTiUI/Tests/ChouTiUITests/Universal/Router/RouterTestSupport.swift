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

@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

/// A view that can be shown as a page.
final class TestView: BaseView, RouterViewItemType {}

/// A page that can be pushed onto a navigation view.
final class PlainPage: BaseView, NavigationViewItemType {}

/// A page object that owns its view.
final class PageController: NavigationViewItemType {

  let view: View

  init(view: View) {
    self.view = view
  }
}

/// Records the appearance events an item receives.
final class AppearanceRecorder {

  private(set) var events: [RouterViewItemAppearance] = []

  private var observation: BindingObservation?

  init(_ item: RouterViewItemType) {
    observation = item.viewAppearance.observe { [weak self] in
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
  func appear(rootItem: RouterViewItemType) {
    appearanceSource.send(.viewWillAppear)
    appearanceSource.send(.viewDidAppear)
    expect(rootItem.viewAppearance.value) == .viewDidAppear
  }
}

/// An appearance source whose events the test sends.
final class MockAppearanceSource: RouterAppearanceSource {

  private let subject: CurrentValueSubject<RouterViewItemAppearance, Never>

  /// - Parameter appearance: The current state, which each new subscriber gets.
  init(_ appearance: RouterViewItemAppearance = .viewDidDisappear) {
    subject = CurrentValueSubject(appearance)
  }

  var viewAppearancePublisher: AnyPublisher<RouterViewItemAppearance, Never> { subject.eraseToAnyPublisher() }

  /// Sends an appearance event.
  func send(_ appearance: RouterViewItemAppearance) {
    subject.send(appearance)
  }
}

#if canImport(UIKit)
/// A view controller that is the appearance source of its view.
final class MockRootViewController: UIViewController, RouterAppearanceSource {

  private let subject = CurrentValueSubject<RouterViewItemAppearance, Never>(.viewDidDisappear)

  var viewAppearancePublisher: AnyPublisher<RouterViewItemAppearance, Never> { subject.eraseToAnyPublisher() }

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

/// A clock for the debouncers that stop fast repeated taps.
///
/// Routers and container views read the clock when they are made, so install it before making them.
final class DebounceClock {

  private let clock = MockClock()

  init() {
    ClockProvider.current = clock
  }

  /// Moves past every debounce interval.
  func advancePastDebounce() {
    clock.advance(by: 1)
  }

  /// Moves the clock forward by the given time.
  func advance(by seconds: TimeInterval) {
    clock.advance(by: seconds)
  }

  /// Restores the system clock.
  func reset() {
    ClockProvider.reset()
  }
}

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

  /// Whether a presenting view adds its root item's view as soon as it is made, instead of leaving it for later.
  var presentingViewAddsRootViewWhenMade = false

  /// Whether a presenting view that adds its root item's view right away puts it in an inner container view.
  var presentingViewNestsRootView = false

  private(set) var presentingViews: [MockPresentingView] = []
  private(set) var navigationViews: [MockNavigationView] = []

  func makePresentingView(rootItem: RouterViewItemType) -> PresentingViewType {
    let view = MockPresentingView(rootItem: rootItem, factory: self)
    presentingViews.append(view)
    return view
  }

  func makeNavigationView(rootItem: NavigationViewItemType) -> NavigationViewType {
    let view = MockNavigationView(rootItem: rootItem, factory: self)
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

/// A presenting view that records the items a router presents, shows the top presented item, and sends the items their
/// appearance events.
final class MockPresentingView: BaseView, PresentingViewType {

  let rootItem: RouterViewItemType
  private(set) var presentedItems: [RouterViewItemType] = []

  private unowned let factory: MockRouterViewFactory
  private var pendingCompletions: [BlockVoid] = []
  private var appearanceCoordinator: RouterViewItemAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  fileprivate init(rootItem: RouterViewItemType, factory: MockRouterViewFactory) {
    self.rootItem = rootItem
    self.factory = factory
    super.init(frame: .zero)
    if factory.presentingViewAddsRootViewWhenMade {
      if factory.presentingViewNestsRootView {
        let container = BaseView()
        addSubview(container)
        container.addSubview(rootItem.view)
      } else {
        addSubview(rootItem.view)
      }
    }
    appearanceCoordinator = RouterViewItemAppearanceCoordinator(container: self, item: rootItem)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  private var topItem: RouterViewItemType { presentedItems.last ?? rootItem }

  func present(_ item: RouterViewItemType, animated: Bool, completion: BlockVoid?) {
    let oldTopItem = topItem
    presentedItems.append(item)
    addSubview(item.view)
    transition(from: oldTopItem, to: item, completion: completion)
  }

  func dismiss(animated: Bool, completion: BlockVoid?) {
    guard let item = presentedItems.popLast() else {
      completion?()
      return
    }
    transition(from: item, to: topItem, completion: { [weak self] in
      // it can be presented again during the dismissal
      if self?.presentedItems.contains(where: { $0.view === item.view }) != true {
        item.view.removeFromSuperview()
      }
      completion?()
    })
  }

  private func transition(from disappearingItem: RouterViewItemType, to appearingItem: RouterViewItemType, completion: BlockVoid?) {
    appearanceCoordinator.begin(from: disappearingItem, to: appearingItem)
    let completesTwice = factory.completesTwice
    let finish: BlockVoid = { [appearanceCoordinator] in
      appearanceCoordinator?.end(from: disappearingItem, to: appearingItem)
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

  private(set) var items: [NavigationViewItemType]

  var onBack: BlockVoid?

  private unowned let factory: MockRouterViewFactory
  private var pendingCompletions: [BlockVoid] = []
  private var appearanceCoordinator: RouterViewItemAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  fileprivate init(rootItem: NavigationViewItemType, factory: MockRouterViewFactory) {
    self.items = [rootItem]
    self.factory = factory
    super.init(frame: .zero)
    appearanceCoordinator = RouterViewItemAppearanceCoordinator(container: self, item: rootItem)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  private var topItem: NavigationViewItemType { items[items.count - 1] }

  override func layoutSubviews() {
    super.layoutSubviews()
    if items[0].view.superview !== self {
      addSubview(items[0].view)
    }
  }

  func push(_ item: NavigationViewItemType, animated: Bool, completion: BlockVoid?) {
    let oldTopItem = topItem
    items.append(item)
    transition(from: oldTopItem, to: item, completion: completion)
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
    guard items.count > 1 else {
      completion?()
      return
    }
    let item = items.removeLast()
    transition(from: item, to: topItem, completion: completion)
  }

  private func transition(from disappearingItem: RouterViewItemType, to appearingItem: RouterViewItemType, completion: BlockVoid?) {
    appearanceCoordinator.begin(from: disappearingItem, to: appearingItem)
    let completesTwice = factory.completesTwice
    let finish: BlockVoid = { [appearanceCoordinator] in
      appearanceCoordinator?.end(from: disappearingItem, to: appearingItem)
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
