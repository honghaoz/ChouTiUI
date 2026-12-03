//
//  NavigationBarItemsView.swift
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

/// The title and the buttons of one page on a navigation bar.
final class NavigationBarItemsView: BaseView {

  private var content: NavigationBarContent
  private var backTitle: String?
  private let onBack: () -> Void

  private let leadingView = ComposeView()
  private let titleView = ComposeView()
  private let trailingView = ComposeView()

  /// The buttons in the leading view.
  private var leadingItems: [NavigationBarButtonItem] = []

  /// Whether the back button in the leading view is short, or `nil` before the first layout.
  private var usesShortBackTitle: Bool?

  // MARK: - Init

  /// Initialize a view for the content of a page.
  ///
  /// - Parameters:
  ///   - content: The content.
  ///   - backTitle: The title of the previous page, or `nil` for the first page.
  ///   - onBack: The block to call when the back button is tapped.
  init(content: NavigationBarContent, backTitle: String?, onBack: @escaping () -> Void) {
    self.content = content
    self.backTitle = backTitle
    self.onBack = onBack

    super.init(frame: .zero)

    for view in [leadingView, trailingView] {
      view.clippingBehavior = .never
    }
    showContent()
    for view in [titleView, leadingView, trailingView] {
      addSubview(view)
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - Content

  /// Shows other content of the same page.
  ///
  /// - Parameter content: The content.
  func update(_ content: NavigationBarContent) {
    self.content = content

    showContent()
    updateLeadingItems()
  }

  /// Shows another title of the previous page in the back button.
  ///
  /// - Parameter backTitle: The title of the previous page.
  func update(backTitle: String) {
    guard self.backTitle != backTitle else {
      return
    }
    self.backTitle = backTitle

    updateLeadingItems()
  }

  /// Lays out with new buttons on the left side.
  private func updateLeadingItems() {
    usesShortBackTitle = nil
    setNeedsLayout()
    layoutIfNeeded()
  }

  /// Shows the title and the buttons on the right side. The buttons on the left side depend on the layout.
  private func showContent() {
    titleView.setContent { [title = content.title] in
      LabelNode(title)
        .font(NavigationBarStyle.titleFont)
        .textColor(NavigationBarStyle.titleColor)
        .textShadow(Themed(NavigationBarStyle.titleShadow(opacity: 1)))
        // a title that is cut off can be shorter than its space, and starts at the left edge then
        .textAlignment(.left)
        .fixedSize(width: false, height: true)
    }
    titleView.setNeedsRefresh(animated: false)
    setItems(content.trailingItems, in: trailingView)
  }

  // MARK: - Layout

  override func layoutSubviews() {
    super.layoutSubviews()

    guard bounds.width > 0 else {
      return
    }

    let insets = Self.sideInsets(of: self)
    let titleSize = titleSize
    let trailingWidth = Self.sideWidth(of: content.trailingItems) + insets.right
    let layout = NavigationBarLayout(
      barWidth: bounds.width,
      titleWidth: titleSize.width,
      leadingWidth: Self.sideWidth(of: makeLeadingItems(isShort: false)) + insets.left,
      shortLeadingWidth: Self.sideWidth(of: makeLeadingItems(isShort: true)) + insets.left,
      trailingWidth: trailingWidth
    )

    if usesShortBackTitle != layout.usesShortBackTitle {
      usesShortBackTitle = layout.usesShortBackTitle
      leadingItems = makeLeadingItems(isShort: layout.usesShortBackTitle)
      setItems(leadingItems, in: leadingView)
    }
    let leadingWidth = Self.sideWidth(of: leadingItems) + insets.left
    leadingView.frame = frame(of: leadingItems, x: { _ in Constants.edgeInset + insets.left })
    // the buttons on the left side push the ones on the right side out of a bar that is too narrow for both
    trailingView.frame = frame(of: content.trailingItems, x: { max(bounds.width - Constants.edgeInset - insets.right - $0, leadingView.frame.maxX) })

    let x: CGFloat
    switch layout.titlePlacement {
    case .center:
      x = (bounds.width - layout.titleWidth) / 2
    case .afterLeading:
      x = leadingWidth
    case .beforeTrailing:
      x = bounds.width - trailingWidth - layout.titleWidth
    }
    titleView.frame = CGRect(x: x, y: centeredY(height: titleSize.height), width: layout.titleWidth, height: titleSize.height)
      .rounded(scaleFactor: Screen.mainScreenScale)
  }

  /// The size of the space that the title is in the center of.
  private var titleSize: CGSize {
    let width = content.title.size(withAttributes: [.font: NavigationBarStyle.titleFont]).width
    return CGSize(width: width.ceil(nearest: .pixel), height: max(0, bounds.height - Constants.topInset))
  }

  /// Makes the buttons on the left side, with a back button for a pushed page that has none.
  ///
  /// - Parameter isShort: Whether the back button is short.
  /// - Returns: The buttons.
  private func makeLeadingItems(isShort: Bool) -> [NavigationBarButtonItem] {
    guard content.leadingItems.isEmpty, let backTitle else {
      return content.leadingItems
    }
    return [.back(isShort || backTitle.isEmpty ? Constants.shortBackTitle : backTitle, action: onBack)]
  }

  /// Shows buttons in a view.
  ///
  /// - Parameters:
  ///   - items: The buttons.
  ///   - view: The view.
  private func setItems(_ items: [NavigationBarButtonItem], in view: ComposeView) {
    view.isHidden = items.isEmpty
    view.setContent {
      HStack(spacing: Constants.gap) {
        for item in items {
          item.makeNode()
        }
      }
    }
    view.setNeedsRefresh(animated: false)
  }

  /// The frame of the buttons on a side.
  ///
  /// - Parameters:
  ///   - items: The buttons.
  ///   - x: Provides the left edge for the width.
  /// - Returns: The frame.
  private func frame(of items: [NavigationBarButtonItem], x: (_ width: CGFloat) -> CGFloat) -> CGRect {
    let width = items.reduce(0) { $0 + $1.size.width } + Constants.gap * CGFloat(max(0, items.count - 1))
    let height = Sizing.iOS.navigationBarButtonHeight
    return CGRect(x: x(width), y: centeredY(height: height), width: width, height: height)
  }

  /// The width that the buttons on a side take, with the spaces beside them.
  ///
  /// - Parameter items: The buttons.
  /// - Returns: The width.
  private static func sideWidth(of items: [NavigationBarButtonItem]) -> CGFloat {
    items.reduce(Constants.edgeInset) { $0 + $1.size.width + Constants.gap }
  }

  /// The top edge of something in the vertical center of the bar, below the window's title bar.
  ///
  /// - Parameter height: The height.
  /// - Returns: The top edge.
  private func centeredY(height: CGFloat) -> CGFloat {
    Constants.topInset + (bounds.height - Constants.topInset - height) / 2
  }

  /// The space at the sides that the bar's buttons leave free.
  ///
  /// - Parameter view: The view.
  /// - Returns: The space on the left and on the right.
  private static func sideInsets(of view: View) -> (left: CGFloat, right: CGFloat) {
    #if os(iOS)
    return (view.safeAreaInsets.left, view.safeAreaInsets.right)
    #else
    return (0, 0)
    #endif
  }

  // MARK: - Constants

  private enum Constants {

    static let edgeInset: CGFloat = Sizing.iOS.navigationBarButtonEdgeInsets
    static let gap: CGFloat = Sizing.iOS.navigationBarButtonEdgeInsets
    static let shortBackTitle = "Back"

    #if os(macOS)
    /// The height of the window's title bar, which the bar covers too.
    static let topInset: CGFloat = Sizing.macOS.windowTitleBarHeight
    #else
    static let topInset: CGFloat = 0
    #endif
  }
}
