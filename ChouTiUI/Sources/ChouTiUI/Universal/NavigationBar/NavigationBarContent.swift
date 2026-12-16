//
//  NavigationBarContent.swift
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

import ChouTi

/// What a navigation bar shows for a page.
public struct NavigationBarContent {

  /// The title.
  public var title: String

  /// The view in the center of the bar instead of the title, or `nil` to show the title.
  public var titleView: NavigationBarTitleView?

  /// The buttons on the left side. A pushed page with none gets a back button.
  public var leadingItems: [BarButtonItem]

  /// The buttons on the right side.
  public var trailingItems: [BarButtonItem]

  /// Whether the bar has a shadow below it.
  ///
  /// Turn it off to draw the shadow in the page instead, with `BarShadowNode` or `BarShadowLayer` at the bar's frame
  /// over the page's top, so that the page's content can go over the shadow.
  public var hasShadow: Bool

  /// Initialize the content.
  ///
  /// - Parameters:
  ///   - title: The title.
  ///   - titleView: The view in the center of the bar instead of the title.
  ///   - leadingItems: The buttons on the left side.
  ///   - trailingItems: The buttons on the right side.
  ///   - hasShadow: Whether the bar has a shadow below it.
  public init(title: String = "",
              titleView: NavigationBarTitleView? = nil,
              leadingItems: [BarButtonItem] = [],
              trailingItems: [BarButtonItem] = [],
              hasShadow: Bool = true)
  {
    self.title = title
    self.titleView = titleView
    self.leadingItems = leadingItems
    self.trailingItems = trailingItems
    self.hasShadow = hasShadow
  }
}
