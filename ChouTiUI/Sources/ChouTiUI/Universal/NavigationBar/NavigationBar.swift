//
//  NavigationBar.swift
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
import ComposeUI

/// The navigation bar of a navigation view.
public final class NavigationBar: BaseView {

  /// How the bar goes from one content to another.
  enum Transition {

    case none
    case push
    case pop
  }

  /// The default height of a navigation bar.
  public nonisolated static var defaultHeight: CGFloat { Sizing.navigationBarHeight }

  /// The block to call when the back button is tapped.
  var onBack: (() -> Void)?

  #if canImport(AppKit)
  /// The key whose press the bar took last, with its modifier keys, so the bar takes the key's repeats while it's held.
  private var heldKey: (keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags)?

  /// The block that returns whether the bar goes away, such as under a page that slides over it, so its buttons take no
  /// keys.
  var isLeaving: () -> Bool = { false }
  #endif

  private let backgroundView = ComposeView()

  /// The views that show the content now.
  private var itemsView: NavigationBarItemsView?

  /// The content that the next layout shows.
  private var pendingContent: NavigationBarContent?

  /// The title of the previous page that the next layout shows in the back button.
  private var pendingBackTitle: String?

  // MARK: - Init

  /// Initialize a navigation bar.
  public init() {
    super.init(frame: .zero)

    addSubview(backgroundView)
    // the pages show the bar's shadow, so it slides along with them
    backgroundView.setContent { view in
      BarBackground.make(edge: .bottom, hasShadow: false, scale: view.displayScale)
    }
    backgroundView.setNeedsRefresh(animated: false)
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - Content

  /// Shows the content of a page.
  ///
  /// - Parameters:
  ///   - content: The content.
  ///   - pageView: The view of the page. If the page's content still goes away, it turns around.
  ///   - backTitle: The title of the previous page, or `nil` for the first page.
  ///   - transition: How to go from the old content to the new one.
  func show(_ content: NavigationBarContent, of pageView: View, backTitle: String?, transition: Transition) {
    showPendingChanges() // the old page's latest content, which the new items mustn't get
    layoutIfNeeded() // the old items move from their places at the bar's size

    let isAnimated = transition != .none && window != nil
    let oldItemsView = itemsView
    let allOldItemsViews = subviews.compactMap { $0 as? NavigationBarItemsView }
    let newItemsView: NavigationBarItemsView
    if isAnimated, let leavingItemsView = allOldItemsViews.first(where: { $0 !== oldItemsView && $0.pageView === pageView }) {
      newItemsView = leavingItemsView
      newItemsView.update(content)
      newItemsView.update(backTitle: backTitle)
    } else {
      newItemsView = NavigationBarItemsView(content: content, of: pageView, backTitle: backTitle, onBack: { [weak self] in self?.onBack?() })
      if let lowestItemsView = allOldItemsViews.first {
        insertSubview(newItemsView, belowSubview: lowestItemsView)
      } else {
        addSubview(newItemsView)
      }
    }
    itemsView = newItemsView
    newItemsView.frame = bounds
    newItemsView.layoutIfNeeded()

    guard isAnimated, let oldItemsView else {
      allOldItemsViews.forEach { $0.removeFromSuperview() } // also the ones that still leave
      return
    }
    bringSubviewToFront(oldItemsView) // the items that leave are on top
    newItemsView.animateIn(transition)
    oldItemsView.animateOut(transition)
  }

  /// Shows other content of the same page at the bar's next layout, so many changes update the bar once. It doesn't
  /// stop the animations that bring the page in.
  ///
  /// - Parameter content: The content.
  func update(_ content: NavigationBarContent) {
    pendingContent = content
    setNeedsLayout()
  }

  /// Shows another title of the previous page in the back button at the bar's next layout.
  ///
  /// - Parameter backTitle: The title of the previous page.
  func update(backTitle: String) {
    pendingBackTitle = backTitle
    setNeedsLayout()
  }

  #if canImport(UIKit)
  /// Catches the items of a push's or a pop's pages where they show on screen, for a swipe.
  ///
  /// - Parameters:
  ///   - pageView: The view of the page that the transition takes away.
  ///   - isPush: Whether the transition is a push, or a pop.
  ///   - onLayout: The block to call with the items' places after a layout, so the swipe moves them from there.
  /// - Returns: How the items move from where the transition starts to where it ends.
  func catchForSwipe(leavingPage pageView: View, isPush: Bool, onLayout: @escaping ([SwipeTrack.Layout]) -> Void) -> [SwipeTrack] {
    let leavingItemsView = subviews.lazy.compactMap { $0 as? NavigationBarItemsView }.first { $0 !== self.itemsView && $0.pageView === pageView }
    return (leavingItemsView?.catchForSwipe(isArriving: false, isPush: isPush, onLayout: onLayout) ?? [])
      + (itemsView?.catchForSwipe(isArriving: true, isPush: isPush, onLayout: onLayout) ?? [])
  }

  /// Stops telling the swipe where the items are, as it ended.
  func endSwipe() {
    for itemsView in subviews.compactMap({ $0 as? NavigationBarItemsView }) {
      itemsView.endSwipe()
    }
  }
  #endif

  /// Shows the content and the back title that changed since the last layout.
  private func showPendingChanges() {
    if let content = pendingContent {
      pendingContent = nil
      itemsView?.update(content)
    }
    if let backTitle = pendingBackTitle {
      pendingBackTitle = nil
      itemsView?.update(backTitle: backTitle)
    }
  }

  // MARK: - Keys

  #if canImport(AppKit)
  /// Lets the buttons take their keyboard shortcuts.
  ///
  /// AppKit offers a key to the window's views before the focused view gets it. A shortcut with Command or Control goes
  /// to the buttons at once. Another key, such as an arrow key, goes to them now only when nothing in the window has
  /// the keyboard focus. Otherwise the focused view, such as a text field or a list that scrolls left and right, gets
  /// it first: the navigation view presses a button only if the key's action comes up to it.
  override public func performKeyEquivalent(with event: NSEvent) -> Bool {
    if !event.isARepeat {
      heldKey = nil // a new key ends the hold, also one that the focused view takes
      if !Self.isShortcut(event), !isOutsideKeyboardFocus {
        return false
      }
    }
    return pressButton(with: event)
  }

  /// Presses the button that a key is a shortcut of, if the bar shows one.
  ///
  /// Holding a key taps the button once, and the bar takes the key's repeats without a tap, so they don't go on to a
  /// menu or to the views around. A bar that goes away, such as under a page that slides over it, takes no new keys.
  ///
  /// - Parameter event: The key event.
  /// - Returns: Whether a button took the key.
  func pressButton(with event: NSEvent) -> Bool {
    guard !event.isARepeat else {
      // also once the key's tap has changed or covered the buttons, or moved the focus
      return heldKey.map { $0 == Self.key(of: event) } ?? false
    }
    let isPressed = !isLeaving() && super.performKeyEquivalent(with: event)
    heldKey = isPressed ? Self.key(of: event) : nil
    return isPressed
  }

  /// Returns the key of a key event, with its modifier keys apart from Caps Lock.
  ///
  /// - Parameter event: The key event.
  /// - Returns: The key's code and modifier keys.
  private static func key(of event: NSEvent) -> (keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags) {
    (event.keyCode, event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock))
  }

  /// Returns whether a key event is a shortcut that no focused view types or moves with: a key with Command or Control.
  ///
  /// - Parameter event: The key event.
  /// - Returns: Whether the event is such a shortcut.
  private static func isShortcut(_ event: NSEvent) -> Bool {
    !event.modifierFlags.isDisjoint(with: [.command, .control])
  }

  /// Whether no view at or inside the bar's place has the keyboard focus: the window has it, or a view around the bar,
  /// so the key won't come up to the navigation view.
  private var isOutsideKeyboardFocus: Bool {
    guard let window else {
      return false
    }
    guard let firstResponder = window.firstResponder, firstResponder !== window else {
      return true
    }
    return (firstResponder as? NSView).map { isDescendant(of: $0) } ?? false
  }
  #endif

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    backgroundView.frame = bounds
    itemsView?.frame = bounds
    showPendingChanges()
    itemsView?.layoutIfNeeded() // the items lay out once, at the bar's size, for all the changes
  }
}
