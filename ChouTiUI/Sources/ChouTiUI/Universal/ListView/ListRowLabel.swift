//
//  ListRowLabel.swift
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

@_spi(Private) import ComposeUI

/// The texts, the icon and the mark of a standard row.
struct ListRowLabel {

  let icon: Image?
  let title: String
  let subtitle: String?
  let detail: String?
  let accessory: ListRow.Accessory

  /// Makes the node that shows the label, above the space of the separator.
  ///
  /// - Parameter highlightedColor: The color of all texts and the mark, or `nil` for their own colors.
  /// - Returns: The node.
  func makeNode(highlightedColor: Color?) -> some ComposeNode {
    HStack(spacing: Constants.spacing) {
      if let icon {
        makeIcon(icon)
      }

      ListRowTextsNode(
        titles: [
          makeText(title, font: Constants.titleFont, color: highlightedColor ?? .black),
          subtitle.map { makeText($0, font: Constants.subtitleFont, color: highlightedColor ?? Constants.subtitleColor) },
        ].compactMap { $0 },
        detail: detail.map { makeText($0, font: Constants.detailFont, color: highlightedColor ?? Constants.detailColor).textAlignment(.right) },
        spacing: Constants.spacing,
        isChecked: accessory == .checkmark
      )

      switch accessory {
      case .none:
        () // no node, since an empty node would share the width with the title
      case .arrow:
        makeMark(.arrow, color: highlightedColor ?? Constants.arrowColor)
      case .checkmark:
        makeMark(.checkmark, color: highlightedColor ?? Constants.detailColor)
      }
    }
    .padding(horizontal: Constants.horizontalPadding)
    .frame(width: .flexible, height: ListStyle.rowContentHeight)
    .frame(width: .flexible, height: ListStyle.rowHeight, alignment: .top)
  }

  /// Makes a text.
  ///
  /// - Parameters:
  ///   - text: The text.
  ///   - font: The text's font.
  ///   - color: The text's color.
  /// - Returns: The node.
  private func makeText(_ text: String, font: Font, color: Color) -> LabelNode {
    LabelNode(text)
      .font(font)
      .textColor(color)
      .textAlignment(.left)
  }

  /// Makes the icon, scaled down if it's higher than the row.
  ///
  /// - Parameter icon: The icon.
  /// - Returns: The node.
  private func makeIcon(_ icon: Image) -> some ComposeNode {
    let scale = min(1, ListStyle.rowContentHeight / max(icon.size.height, 1))
    return ViewNode<ImageView>(update: { view, _ in
      view.image = icon
    })
    .onResetForReuse { ($0.view as? ImageView)?.image = nil }
    .reuseId(Constants.iconReuseId)
    .frame(width: icon.size.width * scale, height: icon.size.height * scale)
  }

  /// Makes the mark at the end of the row.
  ///
  /// - Parameters:
  ///   - mark: The mark.
  ///   - color: The mark's color.
  /// - Returns: The node.
  private func makeMark(_ mark: ListRowMark, color: Color) -> some ComposeNode {
    LayerNode<CAShapeLayer>(update: { layer, context in
      layer.path = mark.path

      let color = color.cgColor
      guard layer.fillColor != color else {
        return
      }
      if let animationTiming = context.animationTiming {
        // from the color on the screen, since a highlight can end before it shows
        layer.animate(keyPath: Constants.fillColorKey, timing: animationTiming, from: { ($0.presentation() ?? $0).fillColor }, to: { _ in color })
      } else {
        // a press during a fade shows its color at once, as the texts do
        layer.removeAnimation(forKey: Constants.fillColorKey)
        layer.fillColor = color
      }
    })
    .reuseId(Constants.markReuseId)
    .frame(mark.size)
  }

  // MARK: - Constants

  private enum Constants {

    static let horizontalPadding: CGFloat = 10
    static let spacing: CGFloat = 10

    /// Semibold is what `boldSystemFont` gives on iOS. On macOS, it gives a heavier weight.
    static let titleFont: Font = .systemFont(ofSize: 17, weight: .semibold)
    static let subtitleFont: Font = .systemFont(ofSize: 14)
    static let detailFont: Font = .systemFont(ofSize: 17)

    static let subtitleColor = Color(white: 0.5, alpha: 1)
    static let detailColor = Color.hex("#385487")
    static let arrowColor = Color(white: 0.5, alpha: 1)

    static let fillColorKey = "fillColor"

    static let iconReuseId = "io.chouti.ui.ListRow.icon"
    static let markReuseId = "io.chouti.ui.ListRow.mark"
  }
}
