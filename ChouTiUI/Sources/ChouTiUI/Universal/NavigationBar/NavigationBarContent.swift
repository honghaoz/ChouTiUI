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
  public var leadingItems: [NavigationBarButtonItem]

  /// The buttons on the right side.
  public var trailingItems: [NavigationBarButtonItem]

  /// Whether the bar has a shadow below it.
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
              leadingItems: [NavigationBarButtonItem] = [],
              trailingItems: [NavigationBarButtonItem] = [],
              hasShadow: Bool = true)
  {
    self.title = title
    self.titleView = titleView
    self.leadingItems = leadingItems
    self.trailingItems = trailingItems
    self.hasShadow = hasShadow
  }
}

/// A page that provides the content of the navigation bar.
///
/// A page sets the parts of its content with `navigationTitle`, `navigationLeadingBarButtonItems` and the other
/// properties, which all write to `navigationBarContent`.
public protocol NavigationBarItemType: NavigationViewItemType {

  /// The content of the navigation bar.
  ///
  /// The bar updates once for all the changes before its next layout.
  ///
  /// By default, the content starts empty and is stored on the page's view. A page can keep the content itself by
  /// declaring this property, but only in the class that adopts the protocol. If a parent class adopts it and uses the
  /// default, a subclass's own declaration of this property is ignored: the bar and the other properties still use the
  /// parent class's content.
  var navigationBarContent: Binding<NavigationBarContent> { get }
}

private enum AssociateKey {

  static let navigationBarContent = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
}

public extension NavigationBarItemType {

  var navigationBarContent: Binding<NavigationBarContent> {
    if let existing = view.getAssociatedObject(for: AssociateKey.navigationBarContent) as? Binding<NavigationBarContent> {
      return existing
    } else {
      let newValue = Binding(wrappedValue: NavigationBarContent())
      view.setAssociatedObject(newValue, for: AssociateKey.navigationBarContent)
      return newValue
    }
  }

  /// The title on the navigation bar.
  var navigationTitle: String {
    get { navigationBarContent.value.title }
    set { navigationBarContent.value.title = newValue }
  }

  /// The view in the center of the navigation bar instead of the title, or `nil` to show the title.
  var navigationTitleView: NavigationBarTitleView? {
    get { navigationBarContent.value.titleView }
    set { navigationBarContent.value.titleView = newValue }
  }

  /// The buttons on the left side of the navigation bar. A pushed page with none gets a back button.
  var navigationLeadingBarButtonItems: [NavigationBarButtonItem] {
    get { navigationBarContent.value.leadingItems }
    set { navigationBarContent.value.leadingItems = newValue }
  }

  /// The buttons on the right side of the navigation bar.
  var navigationTrailingBarButtonItems: [NavigationBarButtonItem] {
    get { navigationBarContent.value.trailingItems }
    set { navigationBarContent.value.trailingItems = newValue }
  }

  /// Whether the navigation bar has a shadow below it.
  var navigationBarHasShadow: Bool {
    get { navigationBarContent.value.hasShadow }
    set { navigationBarContent.value.hasShadow = newValue }
  }
}
