//
//  ListRow.swift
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

import ComposeUI

/// A row in a `ListView`.
///
/// A row is a cheap value. Make new ones for each change to the list.
public struct ListRow {

  /// The mark at the end of a row.
  public enum Accessory {

    /// No mark.
    case none

    /// An arrow, for a row that opens a page.
    case arrow

    /// A checkmark, for a row that is on.
    case checkmark
  }

  /// The row's id, which is unique in the list.
  public let id: String

  /// The highlight that the row shows, or `nil` for the list's.
  let highlight: ListRowHighlight?

  /// The transition that the row runs as it's added or removed, or `nil` for the list's.
  private(set) var transition: RenderableTransition?

  /// The id of the rows that can take over the row's button, or `nil` if no row can.
  private(set) var reuseId: String?

  /// The block that makes the row's content. It's given the highlight that the row shows now, or `nil` for none.
  let content: (_ shownHighlight: ListRowHighlight?) -> ComposeContent

  /// The row's height, or `nil` for the content's.
  let fixedHeight: CGFloat?

  /// Whether the row shows a checkmark.
  let isChecked: Bool

  /// The name of the row for VoiceOver.
  let accessibilityLabel: String?

  /// The block to call when the row is tapped, or `nil` for a row that doesn't take taps.
  let action: (() -> Void)?

  /// Initialize a row with texts.
  ///
  /// - Parameters:
  ///   - id: The row's id, which must be unique in the list.
  ///   - icon: The icon before the title. An icon higher than the row is scaled down.
  ///   - title: The title.
  ///   - subtitle: The text under the title.
  ///   - detail: The text at the end of the row, before the accessory.
  ///   - accessory: The mark at the end of the row.
  ///   - highlight: The highlight. The default value is `nil`, for the list's `rowHighlight`.
  ///   - action: The block to call when the row is tapped. The default value is `nil`, for a row that doesn't take taps.
  public init(id: String,
              icon: Image? = nil,
              title: String,
              subtitle: String? = nil,
              detail: String? = nil,
              accessory: Accessory = .none,
              highlight: ListRowHighlight? = nil,
              action: (() -> Void)? = nil)
  {
    // an empty text takes no space
    let subtitle = subtitle.flatMap { $0.isEmpty ? nil : $0 }
    let detail = detail.flatMap { $0.isEmpty ? nil : $0 }
    let label = ListRowLabel(icon: icon, title: title, subtitle: subtitle, detail: detail, accessory: accessory)

    self.id = id
    self.highlight = highlight
    self.content = { label.makeNode(highlightedColor: $0?.textColor) }
    self.reuseId = Constants.reuseIdPrefix
    self.fixedHeight = ListStyle.rowHeight
    self.isChecked = accessory == .checkmark
    self.accessibilityLabel = [title.isEmpty ? nil : title, subtitle, detail].compactMap { $0 }.joined(separator: ", ")
    self.action = action
  }

  /// Initialize a row with custom content.
  ///
  /// The content fills the row's width and sets the row's height, which is at least a standard row's. The height is
  /// measured without the highlight, once for each new row, so make a new row to change it.
  ///
  /// For a long list, set a ``reuseId(_:)`` on its rows.
  ///
  /// ```swift
  /// ListRow(
  ///   id: "volume",
  ///   accessibilityLabel: "Volume",
  ///   content: { isHighlighted in
  ///     VolumeNode(color: isHighlighted ? .white : .black)
  ///   },
  ///   action: {
  ///     ...
  ///   }
  /// )
  /// ```
  ///
  /// - Parameters:
  ///   - id: The row's id, which must be unique in the list.
  ///   - accessibilityLabel: The name of the row for VoiceOver. It's used only for a row with an action, which is a button.
  ///   - highlight: The highlight. The default value is `nil`, for the list's `rowHighlight`.
  ///   - content: The content. The block is given whether the row is highlighted.
  ///   - action: The block to call when the row is tapped. The default value is `nil`, for a row that doesn't take taps.
  public init(id: String,
              accessibilityLabel: String? = nil,
              highlight: ListRowHighlight? = nil,
              @ComposeContentBuilder content: @escaping (_ isHighlighted: Bool) -> ComposeContent,
              action: (() -> Void)? = nil)
  {
    self.id = id
    self.highlight = highlight
    self.content = { content($0 != nil) }
    self.fixedHeight = nil
    self.isChecked = false
    self.accessibilityLabel = accessibilityLabel
    self.action = action
  }

  /// Sets an id for rows that show the same kind of content, so that they reuse each other's views as the list scrolls.
  ///
  /// Set it on the rows of a long list that have an action. A row with texts already has an id.
  ///
  /// The content must set all that its views show on each update, as `LabelNode`, `ColorNode` and `ViewNode(update:)` do.
  /// Give each `ViewNode` and `ButtonNode` in it a reuse id too, so that their views are also reused. Don't set an id for
  /// content with a view that the app keeps, or with a view that has its own state, such as a text field.
  ///
  /// ```swift
  /// ListRow(
  ///   id: message.id,
  ///   content: { _ in
  ///     MessageNode(message)
  ///   },
  ///   action: {
  ///     ...
  ///   }
  /// )
  /// .reuseId("message")
  /// ```
  ///
  /// - Parameter reuseId: The id, which rows of all lists share.
  /// - Returns: The row with the id.
  public func reuseId(_ reuseId: String) -> ListRow {
    var row = self
    row.reuseId = "\(Constants.reuseIdPrefix).\(reuseId)"
    return row
  }

  /// Sets the transition that the row runs as it's added or removed, instead of the list's `rowTransition`.
  ///
  /// - Parameter transition: The transition.
  /// - Returns: The row with the transition.
  public func transition(_ transition: RenderableTransition) -> ListRow {
    var row = self
    row.transition = transition
    return row
  }

  // MARK: - Constants

  private enum Constants {

    static let reuseIdPrefix = "io.chouti.ui.ListRow"
  }
}
