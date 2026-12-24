//
//  ListRowHighlight.swift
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

/// What a row in a `ListView` shows behind its content while it's highlighted.
///
/// ```swift
/// listView.rowHighlight = .color(.hex("#E5E5EA"))
/// ```
public struct ListRowHighlight {

  /// The color of a standard row's texts and mark while the row is highlighted, or `nil` to keep their colors.
  let textColor: Color?

  /// The block that makes the content behind the row.
  let content: () -> ComposeContent

  /// Initialize a highlight with custom content.
  ///
  /// - Parameter content: The content behind the row, which covers the row and its separator.
  public init(@ComposeContentBuilder content: @escaping () -> ComposeContent) {
    self.init(textColor: nil, content: content)
  }

  /// Initialize a highlight.
  ///
  /// - Parameters:
  ///   - textColor: The color of a standard row's texts and mark, or `nil` to keep their colors.
  ///   - content: The content behind the row.
  private init(textColor: Color?, @ComposeContentBuilder content: @escaping () -> ComposeContent) {
    self.textColor = textColor
    self.content = content
  }

  /// A blue gradient with white texts.
  public static let blue: ListRowHighlight = .color(
    LinearGradientColor(Color.hex("#058CF5"), Color.hex("#015DE6")),
    textColor: .white
  )

  /// No highlight.
  public static let off = ListRowHighlight {}

  /// A highlight with a color.
  ///
  /// - Parameters:
  ///   - color: The color behind the row.
  ///   - textColor: The color of a standard row's texts and mark. The default value is `nil`, which keeps their colors.
  /// - Returns: The highlight.
  public static func color(_ color: Color, textColor: Color? = nil) -> ListRowHighlight {
    ListRowHighlight(textColor: textColor) { ColorNode(color) }
  }

  /// A highlight with a gradient.
  ///
  /// - Parameters:
  ///   - gradient: The gradient behind the row.
  ///   - textColor: The color of a standard row's texts and mark. The default value is `nil`, which keeps their colors.
  /// - Returns: The highlight.
  public static func color(_ gradient: GradientColorType, textColor: Color? = nil) -> ListRowHighlight {
    ListRowHighlight(textColor: textColor) { UnifiedColorNode(gradient) }
  }
}
