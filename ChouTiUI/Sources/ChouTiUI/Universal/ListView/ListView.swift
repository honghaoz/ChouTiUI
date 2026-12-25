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
///
/// When the rows change, the first visible row that stays in the list keeps its place on the screen, and a list at its
/// top stays there. The list uses `onWillLayout(_:)` and `onWillRender(_:)` for this, so don't set them.
public final class ListView: ComposeView {

  /// The rows, from top to bottom.
  ///
  /// Changes made one after another show together in the next refresh, animated. Rows are matched by their ids.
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

  /// The transition of the rows that are added to the list or removed from it. The default value is `.opacity()`.
  ///
  /// The other rows slide to their new places. Rows that scroll into the view don't run it. A row can have its own
  /// transition, see `ListRow.transition(_:)`.
  public var rowTransition: RenderableTransition {
    get {
      changeAnimator.rowTransition
    }
    set {
      changeAnimator.rowTransition = newValue
    }
  }

  /// The latest rows, with their measurements.
  private var rowsLayout = ListRowsLayout(rows: [])

  /// The rows as the content was laid out last, or `nil` before the first time.
  private var laidOutRows: ListRowsChange.Rows?

  /// The rows that the list showed in its last render pass, or `nil` before the first one.
  private var shownRows: ListRowsChange.Rows?

  let changeAnimator = ListChangeAnimator()

  /// Where the list was scrolled to as the render pass started, since a new content size can move it.
  private var scrollBeforeLayout: (offset: CGFloat, range: ClosedRange<CGFloat>, contentHeight: CGFloat) = (0, 0 ... 0, 0)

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

    // rows that scroll in and out don't animate
    animationBehavior = .dynamic { _, renderType in
      switch renderType {
      case .refresh(let isAnimated):
        return isAnimated
      case .boundsChange:
        return false
      }
    }
    onWillLayout { [unowned self] _, _ in // swiftlint:disable:this unowned_variable_capture
      changeAnimator.endPass()
      scrollBeforeLayout = (contentOffset.y, contentOffsetRange(contentHeight: contentSize.height), contentSize.height)
    }
    onWillRender { [unowned self] _, context in // swiftlint:disable:this unowned_variable_capture
      willRender(context)
    }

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
    if let selectedRowId, !rows.contains(where: { $0.id == selectedRowId }) {
      self.selectedRowId = nil
    }
    // outside a window, animations don't run
    setNeedsRefresh(animated: animated && window != nil)
  }

  /// Fades out the highlight of the row that was tapped last.
  public func deselectRow() {
    selectedRowId = nil
  }

  /// Keeps a tapped row highlighted and calls its action.
  ///
  /// - Parameters:
  ///   - row: The row.
  ///   - rowsLayout: The rows that the list showed the row with, or `nil` if the list doesn't keep them anymore.
  private func didTap(_ row: ListRow, in rowsLayout: ListRowsLayout?) {
    // a row can be tapped while it's leaving the list
    guard rowsLayout === self.rowsLayout || self.rowsLayout.ids.index(of: row.id) != nil else {
      return
    }
    selectedRowId = row.id
    row.action?()
  }

  // MARK: - Row Changes

  /// Shows the changes of the rows since the last render pass, before the rows are placed.
  ///
  /// - Parameter context: The render pass's context.
  private func willRender(_ context: WillRenderContext) {
    guard let rows = laidOutRows else {
      return
    }

    changeAnimator.removeEndedSlides()
    if let shownRows, shownRows.positions !== rows.positions {
      let change = ListRowsChange(oldRows: shownRows, newRows: rows)
      contentOffset.y = ListScrollPosition.contentOffset(
        from: scrollBeforeLayout.offset,
        oldRange: scrollBeforeLayout.range,
        newRange: contentOffsetRange(contentHeight: context.contentSize.height),
        change: change
      )
      changeAnimator.show(
        change,
        oldVisibleRange: scrollBeforeLayout.offset ... scrollBeforeLayout.offset + context.renderBounds.height,
        oldContentHeight: scrollBeforeLayout.contentHeight,
        offsetChange: contentOffset.y - scrollBeforeLayout.offset,
        isAnimated: context.renderType == .refresh(isAnimated: true) && allowsAnimations(in: context.renderType)
      )
    }
    shownRows = rows
  }

  /// Returns whether `animationBehavior` allows animations in a render pass.
  private func allowsAnimations(in renderType: RenderType) -> Bool {
    switch animationBehavior {
    case .default:
      return true
    case .disabled:
      return false
    case .dynamic(let shouldAnimate):
      return shouldAnimate(self, renderType)
    }
  }

  /// Returns the content offsets that the list rests between.
  ///
  /// - Parameter contentHeight: The height of the content.
  /// - Returns: The y offsets at the list's top and at its end.
  private func contentOffsetRange(contentHeight: CGFloat) -> ClosedRange<CGFloat> {
    let insets = adjustedContentInset
    return -insets.top ... max(-insets.top, contentHeight + insets.bottom - visibleSize.height)
  }

  // MARK: - ComposeView

  /// The width that the list was last refreshed for.
  private var refreshedWidth: CGFloat?

  override public func refresh(animated: Bool = true) {
    refreshedWidth = bounds.width
    super.refresh(animated: animated)
  }

  override public func sizeThatFits(_ size: CGSize) -> CGSize {
    // this lays out other content, not the content that the list shows
    let laidOutRows = laidOutRows
    defer { self.laidOutRows = laidOutRows }
    return super.sizeThatFits(size)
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
    let changeAnimator = changeAnimator
    VStack(spacing: 0) {
      ListRowsNode(
        rowsLayout: rowsLayout,
        changeAnimator: changeAnimator,
        onLayout: { [weak self, ids = rowsLayout.ids] positions in
          self?.laidOutRows = ListRowsChange.Rows(ids: ids, positions: positions)
        },
        makeRowNode: { [weak self, weak rowsLayout] row in
          row.makeNode(isSelected: row.id == selectedRowId, listHighlight: rowHighlight, onTap: { self?.didTap(row, in: rowsLayout) })
            .fixedId("row-\(row.id)") // an id such as "B" is one of ComposeUI's own
            .transition(changeAnimator.transition(for: row))
        }
      )
      ListEmptyRowsNode(rowCount: rowsLayout.rows.count, changeAnimator: changeAnimator)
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
