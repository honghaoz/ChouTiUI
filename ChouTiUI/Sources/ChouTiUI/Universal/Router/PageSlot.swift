//
//  PageSlot.swift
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

/// The place of a page in a container view, such as a presenting view or a navigation view, with the view that
/// slides it.
@MainActor
final class PageSlot {

  var page: RouterPageType

  /// The view that slides, which has the page in it.
  let hostView: PageHostView

  /// The slides of the host view.
  let slides: ViewSlides

  /// Whether the page was dismissed or popped, and still slides out.
  var isLeaving: Bool = false

  /// Observes the page's bar content, for the shadow of the bar over the page.
  var barShadowObservation: BindingObservation?

  /// Initialize a slot.
  ///
  /// - Parameters:
  ///   - page: The page that the slot shows.
  ///   - cornerRadius: The corner radius of the slot.
  init(page: RouterPageType, cornerRadius: CGFloat) {
    self.page = page
    let hostView = PageHostView(pageView: page, cornerRadius: cornerRadius)
    self.hostView = hostView
    self.slides = ViewSlides(view: hostView)
  }
}
