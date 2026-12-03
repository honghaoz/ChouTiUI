//
//  ContainerPage.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi

/// A page in a container view, such as a presenting view or a navigation view.
@MainActor
final class ContainerPage {

  var item: RouterViewItemType

  /// The view that slides, which has the item's view in it.
  let hostView: PageHostView

  /// The slides of the host view.
  let slides: ViewSlides

  /// Whether the page was dismissed or popped, and still slides out.
  var isLeaving: Bool = false

  /// Initialize a page.
  ///
  /// - Parameters:
  ///   - item: The item that the page shows.
  ///   - cornerRadius: The corner radius of the page.
  init(item: RouterViewItemType, cornerRadius: CGFloat) {
    self.item = item
    let hostView = PageHostView(pageView: item.view, cornerRadius: cornerRadius)
    self.hostView = hostView
    self.slides = ViewSlides(view: hostView)
  }
}
