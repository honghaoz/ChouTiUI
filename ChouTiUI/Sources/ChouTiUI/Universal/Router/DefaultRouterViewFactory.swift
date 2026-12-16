//
//  DefaultRouterViewFactory.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/4/26.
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

/// The factory that a router uses when it isn't given one: it makes a `PresentingView`, and a `NavigationView`.
public struct DefaultRouterViewFactory: RouterViewFactory {

  #if canImport(UIKit)
  /// How the user swipes back in the navigation views.
  private nonisolated let navigationSwipeBack: NavigationView.SwipeBack

  /// Initialize a factory.
  ///
  /// - Parameter navigationSwipeBack: How the user swipes back in the navigation views.
  public nonisolated init(navigationSwipeBack: NavigationView.SwipeBack = .edge) {
    self.navigationSwipeBack = navigationSwipeBack
  }
  #else
  /// Initialize a factory.
  public nonisolated init() {}
  #endif

  public func makePresentingView(rootPage: RouterPageType) -> PresentingViewType {
    PresentingView(rootPage: rootPage)
  }

  public func makeNavigationView(rootPage: NavigationPageType) -> NavigationViewType {
    #if canImport(UIKit)
    return NavigationView(rootPage: rootPage, bar: NavigationBar(), swipeBack: navigationSwipeBack)
    #else
    return NavigationView(rootPage: rootPage, bar: NavigationBar())
    #endif
  }
}
