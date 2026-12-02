//
//  NavigationViewItemType.swift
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
public protocol NavigationViewItemType: RouterViewItemType {

  /// The id that tells this page apart from the other pages in a navigation view.
  ///
  /// A navigation view matches pages by id when pushes and pops overlap. For example, pushing a page again while it
  /// still animates out takes it back only if it keeps its id.
  ///
  /// The default value is a unique MachTimeId string, stored on the item's view.
  var navigationId: String { get }
}

private enum AssociateKey {

  static var navigationItemId: UInt8 = 0
}

public extension NavigationViewItemType {

  var navigationId: String {
    if let existing = (view.getAssociatedObject(for: &AssociateKey.navigationItemId) as? String) {
      return existing
    } else {
      let newValue: String = .machTimeId()
      view.setAssociatedObject(newValue, for: &AssociateKey.navigationItemId)
      return newValue
    }
  }
}
