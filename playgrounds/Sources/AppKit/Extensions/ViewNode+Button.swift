//
//  ViewNode+Button.swift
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

import AppKit

import ChouTi
import ComposeUI

extension ViewNode where T == NSButton {

  /// Makes a fixed-size button node that fits its title. `configure` sets up the made button and must not change its size.
  static func button(_ title: String, configure: @escaping (NSButton) -> Void) -> ViewNode<NSButton> {
    let measuredSize = Box<CGSize?>(nil)
    return ViewNode(
      make: { _ in
        let button = makeButton(title: title)
        configure(button)
        return button
      },
      intrinsicSize: { _ in
        if let size = measuredSize.value {
          return size
        }
        let size = makeButton(title: title).frame.size
        measuredSize.value = size
        return size
      }
    )
    .fixedSize()
  }

  private static func makeButton(title: String) -> NSButton {
    let button = NSButton(title: title, target: nil, action: nil)
    button.wantsLayer = true
    button.sizeToFit()
    return button
  }
}
