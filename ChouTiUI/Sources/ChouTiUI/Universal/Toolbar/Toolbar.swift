//
//  Toolbar.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/12/26.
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

#if os(iOS)

import UIKit

import ChouTi
import ComposeUI

/// A tool bar.
///
/// ```swift
/// let toolbar = Toolbar(items: [
///   .button(.title("Edit", action: { ... })),
///   .flexibleSpace,
///   .button(.title("Done", style: .bordered, action: { ... })),
/// ])
/// toolbar.frame = CGRect(
///   x: 0,
///   y: view.bounds.height - Toolbar.defaultHeight - view.safeAreaInsets.bottom,
///   width: view.bounds.width,
///   height: Toolbar.defaultHeight + view.safeAreaInsets.bottom
/// )
/// ```
public final class Toolbar: BaseView {

  /// An item on a toolbar.
  public enum Item {

    /// A button.
    case button(BarButtonItem)

    /// A space that takes an equal share of the width that the buttons and the fixed spaces leave.
    case flexibleSpace

    /// A space with a width of at least 0.
    case fixedSpace(CGFloat)
  }

  /// The height of a toolbar above the bottom safe area, the same as a navigation bar's.
  public nonisolated static var defaultHeight: CGFloat { Sizing.iOS.navigationBarHeight }

  /// The items, from left to right.
  public var items: [Item] {
    didSet {
      itemsView.setNeedsRefresh(animated: false)
    }
  }

  private let background = ComposeView()

  private let itemsView = ComposeView()

  /// The height above the bottom safe area that the background was made for.
  private var barHeight: CGFloat?

  // MARK: - Init

  /// Initialize a toolbar.
  ///
  /// - Parameter items: The items, from left to right.
  public init(items: [Item] = []) {
    self.items = items

    super.init(frame: .zero)

    background.clippingBehavior = .never
    addSubview(background)
    addSubview(itemsView)

    itemsView.setContent { [weak self] view in
      if let self {
        self.makeItems(scale: view.displayScale)
      }
    }
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    let barHeight = max(0, bounds.height - safeAreaInsets.bottom)
    background.frame = bounds
    if barHeight != self.barHeight {
      self.barHeight = barHeight
      // TODO: tweak the gradient colors, a line shows from the top of the safe area to the bottom of the screen
      // TODO: make the top shadow lighter, it looks a bit too dark
      // TODO: add a white highlight line along the top edge
      background.setContent { view in
        BarBackground.make(edge: .top, hasShadow: true, gradientHeight: barHeight, scale: view.displayScale)
      }
      background.setNeedsRefresh(animated: false)
    }

    itemsView.frame = CGRect(
      x: bounds.minX + safeAreaInsets.left,
      y: bounds.minY,
      width: max(0, bounds.width - safeAreaInsets.left - safeAreaInsets.right),
      height: barHeight
    )
  }

  /// Makes the content of the items: the buttons in a row, with the edge insets at its ends and a gap between two
  /// buttons next to each other. A space takes the place of the gap. The row is made of layout nodes, so it fits any
  /// width that the toolbar gets, also while it animates to a new size, such as when the device rotates.
  ///
  /// - Parameter scale: The scale of the display.
  /// - Returns: The content.
  @ComposeContentBuilder
  private func makeItems(scale: DisplayScale) -> ComposeContent {
    HStack(spacing: 0) {
      Spacer(width: Constants.edgeInset, height: 0)
      for (index, item) in items.enumerated() {
        switch item {
        case .button(let button):
          if index > 0, items[index - 1].isButton {
            Spacer(width: Constants.gap, height: 0)
          }
          button.makeNode(scale: scale)
        case .flexibleSpace:
          // flexible spaces share the width that is left equally
          Spacer(height: 0)
        case .fixedSpace(let width):
          ChouTi.assert(width >= 0, "a toolbar's fixed space must not be negative", metadata: ["width": "\(width)"])
          Spacer(width: width, height: 0)
        }
      }
      Spacer(width: Constants.edgeInset, height: 0)
    }
    .frame(width: .flexible, height: .flexible, alignment: .left)
  }

  // MARK: - Constants

  private enum Constants {

    static let edgeInset: CGFloat = Sizing.iOS.navigationBarButtonEdgeInsets
    static let gap: CGFloat = Sizing.iOS.navigationBarButtonEdgeInsets
  }
}

// MARK: - Item

private extension Toolbar.Item {

  /// Whether the item is a button.
  var isButton: Bool {
    switch self {
    case .button:
      return true
    case .flexibleSpace,
         .fixedSpace:
      return false
    }
  }
}

#endif
