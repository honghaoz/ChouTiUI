//
//  ListView.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/23/26.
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

/// A scrolling list of rows.
///
/// ```swift
/// let listView = ListView()
/// listView.rows = items.map { item in
///   ListRow(id: item.title, title: item.title, accessory: .arrow) {
///     router.push(item.makePage())
///   }
/// }
/// ```
///
/// To start the rows below a bar that covers the top of the list, set `contentInset`. The scroll indicator follows it.
/// On macOS, a list longer than the view still starts under the bar.
///
/// A tapped row stays highlighted while the page that it opens is shown. Call `deselectRow()` when the list's page is
/// about to appear again, such as from its `viewAppearance`, or in the row's action if the row opens no page.
public final class ListView: ComposeView {

  /// The rows, from top to bottom.
  ///
  /// Changes made one after another show together in the next refresh.
  public var rows: [ListRow] {
    get {
      rowsLayout.rows
    }
    set {
      setRows(newValue, animated: true)
    }
  }

  /// The highlight of the rows that don't have their own. The default value is `.blue`.
  public var rowHighlight: ListRowHighlight = .blue {
    didSet {
      setNeedsRefresh()
    }
  }

  /// The rows that the list shows, with their measurements.
  private var rowsLayout = ListRowsLayout(rows: [])

  /// The id of the row that stays highlighted after a tap.
  private var selectedRowId: String? {
    didSet {
      if selectedRowId != oldValue {
        setNeedsRefresh()
      }
    }
  }

  // MARK: - Init

  /// Initialize a list.
  ///
  /// - Parameter rows: The rows, from top to bottom.
  public init(rows: [ListRow] = []) {
    super.init(frame: .zero)

    (self as ScrollView).overrideTheme = .light
    backgroundColor = .white
    #if canImport(AppKit)
    drawsBackground = true
    #endif
    #if canImport(UIKit)
    automaticallyAdjustsScrollIndicatorInsets = false
    #endif

    // a list bounces only up and down, also when it's shorter than the view
    scrollBehavior = .manual
    isScrollEnabled = true
    alwaysBounceVertical = true

    setRows(rows, animated: false)
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - Rows

  /// Sets the rows.
  ///
  /// - Parameters:
  ///   - rows: The rows, from top to bottom.
  ///   - animated: Whether the change is animated.
  public func setRows(_ rows: [ListRow], animated: Bool) {
    ChouTi.assert(Set(rows.map(\.id)).count == rows.count, "the ids of a list's rows must be unique")
    rowsLayout = ListRowsLayout(rows: rows)
    if !rows.contains(where: { $0.id == selectedRowId }) {
      selectedRowId = nil
    }
    setNeedsRefresh(animated: animated)
  }

  /// Fades out the highlight of the row that was tapped last.
  public func deselectRow() {
    selectedRowId = nil
  }

  /// Keeps a tapped row highlighted and calls its action.
  ///
  /// - Parameter row: The row.
  private func didTap(_ row: ListRow) {
    selectedRowId = row.id
    row.action?()
  }

  // MARK: - ComposeView

  /// The width that the list was last refreshed for.
  private var refreshedWidth: CGFloat?

  override public func refresh(animated: Bool = true) {
    refreshedWidth = bounds.width
    super.refresh(animated: animated)
  }

  override public func layoutSubviews() {
    // measuring the rows for a new width adds to what ComposeUI keeps until a refresh, so refresh for each width
    if bounds.width != refreshedWidth {
      #if canImport(UIKit)
      // the rows follow an animated resize, such as a rotation, and don't animate on their own in any other
      let isResizeAnimated = UIView.inheritedAnimationDuration > 0
      #else
      let isResizeAnimated = false
      #endif
      setNeedsRefresh(animated: isResizeAnimated)
    }
    super.layoutSubviews()
  }

  @ComposeContentBuilder
  override public var content: ComposeContent {
    let selectedRowId = selectedRowId
    let rowHighlight = rowHighlight
    VStack(spacing: 0) {
      ListRowsNode(rowsLayout: rowsLayout) { [weak self] row in
        row.makeNode(isSelected: row.id == selectedRowId, listHighlight: rowHighlight, onTap: { self?.didTap(row) })
          .fixedId("row-\(row.id)") // an id such as "B" is one of ComposeUI's own
      }
      ListEmptyRowsNode()
    }
  }

  #if canImport(UIKit)
  override public var contentInset: UIEdgeInsets {
    didSet {
      scrollIndicatorInsets = contentInset
      // a list at its top stays there, so the bar doesn't cover the first row
      if contentInset.top != oldValue.top, contentOffset.y <= -oldValue.top {
        contentOffset.y = -contentInset.top
      }
    }
  }
  #endif
}
