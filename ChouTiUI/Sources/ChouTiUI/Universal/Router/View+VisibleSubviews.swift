//
//  View+VisibleSubviews.swift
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

extension View {

  /// Adds the subviews that can be seen, and removes the others.
  ///
  /// A subview that comes back goes right above the one below it.
  ///
  /// - Parameters:
  ///   - views: The views to manage. Other subviews aren't touched.
  ///   - visibleViews: The views that can be seen, from the bottom to the top.
  ///   - willAdd: The block to call with each view before it is added.
  func updateSubviews(of views: [View], visible visibleViews: [View], willAdd: (View) -> Void) {
    for view in views where view.superview === self && !visibleViews.contains(view) {
      view.removeFromSuperview()
    }

    var viewBelow: View?
    for view in visibleViews {
      if view.superview !== self {
        willAdd(view)
        #if canImport(AppKit)
        addSubview(view, positioned: viewBelow == nil ? .below : .above, relativeTo: viewBelow)
        #endif
        #if canImport(UIKit)
        if let viewBelow {
          insertSubview(view, aboveSubview: viewBelow)
        } else {
          insertSubview(view, at: 0)
        }
        #endif
      }
      viewBelow = view
    }
  }
}
