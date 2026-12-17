//
//  Router.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 10/13/21.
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

import ChouTi

/// A router that shows pages in a hosting view: it presents and dismisses views, and pushes and pops navigation pages.
///
/// A router starts with a root view or a navigation page. It makes the container views it needs with a
/// `RouterViewFactory`, `DefaultRouterViewFactory` unless it's given another one, and tells the pages when they appear
/// and disappear.
///
/// Example:
/// ```swift
/// final class HomePage: BaseView, NavigationPageType {
///
///   // the router keeps its pages, so a page keeps the router weakly
///   private weak var router: Router?
///
///   init(router: Router) {
///     self.router = router
///     super.init(frame: .zero)
///   }
///
///   func showDetail() {
///     router?.push(DetailPage(router: router))
///   }
/// }
///
/// let router = Router(hostingView: viewController.view)
/// router.start(navigationView: HomePage(router: router))
/// ```
@MainActor
open class Router {

  // MARK: - Public

  /// Get router's current presentation view.
  /// Aka root view, navigation view or presenting view.
  public var presentationView: View? {
    switch routerState {
    case .uninitialized:
      return nil
    case .root(let page):
      return page
    case .push(let navigationView):
      return navigationView
    case .present(let presentingView),
         .childRouter(let presentingView, _):
      return presentingView
    }
  }

  /// Get router's navigation view if has.
  public var navigationView: NavigationViewType? {
    switch routerState {
    case .uninitialized,
         .root,
         .present,
         .childRouter:
      return nil
    case .push(let navigationView):
      return navigationView
    }
  }

  /// If this is router is a child router.
  public var isChildRouter: Bool {
    parentRouter != nil
  }

  // MARK: - Router State

  private enum RouterState {

    case uninitialized

    /// a root view
    /// - can present
    /// - can't push
    case root(RouterPageType)

    /// is presenting a view
    /// - can't push/pop (if presented a navigation view, push/pop should be in another router)
    /// - can present more views
    case present(PresentingViewType)

    /// is using navigation view
    /// - can present, can't dismiss
    /// - can push/pop
    case push(NavigationViewType)

    /// is presenting a child router.
    /// the associated presenting view is used for child router's root view.
    case childRouter(PresentingViewType, Router)
  }

  private var routerState: RouterState

  private enum PresentationAction {
    case present
    case dismiss
  }

  /// The presenting view that wraps the root view. It stays in the hosting view, and gets the hosting view's events,
  /// until nothing is presented and no presentation or dismissal is in progress.
  private var wrappingPresentingView: PresentingViewType?

  /// Used for present method so that when dismiss, it can find previous state.
  private lazy var previousRouterStates: [RouterState] = []

  // MARK: - Private

  /// The hosting view or container view that router manages.
  /// - on iOS, the hosting view should be the view of the root controller
  private let hostingView: View

  /// The view that the router puts in the hosting view, which holds the root view.
  private let contentView: RouterContentView

  /// The hosting view of a child router, which its parent router presents. It is `nil` for a root router.
  private var childHostingView: RouterHostingView? { hostingView as? RouterHostingView }

  /// The provider that provides view appearance calls.
  private let viewAppearanceProvider: RouterPageAppearanceProvider

  /// The factory that makes the presenting and navigation views.
  private let viewFactory: RouterViewFactory

  /// This router's parent router.
  private weak var parentRouter: Router?

  #if DEBUG
  private lazy var hasStarted: Bool = false
  #endif

  /// The number of pushes and pops that have started and not finished. They can overlap.
  private var pendingNavigationCount: Int = 0

  /// The number of presentations and dismissals that have started and not finished. They can overlap.
  private var pendingPresentationCount: Int = 0

  /// What the latest presentation or dismissal does.
  private var latestPresentationAction: PresentationAction?

  public private(set) var logger: Logger?

  private var appearanceObservationToken: Cancellable?

  /// The latest appearance event of the hosting view, which the router applies to its root when it starts.
  private var latestAppearance: RouterPageAppearance?

  // MARK: - Init

  /// Initialize a root router.
  ///
  /// - Parameters:
  ///   - hostingView: The hosting or container view the router manages. Strongly retained by the router. The router
  ///     adds its own view to it when it starts, and leaves it there, so use a hosting view for one router only.
  ///   - viewFactory: The factory that makes the presenting and navigation views. Child routers use it too. The default
  ///     one makes a `PresentingView`, and a `NavigationView` with a `NavigationBar`.
  ///   - appearanceSource: The source of the hosting view's appearance events. When it's `nil`, the router uses the
  ///     hosting view's view controller on iOS if it conforms to `RouterAppearanceSource`. Otherwise, the pages appear
  ///     when the hosting view enters a window and disappear when it leaves one. The router keeps only the source's
  ///     publisher, not the source, so keep the source alive as long as the router.
  public init(hostingView: View,
              viewFactory: RouterViewFactory = DefaultRouterViewFactory(),
              appearanceSource: RouterAppearanceSource? = nil)
  {
    self.routerState = .uninitialized
    self.hostingView = hostingView
    self.viewFactory = viewFactory
    self.parentRouter = nil
    let contentView = RouterContentView()
    self.contentView = contentView
    self.viewAppearanceProvider = Self.makeViewAppearanceProvider(
      hostingView: hostingView,
      contentView: contentView,
      appearanceSource: appearanceSource
    )

    setupAppearanceObservation()
  }

  /// Initialize a child router.
  ///
  /// - Parameters:
  ///   - parentRouter: The parent router for this router, so the routing is handled by the parent router.
  public init(parentRouter: Router) {
    self.routerState = .uninitialized
    // child router has a separated hosting view.
    let childHostingView = RouterHostingView()
    self.hostingView = childHostingView
    self.contentView = RouterContentView()
    self.viewAppearanceProvider = RouterPageAppearanceProvider(page: childHostingView)
    self.viewFactory = parentRouter.viewFactory
    self.parentRouter = parentRouter

    setupAppearanceObservation()
  }

  /// Makes the provider of a root router's appearance events.
  ///
  /// - Parameters:
  ///   - hostingView: The router's hosting view.
  ///   - contentView: The router's content view, which is the source when there's no other.
  ///   - appearanceSource: The appearance source, or `nil` to find one for the hosting view.
  /// - Returns: The provider.
  private static func makeViewAppearanceProvider(hostingView: View,
                                                 contentView: RouterContentView,
                                                 appearanceSource: RouterAppearanceSource?) -> RouterPageAppearanceProvider
  {
    if let appearanceSource {
      return RouterPageAppearanceProvider(source: appearanceSource)
    }

    #if canImport(UIKit)
    if let viewController = viewController(of: hostingView) as? RouterAppearanceSource {
      return RouterPageAppearanceProvider(source: viewController)
    }
    #endif
    return RouterPageAppearanceProvider(source: contentView)
  }

  #if canImport(UIKit)
  /// Finds the view controller that manages the view, or the nearest one that manages one of its superviews.
  ///
  /// - Parameter view: The view.
  /// - Returns: The view controller, or `nil` if there is none.
  private static func viewController(of view: UIView) -> UIViewController? {
    var responder = view.next
    while let current = responder {
      if let viewController = current as? UIViewController {
        return viewController
      }
      responder = current.next
    }
    return nil
  }
  #endif

  private func setupAppearanceObservation() {
    appearanceObservationToken = viewAppearanceProvider.viewAppearancePublisher
      .sink { [weak self] newAppearance in
        assertOnMainThread()
        guard let self else {
          return
        }

        self.latestAppearance = newAppearance
        self.updateRootAppearance(to: newAppearance)
      }
  }

  /// Sends an appearance event of the hosting view to the router's current root.
  ///
  /// When the hosting view is in a window, it lays out the hosting view first. A container view adds its first page in
  /// layout, so the page is in the window when it appears.
  ///
  /// - Parameter newAppearance: The hosting view's new appearance.
  private func updateRootAppearance(to newAppearance: RouterPageAppearance) {
    if case .uninitialized = routerState {
      // a source can send its current state before the router starts, `start` applies it
      return
    }

    if newAppearance.isAppearingOrAppeared, hostingView.window != nil {
      hostingView.layoutIfNeeded()
    }

    if let wrappingPresentingView {
      // the state can be the root's already, but the presenting view still decides what the root view gets
      wrappingPresentingView.updateViewAppearance(to: newAppearance)
      return
    }

    switch routerState {
    case .uninitialized:
      break
    case .root(let page):
      page.updateViewAppearance(to: newAppearance)
    case .push(let navigationView):
      navigationView.updateViewAppearance(to: newAppearance)
    case .present(let presentingView),
         .childRouter(let presentingView, _):
      // the presenting view passes it to its top page, such as a child router's hosting view
      presentingView.updateViewAppearance(to: newAppearance)
    }
  }

  /// Attach a logger to the router.
  @discardableResult
  public func logger(_ logger: Logger?) -> Self {
    self.logger = logger
    logger?.debug("set logger: \(logger?.tag, default: "nil")")
    return self
  }

  /// Attach a logger to the router.
  @inlinable
  @inline(__always)
  @discardableResult
  public func logger(tag: String? = nil, level: LogLevel? = nil, displayOptions: Logger.DisplayOptions = .noQueue) -> Self {
    #if DEBUG
    let level: LogLevel = level ?? .debug
    #else
    let level: LogLevel = level ?? .warning
    #endif
    logger(Logger(tag: tag ?? "\(rawPointer(self))", logLevel: level, displayOptions: displayOptions, isEnabled: true))
    return self
  }

  // MARK: - Start

  /// Start with a root view.
  ///
  /// ⚠️ The `rootView` is strongly retained by the router. The `rootView` should not retain the router, otherwise, a retain cycle is created.
  ///
  /// - Parameter page: The root page.
  public func start(rootView page: RouterPageType) {
    logger?.debug()
    #if DEBUG
    ChouTi.assert(!hasStarted, "router can only start once")
    #endif

    // normal view, just set as root
    routerState = .root(page)

    #if DEBUG
    // before the root appears, since it can route as soon as it appears
    hasStarted = true
    #endif

    setupContentView(rootView: page)
    applyLatestAppearance()
  }

  /// Start with a navigation view.
  ///
  /// The router pops when the user asks the navigation view to go back, such as with the back button.
  ///
  /// ⚠️ The `navigationView` is strongly retained by the router. The `navigationView` should not retain the router, otherwise, a retain cycle is created.
  ///
  /// - Parameter page: The root page of the navigation view.
  public func start(navigationView page: NavigationPageType) {
    logger?.debug()
    #if DEBUG
    ChouTi.assert(!hasStarted, "router can only start once")
    #endif

    let navigationView = viewFactory.makeNavigationView(rootPage: page)
    navigationView.onBack = { [weak self] in
      self?.back() ?? false
    }
    routerState = .push(navigationView)

    #if DEBUG
    // before the root appears, since it can route as soon as it appears
    hasStarted = true
    #endif

    setupContentView(rootView: navigationView)
    applyLatestAppearance()
  }

  /// Brings the router's new root up to the hosting view's latest appearance event.
  private func applyLatestAppearance() {
    if let latestAppearance {
      updateRootAppearance(to: latestAppearance)
    }
  }

  // MARK: - Push

  /// Pushes a page onto the navigation view.
  ///
  /// The router must have started with a navigation view, and must not be presenting a view. It works during other
  /// pushes and pops, and during a dismissal. A page that is already in the stack is ignored.
  ///
  /// - Parameters:
  ///   - page: The page to push.
  ///   - animated: Whether to animate the push.
  ///   - completion: The block to call once the push finishes. It isn't called when the push is ignored.
  /// - Returns: Whether the router pushes the page, instead of ignoring the call.
  @discardableResult
  public func push(_ page: NavigationPageType, animated: Bool = true, completion: BlockVoid? = nil) -> Bool {
    logger?.debug()
    assertOnMainThread()
    #if DEBUG
    ChouTi.assert(hasStarted)
    #endif
    switch routerState {
    case .uninitialized:
      ChouTi.assertFailure("uninitialized router, must call start(rootView:) or start(navigationView:) first.")
      return false
    case .root,
         .present,
         .childRouter:
      ChouTi.assertFailure("can't push with state: \(routerState)")
      return false
    case .push(let navigationView):
      guard !navigationView.pages.contains(where: { $0 === page }) else {
        logger?.debug("the page is already in the stack")
        return false
      }
      pendingNavigationCount += 1
      navigationView.push(page, animated: animated, completion: { [weak self] in
        self?.endNavigationTransition()
        completion?()
      })
      return true
    }
  }

  // MARK: - Pop

  /// Pops the top page off the navigation view. Popping the root page does nothing.
  ///
  /// The router must have started with a navigation view, and must not be presenting a view. It works during other
  /// pushes and pops, and during a dismissal.
  ///
  /// - Parameters:
  ///   - animated: Whether to animate the pop.
  ///   - completion: The block to call once the pop finishes. It isn't called when the pop is ignored.
  /// - Returns: Whether the router pops, instead of ignoring the call. It is `true` at the root page too.
  @discardableResult
  public func pop(animated: Bool = true, completion: BlockVoid? = nil) -> Bool {
    logger?.debug()
    assertOnMainThread()
    #if DEBUG
    ChouTi.assert(hasStarted)
    #endif
    switch routerState {
    case .uninitialized:
      ChouTi.assertFailure("uninitialized router, must call start(rootView:) or start(navigationView:) first.")
      return false
    case .root,
         .present,
         .childRouter:
      ChouTi.assertFailure("can't pop with state: \(routerState)")
      return false
    case .push(let navigationView):
      pendingNavigationCount += 1
      navigationView.pop(animated: animated, completion: { [weak self] in
        self?.endNavigationTransition()
        completion?()
      })
      return true
    }
  }

  /// Pops the top page when the user asks the navigation view to go back.
  ///
  /// It follows the rules of `pop(animated:completion:)`, but ignores the request quietly while the router presents a
  /// view, since the request comes from the user.
  ///
  /// - Returns: Whether the router pops.
  private func back() -> Bool {
    guard case .push = routerState else {
      logger?.debug("can't go back with state: \(routerState)")
      return false
    }
    return pop(animated: true)
  }

  // MARK: - Present

  /// Presents a view over what the router shows.
  ///
  /// It works during a dismissal. A call is ignored when the latest presentation or dismissal is a presentation, and not
  /// all of them have finished. It is also ignored during a push or a pop, and for a view that is already presented, but
  /// not for one that is being dismissed. A presentation lasts until after the view's "did appear" event, so a view can't
  /// present another one right from its own event.
  ///
  /// - Parameters:
  ///   - page: The view to present.
  ///   - animated: Whether to animate the presentation.
  /// - Returns: Whether the router presents the view, instead of ignoring the call.
  @discardableResult
  public func present(_ page: RouterPageType, animated: Bool = true) -> Bool {
    logger?.debug()
    assertOnMainThread()
    #if DEBUG
    ChouTi.assert(hasStarted)
    #endif
    guard !isInProgress(.present) else {
      logger?.debug("a push, a pop or a presentation is in progress")
      return false
    }

    return present(page, animated: animated, newState: { .present($0) })
  }

  // MARK: - Dismiss

  /// Dismisses the top presented view or child router.
  ///
  /// When a child router presents nothing, it asks its parent router to dismiss it.
  ///
  /// It works during a presentation. A call is ignored when the latest presentation or dismissal is a dismissal, and not
  /// all of them have finished. It is also ignored during a push or a pop. A dismissal lasts until after the
  /// "did appear" event of the view under the dismissed one, so that view can't be dismissed right from this event.
  ///
  /// - Parameter animated: Whether to animate the dismissal.
  /// - Returns: Whether the router dismisses something, instead of ignoring the call.
  @discardableResult
  public func dismiss(animated: Bool = true) -> Bool {
    logger?.debug()
    assertOnMainThread()
    #if DEBUG
    ChouTi.assert(hasStarted)
    #endif
    guard !isInProgress(.dismiss) else {
      logger?.debug("a push, a pop or a dismissal is in progress")
      return false
    }

    let presentingView: PresentingViewType
    switch routerState {
    case .uninitialized:
      ChouTi.assertFailure("uninitialized router, must call start(rootView:) or start(navigationView:) first.")
      return false
    case .root,
         .push:
      // no presented views
      return dismissFromParentRouter(animated: animated)
    case .present(let view),
         .childRouter(let view, _):
      presentingView = view
    }

    guard let lastRouterState = previousRouterStates.popLast() else {
      ChouTi.assertFailure("must have previous router state to dismiss (aka, can't dismiss root view)")
      return false
    }
    let dismissedChildRouter = presentedChildRouter
    routerState = lastRouterState

    beginPresentationTransition(.dismiss)
    presentingView.dismiss(animated: animated, completion: { [weak self] in
      // keep a dismissed child router until here, so it passes the disappear events to its root
      _ = dismissedChildRouter
      self?.endPresentationTransition()
    })
    return true
  }

  /// Asks the parent router to dismiss this router, which presents nothing.
  ///
  /// - Parameter animated: Whether to animate the dismissal.
  /// - Returns: Whether the parent router dismisses this router.
  private func dismissFromParentRouter(animated: Bool) -> Bool {
    guard let parentRouter else {
      ChouTi.assertFailure("root state: \(routerState) doesn't have presented view.")
      return false
    }
    guard !parentRouter.isInProgress(.dismiss) else {
      logger?.debug("the parent router is in a transition, can't dismiss")
      return false
    }
    guard parentRouter.presentedChildRouter === self else {
      // the parent router shows something else, which this child router must not dismiss
      ChouTi.assertFailure("the parent router doesn't present this child router")
      return false
    }
    return parentRouter.dismiss(animated: animated)
  }

  // MARK: - Child Router

  /// Presents a child router, which shows its own root view or navigation view.
  ///
  /// It ignores the same calls as presenting a view does.
  ///
  /// Example:
  /// ```swift
  /// let childRouter = ChildFlowRouter(parentRouter: self)
  /// childRouter.start(rootView: SomeView(router: childRouter))
  /// present(childRouter)
  /// ```
  ///
  /// - Parameters:
  ///   - childRouter: The child router to present. It must have started, and this router must be its parent.
  ///   - animated: Whether to animate the presentation.
  /// - Returns: Whether the router presents the child router, instead of ignoring the call.
  @discardableResult
  public func present(_ childRouter: Router, animated: Bool = true) -> Bool {
    logger?.debug()
    assertOnMainThread()
    #if DEBUG
    ChouTi.assert(hasStarted)
    #endif
    guard !isInProgress(.present) else {
      logger?.debug("a push, a pop or a presentation is in progress")
      return false
    }

    guard childRouter.parentRouter === self else {
      ChouTi.assertFailure("child router must have correct parent router")
      return false
    }

    // check child router is good to be presented
    let childHostingView: RouterHostingView? = {
      switch childRouter.routerState {
      case .uninitialized:
        ChouTi.assertFailure("child router must be started.")
        return nil
      case .root,
           .push:
        return childRouter.childHostingView
      case .present:
        ChouTi.assertFailure("child router already in present state?")
        return nil
      case .childRouter:
        ChouTi.assertFailure("can't present a child router with a child router")
        return nil
      }
    }()

    // stop before the root view is wrapped, so a child router that can't be presented changes nothing
    guard let childHostingView else {
      return false
    }

    return present(childHostingView, animated: animated, newState: { .childRouter($0, childRouter) })
  }

  // MARK: - Private

  /// The child router that this router presents, if any.
  private var presentedChildRouter: Router? {
    if case .childRouter(_, let childRouter) = routerState {
      return childRouter
    }
    return nil
  }

  /// Presents a page, and moves the router to a new state.
  ///
  /// - Parameters:
  ///   - page: The page to present.
  ///   - animated: Whether to animate the presentation.
  ///   - newState: Makes the new state with the presenting view.
  /// - Returns: Whether the router presents the page.
  private func present(_ page: RouterPageType, animated: Bool, newState: (PresentingViewType) -> RouterState) -> Bool {
    // before the root view is wrapped, so an ignored call changes nothing
    guard !shownPages.contains(where: { $0 === page }) else {
      logger?.debug("the page is already presented")
      return false
    }
    guard let presentingView = presentingViewToPresentIn() else {
      return false
    }

    previousRouterStates.append(routerState)
    routerState = newState(presentingView)

    let presentedChildRouter = presentedChildRouter
    beginPresentationTransition(.present)
    presentingView.present(page, animated: animated, completion: { [weak self] in
      // keep a presented child router until here, so it passes its events to its root even if it's dismissed meanwhile
      _ = presentedChildRouter
      self?.endPresentationTransition()
    })
    return true
  }

  /// The pages that the router shows, from the bottom to the top, without one that is being dismissed.
  private var shownPages: [RouterPageType] {
    switch routerState {
    case .uninitialized:
      return []
    case .root(let page):
      return (page as? PresentingViewType ?? wrappingPresentingView)?.pages ?? [page]
    case .push(let navigationView):
      return wrappingPresentingView?.pages ?? [navigationView]
    case .present(let presentingView),
         .childRouter(let presentingView, _):
      return presentingView.pages
    }
  }

  /// The presenting view to present a page in. It wraps the root view if needed.
  ///
  /// - Returns: The presenting view, or `nil` if the router can't present.
  private func presentingViewToPresentIn() -> PresentingViewType? {
    switch routerState {
    case .uninitialized:
      ChouTi.assertFailure("uninitialized router, must call start(rootView:) or start(navigationView:) first.")
      return nil
    case .root(let page):
      return page as? PresentingViewType ?? wrappingPresentingView ?? wrapRootViewInPresentingView(page)
    case .push(let navigationView):
      return wrappingPresentingView ?? wrapRootViewInPresentingView(navigationView)
    case .present(let presentingView):
      return presentingView
    case .childRouter(_, let childRouter):
      ChouTi.assertFailure("router: \(self) has presented child router: \(childRouter), can't present over it.")
      return nil
    }
  }

  // MARK: - Transitions

  /// Whether a call to present or dismiss comes too early.
  ///
  /// A presentation and a dismissal can overlap, but a call that repeats the latest one, such as a second tap, doesn't
  /// present or dismiss another view.
  ///
  /// - Parameter action: What the call does.
  /// - Returns: Whether to ignore the call.
  private func isInProgress(_ action: PresentationAction) -> Bool {
    pendingNavigationCount > 0 || (pendingPresentationCount > 0 && latestPresentationAction == action)
  }

  /// Begins a presentation or dismissal.
  ///
  /// - Parameter action: What the transition does.
  private func beginPresentationTransition(_ action: PresentationAction) {
    latestPresentationAction = action
    pendingPresentationCount += 1
  }

  /// Ends a presentation or dismissal, and restores the root view if nothing is presented any more.
  private func endPresentationTransition() {
    assertOnMainThread() // container views must call their completions on the main thread
    pendingPresentationCount -= 1
    if pendingPresentationCount < 0 {
      ChouTi.assertFailure("unbalanced transition count")
      pendingPresentationCount = 0
    }

    guard pendingPresentationCount == 0, let wrappingPresentingView else {
      return
    }
    switch routerState {
    case .root(let page):
      unwrapRootView(page, from: wrappingPresentingView)
    case .push(let navigationView):
      unwrapRootView(navigationView, from: wrappingPresentingView)
    case .uninitialized,
         .present,
         .childRouter:
      // a view is still presented
      return
    }

    // the presenting view may have let the root view go before it got the hosting view's latest event
    applyLatestAppearance()
  }

  private func endNavigationTransition() {
    assertOnMainThread() // container views must call their completions on the main thread
    pendingNavigationCount -= 1
    if pendingNavigationCount < 0 {
      ChouTi.assertFailure("unbalanced transition count")
      pendingNavigationCount = 0
    }
  }

  // MARK: - Root View

  /// Wraps the root view in a presenting view that the factory makes, and makes the presenting view the root view.
  ///
  /// The root view leaves the hosting view before the factory runs, so the presenting view can take it in right away.
  ///
  /// - Parameter rootPage: The root page.
  /// - Returns: The presenting view.
  private func wrapRootViewInPresentingView(_ rootPage: RouterPageType) -> PresentingViewType {
    assertOnMainThread()
    ChouTi.assert(rootPage.superview === contentView)
    rootPage.removeFromSuperview()

    let presentingView = viewFactory.makePresentingView(rootPage: rootPage)
    wrappingPresentingView = presentingView
    setupRootView(presentingView)
    // the presenting view takes the root view's place, so it starts with the hosting view's appearance. its root view
    // already has that appearance, so it gets no event.
    if let latestAppearance {
      presentingView.setViewAppearance(latestAppearance)
    }
    return presentingView
  }

  /// Takes the root view back from the presenting view that wrapped it, and makes it the root view again.
  ///
  /// The presenting view may keep the root view anywhere inside it, or may have let it go already.
  ///
  /// - Parameters:
  ///   - rootView: The root view.
  ///   - presentingView: The presenting view that wrapped the root view.
  private func unwrapRootView(_ rootView: View, from presentingView: PresentingViewType) {
    assertOnMainThread()
    wrappingPresentingView = nil
    ChouTi.assert(presentingView.superview === contentView)
    presentingView.removeFromSuperview()

    ChouTi.assert(rootView.superview == nil || rootView.isDescendant(of: presentingView))
    rootView.removeFromSuperview()
    setupRootView(rootView)
  }

  /// Puts the content view in the hosting view, with the root view in it.
  ///
  /// The router does it when it starts, so the root view goes in front of the hosting view's other subviews. When the
  /// content view is the appearance source, it sends its events as it enters the hosting view, if the hosting view is in
  /// a window, so it and the root view are full size by then.
  ///
  /// - Parameter rootView: The root view.
  private func setupContentView(rootView: View) {
    #if canImport(UIKit)
    ChouTi.assert(hostingView.subviews.isEmpty, "hostingView should have no subviews")
    #endif

    contentView.frame = hostingView.bounds
    contentView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    setupRootView(rootView)
    hostingView.addSubview(contentView)
  }

  /// Make `view` as a rootView of `contentView`.
  ///
  /// - Parameter view: The view.
  private func setupRootView(_ view: View) {
    assertOnMainThread()
    ChouTi.assert(contentView.subviews.isEmpty, "contentView should have no subviews")

    contentView.addSubview(view)
    view.makeFullSizeInSuperView()
  }
}

/// The hosting view of a child router, which is the page that the parent router presents.
private final class RouterHostingView: BaseView, RouterPageType {}
