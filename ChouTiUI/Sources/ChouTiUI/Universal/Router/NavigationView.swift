//
//  NavigationView.swift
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
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi

/// A navigation view that slides a pushed page in from the right, and slides it out to pop it.
///
/// Pushes and pops can overlap, and a page turns around in place when it is popped while it still slides in, or pushed
/// again while it still slides out.
///
/// Only the pages that can be seen are in the view. A covered page leaves the view once the page over it is in place.
public final class NavigationView: BaseView, NavigationViewType {

  /// The pages in the stack and the popped pages that still slide out, from the bottom to the top.
  private var pages: [ContainerPage] = []

  /// The pages in the stack, from the bottom to the top.
  private var stackPages: [ContainerPage] { pages.filter { !$0.isLeaving } }

  private var appearanceCoordinator: RouterViewItemAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  /// The navigation bar, over the top of the pages.
  private let bar: NavigationBar?

  /// Observe the bar content of the top page, and of the previous page for the back button's title.
  private var barContentObservations: [BindingObservation] = []

  // MARK: - Init

  /// Initialize a navigation view.
  ///
  /// - Parameters:
  ///   - rootItem: The first page, which can't be popped.
  ///   - bar: The navigation bar to show over the top of the pages. It shows the content of the pages that are
  ///     `NavigationBarItemType`, and its back button calls `onBack`.
  public init(rootItem: NavigationViewItemType, bar: NavigationBar? = nil) {
    self.bar = bar

    super.init(frame: .zero)

    clipsToBounds = true
    pages = [ContainerPage(item: rootItem, cornerRadius: 0)]
    appearanceCoordinator = RouterViewItemAppearanceCoordinator(container: self, item: rootItem)
    updateHierarchy()

    if let bar {
      addSubview(bar)
      bar.onBack = { [weak self] in
        self?.onBack?()
      }
      #if canImport(AppKit)
      bar.isLeaving = { [weak self] in
        self?.viewAppearance.value.isDisappearing == true
      }
      #endif
      updateBar(.none)
    }
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - NavigationViewType

  /// The block that the bar's back button calls.
  ///
  /// A router sets it when it starts with the navigation view. Without a router, set it to pop the navigation view, or
  /// the back button does nothing.
  public var onBack: BlockVoid?

  public func push(_ item: NavigationViewItemType, animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    let itemView = item.view
    guard !stackPages.contains(where: { $0.item.view === itemView }) else {
      ChouTi.assertFailure("the page is already in the stack")
      completion?()
      return
    }

    let coveredPage = topPage
    let page: ContainerPage
    if let index = pages.firstIndex(where: { $0.item.view === itemView }) {
      // it still slides out, so it turns around in place
      page = pages.remove(at: index)
      page.item = item
      page.isLeaving = false
    } else {
      page = ContainerPage(item: item, cornerRadius: 0)
      page.hostView.frame = bounds.translate(dx: bounds.width)
    }
    pages.append(page)
    moveToTop(page.hostView)
    updateBar(animated ? .push : .none)
    transition(page, over: coveredPage, from: coveredPage.item, to: item, animated: animated, completion: completion)
  }

  public func pop(animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    guard stackPages.count > 1 else {
      completion?()
      return
    }

    let page = topPage
    page.isLeaving = true
    let newTopPage = topPage
    updateBar(animated ? .pop : .none)
    transition(page, over: newTopPage, from: page.item, to: newTopPage.item, animated: animated, completion: completion)
  }

  // MARK: - Transition

  /// The top page of the stack, which always has the first page.
  private var topPage: ContainerPage {
    let stackPages = stackPages
    return stackPages[stackPages.count - 1]
  }

  /// Slides a page, and the page below it, to where they belong now.
  ///
  /// - Parameters:
  ///   - page: The page to slide.
  ///   - pageBelow: The page below it.
  ///   - leavingItem: The item that the transition hides.
  ///   - arrivingItem: The item that the transition shows.
  ///   - animated: Whether to animate the slides.
  ///   - completion: The block to call once the slides end.
  private func transition(_ page: ContainerPage,
                          over pageBelow: ContainerPage,
                          from leavingItem: RouterViewItemType,
                          to arrivingItem: RouterViewItemType,
                          animated: Bool,
                          completion: BlockVoid?)
  {
    let slide = page.slides.begin(end: { [weak self, appearanceCoordinator] in
      self?.updateHierarchy()
      appearanceCoordinator?.end(from: leavingItem, to: arrivingItem)
      completion?()
    })
    updateHierarchy()

    let isAnimated = page.slides.move(slide, to: frame(of: page), animated: animated)
    pageBelow.slides.moveAlong(to: frame(of: pageBelow), animated: animated)
    // a popped page ends right at the view's edge, where its shadow must not be seen anymore
    page.hostView.setShadowVisible(!page.isLeaving, animated: isAnimated)

    // the pages have their sizes before their observers run
    layoutIfNeeded()

    // the pages are where they belong by now, since an observer can begin another transition
    appearanceCoordinator.begin(from: leavingItem, to: arrivingItem)
    if !isAnimated {
      page.slides.endAll()
    }
  }

  // MARK: - Bar

  /// Shows the top page's content in the bar, and follows its changes.
  ///
  /// - Parameter transition: How the bar goes to the content.
  private func updateBar(_ transition: NavigationBar.Transition) {
    guard let bar else {
      return
    }

    let page = topPage
    let content = barContent(of: page)
    let previousPage = stackPages.dropLast().last
    let previousContent = previousPage.flatMap { barContent(of: $0) }
    let backTitle = previousPage.map { _ in previousContent?.value.title ?? "" }
    bar.frame = barFrame // the bar animates at its size, even before the first layout
    bar.show(content?.value ?? NavigationBarContent(), of: page.item.view, backTitle: backTitle, transition: transition)
    barContentObservations = [
      content?.observe { [weak bar] in bar?.update($0) },
      previousContent?.observe { [weak bar] in bar?.update(backTitle: $0.title) },
    ].compactMap { $0 }
  }

  /// The bar content of a page.
  ///
  /// - Parameter page: The page.
  /// - Returns: The bar content, or `nil` if the page has none.
  private func barContent(of page: ContainerPage) -> Binding<NavigationBarContent>? {
    (page.item as? NavigationBarItemType)?.navigationBarContent
  }

  // MARK: - Hierarchy

  /// Adds the pages that can be seen, and removes the others.
  private func updateHierarchy() {
    for page in pages where page.isLeaving && !page.slides.isSliding {
      page.hostView.removePageView()
      page.hostView.removeFromSuperview()
    }
    pages.removeAll { $0.isLeaving && !$0.slides.isSliding }

    // from the top down, a page in the stack covers the pages below it once it's in place
    var visibleViews: [View] = []
    var isCovered = false
    for page in pages.reversed() where page.isLeaving || !isCovered {
      visibleViews.insert(page.hostView, at: 0)
      isCovered = isCovered || (!page.isLeaving && !page.slides.isSliding)
    }
    // a page that comes back slides in from under the page over it
    updateSubviews(of: pages.map(\.hostView), visible: visibleViews, willAdd: { $0.frame = coveredFrame })
  }

  /// Moves a page's view over the other pages, and under the bar.
  ///
  /// - Parameter hostView: The page's view.
  private func moveToTop(_ hostView: View) {
    guard let bar else {
      if subviews.last !== hostView {
        addSubview(hostView)
      }
      return
    }
    if subviews.dropLast().last !== hostView {
      #if canImport(AppKit)
      addSubview(hostView, positioned: .below, relativeTo: bar)
      #endif
      #if canImport(UIKit)
      insertSubview(hostView, belowSubview: bar)
      #endif
    }
  }

  // MARK: - Keys

  #if canImport(AppKit)
  /// Presses the bar's button that the left arrow key is a shortcut of, such as the back button, with the key that the
  /// focused view and the views around it inside pass on.
  ///
  /// AppKit's window turns a key that no view takes into an action, which goes up from the focused view. So a list
  /// that scrolls left and right keeps the key, also at its left edge, while a list that scrolls only up and down
  /// passes it on.
  override public func moveLeft(_ sender: Any?) {
    pressBarButton(orPass: #selector(moveLeft(_:)), sender)
  }

  /// Presses the bar's button that the right arrow key is a shortcut of, with the key that the focused view and the
  /// views around it inside pass on.
  override public func moveRight(_ sender: Any?) {
    pressBarButton(orPass: #selector(moveRight(_:)), sender)
  }

  /// Presses the bar's button that the up arrow key is a shortcut of, with the key that the focused view and the views
  /// around it inside pass on.
  override public func moveUp(_ sender: Any?) {
    pressBarButton(orPass: #selector(moveUp(_:)), sender)
  }

  /// Presses the bar's button that the down arrow key is a shortcut of, with the key that the focused view and the
  /// views around it inside pass on.
  override public func moveDown(_ sender: Any?) {
    pressBarButton(orPass: #selector(moveDown(_:)), sender)
  }

  /// Presses the bar's button that the current key is a shortcut of, or passes the key's action on to the views around.
  ///
  /// - Parameters:
  ///   - action: The action of the key.
  ///   - sender: The sender of the action.
  private func pressBarButton(orPass action: Selector, _ sender: Any?) {
    if let event = NSApp?.currentEvent, event.type == .keyDown, bar?.pressButton(with: event) == true {
      return
    }
    nextResponder?.tryToPerform(action, with: sender)
  }
  #endif

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    for page in pages where page.hostView.superview === self {
      page.hostView.frame = frame(of: page)
    }
    bar?.frame = barFrame
  }

  /// The frame that the bar is in.
  private var barFrame: CGRect {
    CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: NavigationBar.defaultHeight)
  }

  /// The frame that a page is in, or slides to.
  ///
  /// A page that slides in fills the view, so it slides relative to the view's left edge. A page that slides out keeps
  /// its width beyond the view, so it slides relative to the view's right edge.
  ///
  /// - Parameter page: The page.
  /// - Returns: The frame.
  private func frame(of page: ContainerPage) -> CGRect {
    if page.isLeaving {
      return CGRect(x: bounds.maxX, y: bounds.minY, width: page.hostView.frame.width, height: bounds.height)
    }
    return page === topPage ? bounds : coveredFrame
  }

  /// The frame of a page that is under another one.
  private var coveredFrame: CGRect { bounds.translate(dx: -bounds.width / 3) }
}
