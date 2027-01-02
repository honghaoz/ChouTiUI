//
//  AnimationTimeline+PropertyChange.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/25/23.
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

import CoreGraphics

@_spi(Private) import ComposeUI

extension AnimationTimeline {

  /// A change of one property of a layer.
  struct PropertyChange {

    /// The key path of the property.
    let keyPath: String

    /// The value to start from. `nil` to start from the current one.
    let from: Any?

    /// The value to end at, or the offset to add.
    let to: Any

    /// Whether the change adds an offset, instead of ending at a value.
    let isOffset: Bool

    /// Whether the change adds to the property's other animations. Otherwise, it replaces them.
    let isAdditive: Bool

    init(keyPath: String, from: Any? = nil, to: Any, isOffset: Bool = false, isAdditive: Bool = true) {
      self.keyPath = keyPath
      self.from = from
      self.to = to
      self.isOffset = isOffset
      // colors, paths and transforms can't add up, and Core Animation makes the size of a rect positive before it adds it
      self.isAdditive = isAdditive && AdditiveValue(to) != nil && !(to is CGRect)
    }

    /// Limits whether the change adds to the property's other animations.
    ///
    /// - Parameter isAdditive: Whether it does.
    /// - Returns: A new change.
    func additive(_ isAdditive: Bool) -> PropertyChange {
      PropertyChange(keyPath: keyPath, from: from, to: to, isOffset: isOffset, isAdditive: self.isAdditive && isAdditive)
    }
  }
}
