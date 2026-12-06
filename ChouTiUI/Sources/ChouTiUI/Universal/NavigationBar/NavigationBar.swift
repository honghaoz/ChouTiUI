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

/// The navigation bar of a navigation view, in the iOS 6 style.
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

  private let background = ComposeView()
  private let cornerRadius: CGFloat

  private var content = NavigationBarContent()

  /// The views that show the content now.
  private var itemsView: NavigationBarItemsView?

  // MARK: - Init

  /// Initialize a navigation bar.
  ///
  /// - Parameter cornerRadius: The radius of the top corners that the highlight along the top edge follows. Pass 0 for no
  ///   highlight. The default value is the radius of a standard window's corners on macOS, and 0 on other platforms.
  public init(cornerRadius: CGFloat = NavigationBar.defaultCornerRadius) {
    self.cornerRadius = cornerRadius

    super.init(frame: .zero)

    addSubview(background)
    background.clippingBehavior = .never
    updateBackground()
  }

  /// The default radius of the top corners.
  @usableFromInline
  static var defaultCornerRadius: CGFloat {
    #if os(macOS)
    return Sizing.macOS.windowCornerRadius
    #else
    return 0
    #endif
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
    layoutIfNeeded() // the old items move from their places at the bar's size

    let hadShadow = self.content.hasShadow
    self.content = content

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

    if hadShadow != content.hasShadow {
      updateBackground()
    }

    guard isAnimated, let oldItemsView else {
      allOldItemsViews.forEach { $0.removeFromSuperview() } // also the ones that still leave
      return
    }
    bringSubviewToFront(oldItemsView) // the items that leave are on top
    newItemsView.animateIn(transition)
    oldItemsView.animateOut(transition)
  }

  /// Shows other content of the same page. It doesn't stop the animations that bring the page in.
  ///
  /// - Parameter content: The content.
  func update(_ content: NavigationBarContent) {
    let hadShadow = self.content.hasShadow
    self.content = content
    itemsView?.update(content)
    if hadShadow != content.hasShadow {
      updateBackground()
    }
  }

  /// Shows another title of the previous page in the back button.
  ///
  /// - Parameter backTitle: The title of the previous page.
  func update(backTitle: String) {
    itemsView?.update(backTitle: backTitle)
  }

  private func updateBackground() {
    background.setContent { [cornerRadius, hasShadow = content.hasShadow] view in
      NavigationBarBackground.make(cornerRadius: cornerRadius, hasShadow: hasShadow, scale: view.displayScale)
    }
    background.setNeedsRefresh(animated: false)
  }

  // MARK: - Back Key

  #if canImport(AppKit)
  /// Lets the back button take the left arrow key when nothing in the window has the keyboard focus.
  ///
  /// AppKit offers a key to the window's views before the focused view gets it. A focused view, such as a text field or
  /// a list that scrolls left and right, gets the key first: the navigation view presses the back button only if the
  /// key's action comes up to it.
  override public func performKeyEquivalent(with event: NSEvent) -> Bool {
    if NavigationBarButtonItem.isBackKey(event), !isOutsideKeyboardFocus {
      return false
    }
    return super.performKeyEquivalent(with: event)
  }

  /// Presses the back button with the left arrow key, if the bar shows one.
  ///
  /// - Parameter event: The key event.
  /// - Returns: Whether the back button took the key.
  func pressBackButton(with event: NSEvent) -> Bool {
    super.performKeyEquivalent(with: event)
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

    background.frame = bounds
    itemsView?.frame = bounds
  }
}
