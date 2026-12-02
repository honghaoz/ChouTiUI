//
//  RouterViewFactory.swift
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

import Foundation

/// A factory that makes the container views a router shows its pages in.
@MainActor
public protocol RouterViewFactory {

  /// Makes a presenting view that shows the given item until it presents another one.
  ///
  /// The root item's view has no superview when this is called, so the presenting view can add it right away, anywhere
  /// inside itself. The router takes it back when it dismisses the presenting view.
  ///
  /// - Parameter rootItem: The item the presenting view starts with, such as the router's root view.
  /// - Returns: A presenting view, which passes the appearance events it gets to its top item.
  func makePresentingView(rootItem: RouterViewItemType) -> PresentingViewType

  /// Makes a navigation view whose stack starts with the given page.
  ///
  /// - Parameter rootItem: The root page.
  /// - Returns: A navigation view.
  func makeNavigationView(rootItem: NavigationViewItemType) -> NavigationViewType
}
