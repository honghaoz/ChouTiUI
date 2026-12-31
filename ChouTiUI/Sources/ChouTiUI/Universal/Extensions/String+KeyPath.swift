//
//  String+KeyPath.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/30/26.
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

extension String {

  /// The first part of a key path, such as `transform` of `transform.scale`.
  var rootKeyPath: String {
    String(prefix { $0 != "." })
  }

  /// Whether a key path is a part of another one, such as `transform.scale` of `transform`.
  ///
  /// - Parameter keyPath: The other key path.
  /// - Returns: `true` if it's a part of the other one, `false` if they're the same.
  func isSubKeyPath(of keyPath: String) -> Bool {
    hasPrefix(keyPath + ".")
  }

  /// Whether a key path is the same as another one, a part of it, or the whole that it's a part of, so that a change of
  /// one changes the other.
  ///
  /// - Parameter keyPath: The other key path.
  /// - Returns: `true` if they overlap.
  func overlapsKeyPath(_ keyPath: String) -> Bool {
    self == keyPath || isSubKeyPath(of: keyPath) || keyPath.isSubKeyPath(of: self)
  }
}
