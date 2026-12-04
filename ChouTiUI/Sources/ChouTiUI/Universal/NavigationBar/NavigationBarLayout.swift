//
//  NavigationBarLayout.swift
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

import CoreGraphics

/// Where a navigation bar shows its title, and which back button it shows.
struct NavigationBarLayout: Equatable {

  /// Where the title is.
  enum TitlePlacement: Equatable {

    /// In the center of the bar.
    case center

    /// Right after the buttons on the left side.
    case afterLeading

    /// Right before the buttons on the right side.
    case beforeTrailing
  }

  let titlePlacement: TitlePlacement

  /// The title's width, which can be smaller than the title needs.
  let titleWidth: CGFloat

  /// Whether the back button says "Back", instead of the previous page's title.
  let usesShortBackTitle: Bool

  /// Initialize a layout.
  ///
  /// The title goes to the center if it fits there. If it doesn't, the back button gets shorter. If that isn't enough,
  /// the title moves next to the buttons of the wider side, and it is truncated at last.
  ///
  /// - Parameters:
  ///   - barWidth: The bar's width.
  ///   - titleWidth: The width that the title needs.
  ///   - leadingWidth: The width that the left side takes.
  ///   - shortLeadingWidth: The width that the left side takes with a short back button.
  ///   - trailingWidth: The width that the right side takes.
  init(barWidth: CGFloat, titleWidth: CGFloat, leadingWidth: CGFloat, shortLeadingWidth: CGFloat, trailingWidth: CGFloat) {
    if titleWidth <= barWidth - max(leadingWidth, trailingWidth) * 2 {
      titlePlacement = .center
      usesShortBackTitle = false
      self.titleWidth = titleWidth
      return
    }

    usesShortBackTitle = true
    if titleWidth <= barWidth - max(shortLeadingWidth, trailingWidth) * 2 {
      titlePlacement = .center
      self.titleWidth = titleWidth
    } else {
      titlePlacement = shortLeadingWidth > trailingWidth ? .afterLeading : .beforeTrailing
      self.titleWidth = max(0, min(titleWidth, barWidth - shortLeadingWidth - trailingWidth))
    }
  }
}
