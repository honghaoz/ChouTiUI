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
/// `RouterViewFactory`, and tells the pages when they appear and disappear.
///
/// Example:
/// ```swift
/// final class HomePage: BaseView, NavigationViewItemType {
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
/// let router = Router(hostingView: viewController.view, viewFactory: MyRouterViewFactory())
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
    case .root(let item):
      return item.view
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
    case root(RouterViewItemType)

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

  /// The presenting view that is dismissing an item, which gets the hosting view's events until the dismissal ends.
  private weak var dismissingPresentingView: PresentingViewType?

  /// Used for present method so that when dismiss, it can find previous state.
  private lazy var previousRouterStates: [RouterState] = []

  // MARK: - Private

  /// The hosting view or container view that router manages.
  /// - on iOS, the hosting view should be the view of the root controller
  private let hostingView: View

  /// The hosting view of a child router, which its parent router presents. It is `nil` for a root router.
  private var childHostingView: RouterHostingView? { hostingView as? RouterHostingView }

  /// The provider that provides view appearance calls.
  private let viewAppearanceProvider: RouterViewItemAppearanceProvider

  /// The factory that makes the presenting and navigation views.
  private let viewFactory: RouterViewFactory

  /// This router's parent router.
  private weak var parentRouter: Router?

  #if DEBUG
  private lazy var hasStarted: Bool = false
  #endif

  /// The number of transitions that have started and not finished.
  ///
  /// Pushes and pops can overlap, so a count (instead of a flag) keeps one transition's completion from ending the
  /// wait for another.
  private var pendingTransitionCount: Int = 0

  /// Whether a transition is in progress.
  private var isInProgress: Bool { pendingTransitionCount > 0 }

  /// to avoid fast taps.
  private let actionDebouncer = LeadingDebouncer(interval: 0.15)

  public private(set) var logger: Logger?

  private var appearanceObservationToken: Cancellable?

  /// The latest appearance event of the hosting view, which the router applies to its root when it starts.
  private var latestAppearance: RouterViewItemAppearance?

  // MARK: - Init

  /// Initialize a root router.
  ///
  /// - Parameters:
  ///   - hostingView: The hosting or container view the router manages. Strongly retained by the router.
  ///   - viewFactory: The factory that makes the presenting and navigation views. Child routers use it too.
  ///   - appearanceSource: The source of the hosting view's appearance events. When it's `nil`, the router uses the
  ///     hosting view's view controller on iOS, which should conform to `RouterAppearanceSource`, and follows whether the
  ///     hosting view is in a window on macOS. The router keeps only the source's publisher, not the source, so keep the
  ///     source alive as long as the router.
  public init(hostingView: View,
              viewFactory: RouterViewFactory,
              appearanceSource: RouterAppearanceSource? = nil)
  {
    self.routerState = .uninitialized
    self.hostingView = hostingView
    self.viewFactory = viewFactory
    self.viewAppearanceProvider = Self.makeViewAppearanceProvider(hostingView: hostingView, appearanceSource: appearanceSource)
    self.parentRouter = nil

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
    self.viewAppearanceProvider = RouterViewItemAppearanceProvider(item: childHostingView)
    self.viewFactory = parentRouter.viewFactory
    self.parentRouter = parentRouter

    setupAppearanceObservation()
  }

  /// Makes the provider of a root router's appearance events.
  ///
  /// - Parameters:
  ///   - hostingView: The router's hosting view.
  ///   - appearanceSource: The appearance source, or `nil` to find one for the hosting view.
  /// - Returns: The provider.
  private static func makeViewAppearanceProvider(hostingView: View,
                                                 appearanceSource: RouterAppearanceSource?) -> RouterViewItemAppearanceProvider
  {
    if let appearanceSource {
      return RouterViewItemAppearanceProvider(source: appearanceSource)
    }

    #if canImport(UIKit)
    if let viewController = viewController(of: hostingView) as? RouterAppearanceSource {
      return RouterViewItemAppearanceProvider(source: viewController)
    }
    ChouTi.assertFailure("the hosting view's view controller should conform to RouterAppearanceSource, or pass an appearance source")
    return RouterViewItemAppearanceProvider()
    #else
    return RouterViewItemAppearanceProvider(hostingView: hostingView)
    #endif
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
  private func updateRootAppearance(to newAppearance: RouterViewItemAppearance) {
    if case .uninitialized = routerState {
      // a source can send its current state before the router starts, `start` applies it
      return
    }

    if newAppearance.isAppearingOrAppeared, hostingView.window != nil {
      hostingView.layoutIfNeeded()
    }

    if let dismissingPresentingView {
      // the state is already the root's, but the presenting view still decides what the root view gets
      dismissingPresentingView.updateViewAppearance(to: newAppearance)
      return
    }

    switch routerState {
    case .uninitialized:
      break
    case .root(let item):
      item.updateViewAppearance(to: newAppearance)
    case .push(let navigationView):
      navigationView.updateViewAppearance(to: newAppearance)
    case .present(let presentingView),
         .childRouter(let presentingView, _):
      // the presenting view passes it to its top item, such as a child router's hosting view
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
  /// - Parameter item: The root view item.
  public func start(rootView item: RouterViewItemType) {
    logger?.debug()
    #if DEBUG
    ChouTi.assert(!hasStarted, "router can only start once")
    #endif

    // normal view, just set as root
    routerState = .root(item)
    setupRootView(item.view)

    #if DEBUG
    // before the root appears, since it can route as soon as it appears
    hasStarted = true
    #endif

    applyLatestAppearance()
  }

  /// Start with a navigation view.
  ///
  /// ⚠️ The `navigationView` is strongly retained by the router. The `navigationView` should not retain the router, otherwise, a retain cycle is created.
  ///
  /// - Parameter item: The root navigation view item.
  public func start(navigationView item: NavigationViewItemType) {
    logger?.debug()
    #if DEBUG
    ChouTi.assert(!hasStarted, "router can only start once")
    #endif

    let navigationView = viewFactory.makeNavigationView(rootItem: item)
    routerState = .push(navigationView)
    setupRootView(navigationView)

    #if DEBUG
    // before the root appears, since it can route as soon as it appears
    hasStarted = true
    #endif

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
  /// pushes and pops, and during a dismissal. A call that comes within 0.15 seconds of the previous call to the router
  /// is ignored.
  ///
  /// - Parameters:
  ///   - navigationItemView: The page to push.
  ///   - animated: Whether to animate the push.
  ///   - completion: The block to call once the push finishes. It isn't called when the push is ignored.
  /// - Returns: Whether the router pushes the page, instead of ignoring the call.
  @discardableResult
  public func push(_ navigationItemView: NavigationViewItemType, animated: Bool = true, completion: BlockVoid? = nil) -> Bool {
    logger?.debug()
    assertOnMainThread()
    #if DEBUG
    ChouTi.assert(hasStarted)
    #endif
    guard actionDebouncer.debounce() else {
      logger?.debug("tapped too fast to push")
      return false
    }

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
      pendingTransitionCount += 1
      navigationView.push(navigationItemView, animated: animated, completion: { [weak self] in
        self?.endTransition()
        completion?()
      })
      return true
    }
  }

  // MARK: - Pop

  /// Pops the top page off the navigation view. Popping the root page does nothing.
  ///
  /// The router must have started with a navigation view, and must not be presenting a view. It works during other
  /// pushes and pops, and during a dismissal. A call that comes within 0.15 seconds of the previous call to the router
  /// is ignored.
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
    guard actionDebouncer.debounce() else {
      logger?.debug("tapped too fast to pop")
      return false
    }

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
      pendingTransitionCount += 1
      navigationView.pop(animated: animated, completion: { [weak self] in
        self?.endTransition()
        completion?()
      })
      return true
    }
  }

  // MARK: - Present

  /// Presents a view over what the router shows.
  ///
  /// A call that comes during a transition, or within 0.15 seconds of the previous call to the router, is ignored.
  ///
  /// - Parameters:
  ///   - item: The view to present.
  ///   - animated: Whether to animate the presentation.
  /// - Returns: Whether the router presents the view, instead of ignoring the call.
  @discardableResult
  public func present(_ item: RouterViewItemType, animated: Bool = true) -> Bool {
    logger?.debug()
    assertOnMainThread()
    #if DEBUG
    ChouTi.assert(hasStarted)
    #endif
    // don't present if in progress because present/dismiss can manipulate root view. only keep single present/dismiss
    // animation at a time.
    guard !isInProgress, actionDebouncer.debounce() else {
      logger?.debug("tapped too fast to present")
      return false
    }

    let presentingView: PresentingViewType? = {
      switch routerState {
      case .uninitialized:
        ChouTi.assertFailure("uninitialized router, must call start(rootView:) or start(navigationView:) first.")
        return nil

      case .root(let item):
        let view = item.view
        if let presentingView = view as? PresentingViewType {
          return presentingView
        } else {
          return wrapRootViewInPresentingView(item)
        }

      case .present(let presentingView):
        return presentingView

      case .push(let navigationView):
        return wrapRootViewInPresentingView(navigationView)

      case .childRouter:
        ChouTi.assertFailure("router has presented a child router, can't present a new view.")
        return nil
      }
    }()

    guard let presentingView else {
      return false
    }

    previousRouterStates.append(routerState)
    routerState = .present(presentingView)

    // TODO: dismiss while presenting can trigger bug.
    // can lock operations while during transition.
    // then support interruptible transition in the future.
    pendingTransitionCount += 1
    presentingView.present(item, animated: animated, completion: { [weak self] in
      assertOnMainThread()
      self?.endTransition()
    })
    return true
  }

  // MARK: - Dismiss

  /// Dismisses the top presented view or child router.
  ///
  /// When a child router presents nothing, it asks its parent router to dismiss it.
  ///
  /// A call that comes during a transition, or within 0.15 seconds of the previous call to the router, is ignored.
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
    guard !isInProgress, actionDebouncer.debounce() else {
      logger?.debug("tapped too fast to dismiss")
      return false
    }

    // if child router shows root view, ask parent router to dismiss
    switch routerState {
    case .uninitialized:
      ChouTi.assertFailure("uninitialized router, must call start(rootView:) or start(navigationView:) first.")
      return false
    case .root,
         .push:
      // no presented views
      guard let parentRouter else {
        ChouTi.assertFailure("root state: \(routerState) doesn't have presented view.")
        return false
      }
      guard !parentRouter.isInProgress else {
        logger?.debug("the parent router is in a transition, can't dismiss")
        return false
      }
      guard parentRouter.presentedChildRouter === self else {
        // the parent router shows something else, which this child router must not dismiss
        ChouTi.assertFailure("the parent router doesn't present this child router")
        return false
      }
      return parentRouter.dismiss(animated: animated)
    case .present,
         .childRouter:
      // good to do self dismiss
      break
    }

    // 1) try to dismiss self's presented view
    let presentingView: PresentingViewType? = {
      switch routerState {
      case .uninitialized:
        ChouTi.assertFailure("uninitialized router, must call start(rootView:) or start(navigationView:) first.")
        return nil
      case .root:
        ChouTi.assertFailure("root state doesn't have presented view.")
        return nil
      case .present(let presentingView):
        return presentingView
      case .push:
        ChouTi.assertFailure("push state doesn't have presented view to dismiss.")
        return nil
      case .childRouter(let presentingView, _):
        return presentingView
      }
    }()

    guard let presentingView else {
      return false
    }

    guard let lastRouterState = previousRouterStates.popLast() else {
      ChouTi.assertFailure("must have previous router state to dismiss (aka, can't dismiss root view)")
      return false
    }
    let dismissedChildRouter = presentedChildRouter
    routerState = lastRouterState

    dismissingPresentingView = presentingView
    pendingTransitionCount += 1
    presentingView.dismiss(animated: animated) { [weak presentingView, weak self] in
      // keep a dismissed child router until here, so it passes the disappear events to its root
      _ = dismissedChildRouter

      guard let self else {
        // the router went away while its views stay, so there is no state to restore
        return
      }
      self.dismissingPresentingView = nil
      defer {
        self.endTransition()
      }
      guard let presentingView else {
        ChouTi.assertFailure("must have presentingView")
        return
      }

      // the state is the one to go back to, since nothing else presents or dismisses during a dismissal
      switch self.routerState {
      case .uninitialized:
        ChouTi.assertFailure("unexpected state")
      case .root(let item):
        if !(item.view is PresentingViewType) {
          // the root view is previously wrapped
          // restore the root view back
          self.unwrapRootView(item.view, from: presentingView)
        }
      case .present:
        // this is still presented state, no need to re-config root view
        break
      case .push(let navigationView):
        // restore navigation view back
        self.unwrapRootView(navigationView, from: presentingView)
      case .childRouter:
        ChouTi.assertFailure("unexpected state, .childRouter state couldn't present a view.")
      }

      // the presenting view may have let the root view go before it got the hosting view's latest event
      self.applyLatestAppearance()
    }
    return true
  }

  // MARK: - Child Router

  /// Presents a child router, which shows its own root view or navigation view.
  ///
  /// A call that comes during a transition, or within 0.15 seconds of the previous call to the router, is ignored.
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
    guard !isInProgress, actionDebouncer.debounce() else {
      logger?.debug("tapped too fast to present")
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

    let presentingView: PresentingViewType? = {
      switch routerState {
      case .uninitialized:
        ChouTi.assertFailure("uninitialized router can present child router, must call start(rootView:) or start(navigationView:) first.")
        return nil

      case .root(let item):
        let view = item.view
        if let presentingView = view as? PresentingViewType {
          return presentingView
        } else {
          return wrapRootViewInPresentingView(item)
        }

      case .present(let presentingView):
        return presentingView

      case .push(let navigationView):
        return wrapRootViewInPresentingView(navigationView)

      case .childRouter:
        ChouTi.assertFailure("router: \(self) already has child router: \(childRouter). Can't present a new child router.")
        return nil
      }
    }()

    guard let presentingView else {
      return false
    }

    previousRouterStates.append(routerState)
    routerState = .childRouter(presentingView, childRouter)

    pendingTransitionCount += 1
    presentingView.present(childHostingView, animated: animated, completion: { [weak self] in
      self?.endTransition()
    })
    return true
  }

  // MARK: - Private

  /// The child router that this router presents, if any.
  private var presentedChildRouter: Router? {
    if case .childRouter(_, let childRouter) = routerState {
      return childRouter
    }
    return nil
  }

  private func endTransition() {
    assertOnMainThread() // container views must call their completions on the main thread
    pendingTransitionCount -= 1
    if pendingTransitionCount < 0 {
      ChouTi.assertFailure("unbalanced transition count")
      pendingTransitionCount = 0
    }
  }

  /// Wraps the root view in a presenting view that the factory makes, and makes the presenting view the root view.
  ///
  /// The root view leaves the hosting view before the factory runs, so the presenting view can take it in right away.
  ///
  /// - Parameter rootItem: The root item.
  /// - Returns: The presenting view.
  private func wrapRootViewInPresentingView(_ rootItem: RouterViewItemType) -> PresentingViewType {
    assertOnMainThread()
    ChouTi.assert(rootItem.view.superview === hostingView)
    rootItem.view.removeFromSuperview()

    let presentingView = viewFactory.makePresentingView(rootItem: rootItem)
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
    ChouTi.assert(presentingView.superview === hostingView)
    presentingView.removeFromSuperview()

    ChouTi.assert(rootView.superview == nil || rootView.isDescendant(of: presentingView))
    rootView.removeFromSuperview()
    setupRootView(rootView)
  }

  /// Make `view` as a rootView of `hostingView`.
  ///
  /// - Parameter view: The view.
  private func setupRootView(_ view: View) {
    assertOnMainThread()
    #if canImport(UIKit)
    ChouTi.assert(hostingView.subviews.isEmpty, "hostingView should have no subviews")
    #endif

    hostingView.addSubview(view)
    view.makeFullSizeInSuperView()
  }
}

/// The hosting view of a child router, which is the page that the parent router presents.
private final class RouterHostingView: BaseView, RouterViewItemType {}
