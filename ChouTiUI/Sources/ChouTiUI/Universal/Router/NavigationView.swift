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
  private var slots: [PageSlot] = []

  /// The pages in the stack, from the bottom to the top.
  private var stackSlots: [PageSlot] { slots.filter { !$0.isLeaving } }

  private var appearanceCoordinator: RouterPageAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  /// The navigation bar, over the top of the pages.
  private let barView: NavigationBar?

  /// Observe the bar content of the top page, and of the previous page for the back button's title.
  private var barContentObservations: [BindingObservation] = []

  // MARK: - Init

  /// Initialize a navigation view.
  ///
  /// - Parameters:
  ///   - rootPage: The first page, which can't be popped.
  ///   - bar: The navigation bar to show over the top of the pages. It shows the top page's `navigationBarContent`,
  ///     and its back button calls `onBack`. It can't be hidden.
  public init(rootPage: NavigationPageType, bar: NavigationBar? = nil) {
    self.barView = bar

    super.init(frame: .zero)

    clipsToBounds = true
    slots = [PageSlot(page: rootPage, cornerRadius: 0)]
    appearanceCoordinator = RouterPageAppearanceCoordinator(container: self, page: rootPage)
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

  public func push(_ page: NavigationPageType, animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    guard !stackSlots.contains(where: { $0.page === page }) else {
      ChouTi.assertFailure("the page is already in the stack")
      completion?()
      return
    }

    let coveredSlot = topSlot
    let slot: PageSlot
    if let index = slots.firstIndex(where: { $0.page === page }) {
      // it still slides out, so it turns around in place
      slot = slots.remove(at: index)
      slot.page = page
      slot.isLeaving = false
    } else {
      slot = PageSlot(page: page, cornerRadius: 0)
      slot.hostView.frame = bounds.translate(dx: bounds.width)
    }
    slots.append(slot)
    moveToTop(slot.hostView)
    updateBar(animated ? .push : .none)
    transition(slot, over: coveredSlot, from: coveredSlot.page, to: page, animated: animated, completion: completion)
  }

  public func pop(animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    guard stackSlots.count > 1 else {
      completion?()
      return
    }

    let slot = topSlot
    slot.isLeaving = true
    let newTopSlot = topSlot
    updateBar(animated ? .pop : .none)
    transition(slot, over: newTopSlot, from: slot.page, to: newTopSlot.page, animated: animated, completion: completion)
  }

  // MARK: - Transition

  /// The top page of the stack, which always has the first page.
  private var topSlot: PageSlot {
    let stackSlots = stackSlots
    return stackSlots[stackSlots.count - 1]
  }

  /// Slides a page's slot, and the slot below it, to where they belong now.
  ///
  /// - Parameters:
  ///   - slot: The slot to slide.
  ///   - slotBelow: The slot below it.
  ///   - leavingPage: The page that the transition hides.
  ///   - arrivingPage: The page that the transition shows.
  ///   - animated: Whether to animate the slides.
  ///   - completion: The block to call once the slides end.
  private func transition(_ slot: PageSlot,
                          over slotBelow: PageSlot,
                          from leavingPage: RouterPageType,
                          to arrivingPage: RouterPageType,
                          animated: Bool,
                          completion: BlockVoid?)
  {
    let slide = slot.slides.begin(end: { [weak self, appearanceCoordinator] in
      self?.updateHierarchy()
      appearanceCoordinator?.end(from: leavingPage, to: arrivingPage)
      completion?()
    })
    updateHierarchy()

    let isAnimated = slot.slides.move(slide, to: frame(of: slot), animated: animated)
    slotBelow.slides.moveAlong(to: frame(of: slotBelow), animated: animated)
    // a popped page ends right at the view's edge, where its shadow must not be seen anymore
    slot.hostView.setShadowVisible(!slot.isLeaving, animated: isAnimated)

    // the pages have their sizes before their observers run
    layoutIfNeeded()

    // the pages are where they belong by now, since an observer can begin another transition
    appearanceCoordinator.begin(from: leavingPage, to: arrivingPage)
    if !isAnimated {
      slot.slides.endAll()
    }
  }

  // MARK: - Bar

  /// Shows the top page's content in the bar, and follows its changes.
  ///
  /// - Parameter transition: How the bar goes to the content.
  private func updateBar(_ transition: NavigationBar.Transition) {
    guard let barView else {
      return
    }

    let slot = topSlot
    let content = barContent(of: slot)
    let previousSlot = stackSlots.dropLast().last
    let previousContent = previousSlot.flatMap { barContent(of: $0) }
    let backTitle = previousSlot.map { _ in previousContent?.value.title ?? "" }
    let shownContent = content?.value ?? NavigationBarContent()
    barView.frame = barFrame // the bar animates at its size, even before the first layout
    barView.show(shownContent, of: slot.page, backTitle: backTitle, transition: transition)
    showBarShadow(shownContent, over: slot)
    if let previousSlot, let previousContent {
      showBarShadow(previousContent.value, over: previousSlot)
    }
    barContentObservations = [
      content?.observe { [weak self, weak barView, weak slot] content in
        barView?.update(content)
        if let self, let slot {
          showBarShadow(content, over: slot)
        }
      },
      previousContent?.observe { [weak self, weak barView, weak previousSlot] content in
        barView?.update(backTitle: content.title)
        if let self, let previousSlot {
          showBarShadow(content, over: previousSlot)
        }
      },
    ].compactMap { $0 }
  }

  /// Shows the bar's shadow over the top of a page while the page's bar content has one, so the shadow slides along
  /// with the page.
  ///
  /// It goes with the content that the bar shows. The shadows of the top page and of the page under it, which can be
  /// seen while a page slides, follow the changes that the bar follows. Another page keeps its shadow until it's on top
  /// again.
  ///
  /// - Parameters:
  ///   - content: The bar's content for the page.
  ///   - slot: The page's slot.
  private func showBarShadow(_ content: NavigationBarContent, over slot: PageSlot) {
    slot.hostView.barShadowHeight = content.hasShadow ? barFrame.height : nil
  }

  /// The bar content of a slot's page.
  ///
  /// - Parameter slot: The slot.
  /// - Returns: The bar content, or `nil` if the page isn't a navigation page.
  private func barContent(of slot: PageSlot) -> Binding<NavigationBarContent>? {
    (slot.page as? NavigationPageType)?.navigationBarContent
  }

  // MARK: - Hierarchy

  /// Adds the pages that can be seen, and removes the others.
  private func updateHierarchy() {
    for slot in slots where slot.isLeaving && !slot.slides.isSliding {
      slot.hostView.removePageView()
      slot.hostView.removeFromSuperview()
    }
    slots.removeAll { $0.isLeaving && !$0.slides.isSliding }

    // from the top down, a page in the stack covers the pages below it once it's in place
    var visibleViews: [View] = []
    var isCovered = false
    for slot in slots.reversed() where slot.isLeaving || !isCovered {
      visibleViews.insert(slot.hostView, at: 0)
      isCovered = isCovered || (!slot.isLeaving && !slot.slides.isSliding)
    }
    // a page that comes back slides in from under the page over it
    updateSubviews(of: slots.map(\.hostView), visible: visibleViews, willAdd: { $0.frame = coveredFrame })
  }

  /// Moves a page's view over the other pages, and under the bar.
  ///
  /// - Parameter hostView: The page's view.
  private func moveToTop(_ hostView: View) {
    guard let barView else {
      if subviews.last !== hostView {
        addSubview(hostView)
      }
      return
    }
    if subviews.dropLast().last !== hostView {
      #if canImport(AppKit)
      addSubview(hostView, positioned: .below, relativeTo: barView)
      #endif
      #if canImport(UIKit)
      insertSubview(hostView, belowSubview: barView)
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
    if let event = NSApp?.currentEvent, event.type == .keyDown, barView?.pressButton(with: event) == true {
      return
    }
    nextResponder?.tryToPerform(action, with: sender)
  }
  #endif

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    for slot in slots where slot.hostView.superview === self {
      slot.hostView.frame = frame(of: slot)
    }
    barView?.frame = barFrame
    ChouTi.assert(barView?.isHidden != true, "the navigation bar can't be hidden")
  }

  /// The frame that the bar is in.
  private var barFrame: CGRect {
    CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: NavigationBar.defaultHeight)
  }

  /// The frame that a slot is in, or slides to.
  ///
  /// A page that slides in fills the view, so it slides relative to the view's left edge. A page that slides out keeps
  /// its width beyond the view, so it slides relative to the view's right edge.
  ///
  /// - Parameter slot: The slot.
  /// - Returns: The frame.
  private func frame(of slot: PageSlot) -> CGRect {
    if slot.isLeaving {
      return CGRect(x: bounds.maxX, y: bounds.minY, width: slot.hostView.frame.width, height: bounds.height)
    }
    return slot === topSlot ? bounds : coveredFrame
  }

  /// The frame of a page that is under another one.
  private var coveredFrame: CGRect { bounds.translate(dx: -bounds.width / 3) }
}
