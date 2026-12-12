//
//  NSSlider+Action.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 7/27/25.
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

extension NSSlider {

  private static let actionHandlerKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)

  private var actionHandler: ((Double) -> Void)? {
    get {
      return objc_getAssociatedObject(self, NSSlider.actionHandlerKey) as? ((Double) -> Void)
    }
    set {
      objc_setAssociatedObject(self, NSSlider.actionHandlerKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
  }

  func addAction(_ handler: @escaping (Double) -> Void) {
    self.target = self
    self.action = #selector(self.handleAction)
    self.actionHandler = handler
  }

  @objc private func handleAction() {
    self.actionHandler?(self.doubleValue)
  }
}
