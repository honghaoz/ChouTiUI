//
//  NavigationPageType.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/1/26.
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

/// A page that a navigation view can push.
///
/// A page sets the content of the navigation bar with `navigationTitle`, `navigationLeadingBarButtonItems` and the
/// other properties, which all write to `navigationBarContent`. A page that sets none shows an empty bar, with a back
/// button if it's pushed.
public protocol NavigationPageType: RouterPageType {

  /// The id of the page.
  ///
  /// `NavigationView` doesn't use it, it tells pages apart by their views. A container view of an app can use it.
  ///
  /// The default value is a unique MachTimeId string, stored on the page.
  var navigationId: String { get }

  /// The content of the navigation bar.
  ///
  /// The bar updates once for all the changes before its next layout.
  ///
  /// By default, the content starts empty and is stored on the page. A page can keep the content itself by
  /// declaring this property, but only in the class that adopts the protocol. If a parent class adopts it and uses the
  /// default, a subclass's own declaration of this property is ignored: the bar and the other properties still use the
  /// parent class's content.
  var navigationBarContent: Binding<NavigationBarContent> { get }
}

private enum AssociateKey {

  static let navigationPageId = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  static let navigationBarContent = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  static let navigationCanSwipeBack = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
}

public extension NavigationPageType {

  var navigationId: String {
    if let existing = (getAssociatedObject(for: AssociateKey.navigationPageId) as? String) {
      return existing
    } else {
      let newValue: String = .machTimeId()
      setAssociatedObject(newValue, for: AssociateKey.navigationPageId)
      return newValue
    }
  }

  var navigationBarContent: Binding<NavigationBarContent> {
    if let existing = getAssociatedObject(for: AssociateKey.navigationBarContent) as? Binding<NavigationBarContent> {
      return existing
    } else {
      let newValue = Binding(wrappedValue: NavigationBarContent())
      setAssociatedObject(newValue, for: AssociateKey.navigationBarContent)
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
  var navigationLeadingBarButtonItems: [BarButtonItem] {
    get { navigationBarContent.value.leadingItems }
    set { navigationBarContent.value.leadingItems = newValue }
  }

  /// The buttons on the right side of the navigation bar.
  var navigationTrailingBarButtonItems: [BarButtonItem] {
    get { navigationBarContent.value.trailingItems }
    set { navigationBarContent.value.trailingItems = newValue }
  }

  /// Whether the navigation bar has a shadow below it.
  ///
  /// Turn it off to draw the shadow in the page instead, with `BarShadowNode` or `BarShadowLayer` at the bar's frame
  /// over the page's top, so that the page's content can go over the shadow.
  var navigationBarHasShadow: Bool {
    get { navigationBarContent.value.hasShadow }
    set { navigationBarContent.value.hasShadow = newValue }
  }

  /// Whether the user can swipe back from the page, on iOS. A root page can't, whatever this is.
  ///
  /// The navigation view reads it when a swipe starts. The default value is `true`.
  var navigationCanSwipeBack: Bool {
    get { getAssociatedObject(for: AssociateKey.navigationCanSwipeBack) as? Bool ?? true }
    set { setAssociatedObject(newValue, for: AssociateKey.navigationCanSwipeBack) }
  }
}
