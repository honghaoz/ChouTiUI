//
//  NavigationBarTitleView.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/5/26.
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

import ComposeUI

/// A view in the center of a navigation bar instead of the title, such as a segmented control.
///
/// The page's title still names the page in the back button of the next page. The bar's buttons ignore a press that
/// ends after their page starts leaving, but the view's content doesn't: a press on it that begins before then can
/// still end in an action.
public struct NavigationBarTitleView {

  /// The widths that a title view can take.
  public struct Widths: Equatable {

    /// The width that leaves space for a back button with the previous page's title.
    public let preferred: CGFloat

    /// The width that leaves space for a short back button. It's the most a title view can take.
    public let max: CGFloat

    /// Initialize the widths.
    ///
    /// - Parameters:
    ///   - preferred: The width that leaves space for a back button with the previous page's title.
    ///   - max: The width that leaves space for a short back button.
    public init(preferred: CGFloat, max: CGFloat) {
      self.preferred = preferred
      self.max = max
    }
  }

  /// Returns the view's width for the widths that it can take.
  let width: (Widths) -> CGFloat

  /// The view's content, in a space as wide as the view and as high as the bar below the window's title bar. Smaller
  /// content is in the center, and larger content isn't supported.
  let content: () -> ComposeContent

  /// Initialize a title view.
  ///
  /// - Parameters:
  ///   - width: Returns the view's width for the widths that it can take, at most `max`. A width over `preferred` makes
  ///     the back button short. The default takes the preferred width.
  ///   - content: The view's content, in a space as wide as the view and as high as the bar below the window's title bar.
  ///     Smaller content is in the center, and larger content isn't supported.
  public init(width: @escaping (Widths) -> CGFloat = { $0.preferred },
              @ComposeContentBuilder content: @escaping () -> ComposeContent)
  {
    self.width = width
    self.content = content
  }
}
