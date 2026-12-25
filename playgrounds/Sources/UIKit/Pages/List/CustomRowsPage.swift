//
//  CustomRowsPage.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

#if !os(tvOS)

import UIKit

import ComposeUI

import ChouTiUI

/// Rows made with the `content` closure, each kind with its own height and highlight.
final class CustomRowsPage: ListPage {

  init(router: Router) {
    super.init(title: "Custom Rows", router: router)

    listView.rows = [
      messageRow("Anna", time: "9:41 AM", text: "Are we still on for lunch? The place on the corner has a table free at noon.", color: .systemTeal),
      messageRow("Ben", time: "Yesterday", text: "The photos from the hike are up. The one at the lake is my favorite.", color: .systemOrange),
      albumRow("Morning Light", artist: "The Harbors", colors: [.hex("#F2B65A"), .hex("#D9663D")]),
      albumRow("Northern Roads", artist: "Field Notes", colors: [.hex("#6FB7A8"), .hex("#2C6E7A")]),
      storageRow(),
      placeRow(),
      stripesRow(),
    ]
  }

  /// Makes a row that opens a page with its title.
  ///
  /// - Parameters:
  ///   - title: The title.
  ///   - details: The other texts in the row, which VoiceOver reads after the title.
  ///   - highlight: The highlight, or `nil` for the list's own.
  ///   - content: The content. The block is given whether the row is highlighted.
  /// - Returns: The row.
  private func row(_ title: String,
                   details: [String],
                   highlight: ListRowHighlight? = nil,
                   @ComposeContentBuilder content: @escaping (Bool) -> ComposeContent) -> ListRow
  {
    ListRow(
      id: title,
      accessibilityLabel: ([title] + details).joined(separator: ", "),
      highlight: highlight,
      content: content,
      action: { [weak self] in self?.pushDetail(title) }
    )
  }

  // MARK: - Rows

  /// A round picture and two lines of text, with a gray highlight.
  private func messageRow(_ name: String, time: String, text: String, color: UIColor) -> ListRow {
    row(name, details: [time, text], highlight: .color(.hex("#E5E5EA"))) { _ in
      HStack(alignment: .top, spacing: 12) {
        ZStack {
          ColorNode(color).cornerRadius(22, cornerCurve: .circular)
          LabelNode(String(name.prefix(1))).font(.boldSystemFont(ofSize: 20)).textColor(.white)
        }
        .frame(44)

        VStack(spacing: 3) {
          HStack {
            leftLabel(name, font: .boldSystemFont(ofSize: 16), color: .black)
            LabelNode(time).font(.systemFont(ofSize: 13)).textColor(.gray)
          }
          leftLabel(text, font: .systemFont(ofSize: 14), color: .darkGray, numberOfLines: 2)
        }
      }
      .padding(12)
    }
  }

  /// A cover and two texts, with the list's own blue highlight.
  private func albumRow(_ title: String, artist: String, colors: [UIColor]) -> ListRow {
    row(title, details: [artist]) { isHighlighted in
      HStack(spacing: 12) {
        UnifiedColorNode(LinearGradientColor(colors[0], colors[1]))
          .cornerRadius(4)
          .masksToBounds()
          .frame(52)

        VStack(spacing: 2) {
          leftLabel(title, font: .systemFont(ofSize: 17), color: isHighlighted ? .white : .black)
          leftLabel(artist, font: .systemFont(ofSize: 14), color: isHighlighted ? .white : .gray)
        }
      }
      .padding(horizontal: 12, vertical: 8)
    }
  }

  /// A bar that shows how full the storage is, with a light blue highlight.
  private func storageRow() -> ListRow {
    let usage = "82 of 128 GB"
    return row("Storage", details: [usage], highlight: .color(.hex("#DCE9F7"))) { _ in
      VStack(spacing: 8) {
        HStack {
          leftLabel("Storage", font: .boldSystemFont(ofSize: 16), color: .black)
          LabelNode(usage).font(.systemFont(ofSize: 14)).textColor(.gray)
        }
        HStack(spacing: 1) {
          ColorNode(.hex("#3B7DC4")).frame(width: 150, height: 10)
          ColorNode(.hex("#E0A03C")).frame(width: 60, height: 10)
          ColorNode(UIColor(white: 0.86, alpha: 1)).frame(width: .flexible, height: 10)
        }
        .cornerRadius(3)
      }
      .padding(horizontal: 12, vertical: 14)
    }
  }

  /// A tall picture with a caption, which darkens above the picture instead of showing a highlight behind it.
  private func placeRow() -> ListRow {
    let length = "5.2 km · 1 h 20 min"
    return row("Lake Path", details: [length], highlight: .off) { isHighlighted in
      ZStack(alignment: .bottomLeft) {
        UnifiedColorNode(LinearGradientColor(.hex("#A9CFE0"), .hex("#4E8265")))
        VStack(spacing: 2) {
          leftLabel("Lake Path", font: .boldSystemFont(ofSize: 20), color: .white)
          leftLabel(length, font: .systemFont(ofSize: 14), color: .white)
        }
        .padding(12)
        if isHighlighted {
          ColorNode(UIColor(white: 0, alpha: 0.25))
            .transition(.opacity(timing: .easeInEaseOut(duration: 0.3), options: .remove))
        }
      }
      .frame(width: .flexible, height: 130)
    }
  }

  /// Two texts, with stripes as the highlight.
  private func stripesRow() -> ListRow {
    let offer = "Up to 30% off"
    return row("Weekend Sale", details: [offer], highlight: ListRowHighlight { StripesNode() }) { isHighlighted in
      VStack(spacing: 2) {
        leftLabel("Weekend Sale", font: .systemFont(ofSize: 17, weight: .semibold), color: isHighlighted ? .white : .black)
        leftLabel(offer, font: .systemFont(ofSize: 14), color: isHighlighted ? .white : .gray)
      }
      .padding(horizontal: 12, vertical: 12)
    }
  }
}

// MARK: - Parts

/// Slanted stripes in two oranges.
@ComposeContentBuilder
private func StripesNode() -> ComposeContent {
  ColorNode(.hex("#E8762C"))
  LayerNode<CAShapeLayer>(update: { layer, context in
    let size = context.newFrame.size
    let path = CGMutablePath()
    for x in stride(from: -size.height, to: size.width, by: 24) {
      path.addLines(between: [CGPoint(x: x, y: size.height), CGPoint(x: x + size.height, y: 0), CGPoint(x: x + size.height + 12, y: 0), CGPoint(x: x + 12, y: size.height)])
      path.closeSubpath()
    }
    layer.path = path
    layer.fillColor = UIColor.hex("#DB6420").cgColor
    layer.masksToBounds = true
  })
}

/// A text at the left that takes the width that the row leaves.
private func leftLabel(_ text: String, font: UIFont, color: UIColor, numberOfLines: Int = 1) -> some ComposeNode {
  LabelNode(text)
    .font(font)
    .textColor(color)
    .textAlignment(.left)
    .numberOfLines(numberOfLines)
    .fixedSize(width: false, height: true)
}

#endif
