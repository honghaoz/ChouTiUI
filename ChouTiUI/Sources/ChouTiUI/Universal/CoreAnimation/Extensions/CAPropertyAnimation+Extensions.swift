//
//  CAPropertyAnimation+Extensions.swift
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

import QuartzCore

extension CAPropertyAnimation {

  /// Returns a copy of the animation for another key path, without the delegate.
  ///
  /// - Parameters:
  ///   - keyPath: The key path of the copy.
  ///   - transform: Makes a value of the copy from a value of the animation. It's also given whether the value is an
  ///     offset, as in an additive animation, rather than a value of the property.
  /// - Returns: The copy.
  func copy<Value>(keyPath: String, transform: (_ value: Value, _ isOffset: Bool) -> Any) -> CAPropertyAnimation {
    let copy = self.copy() as! CAPropertyAnimation // swiftlint:disable:this force_cast
    copy.delegate = nil
    copy.keyPath = keyPath

    func transformValue(_ value: Any, isOffset: Bool) -> Any? {
      // through an object, since a keyframe can be another kind of number than a `CGFloat`
      ((value as AnyObject) as? Value).map { transform($0, isOffset) }
    }
    if let animation = copy as? CABasicAnimation {
      animation.fromValue = animation.fromValue.flatMap { transformValue($0, isOffset: isAdditive) }
      animation.toValue = animation.toValue.flatMap { transformValue($0, isOffset: isAdditive) }
      animation.byValue = animation.byValue.flatMap { transformValue($0, isOffset: true) }
    } else if let animation = copy as? CAKeyframeAnimation {
      animation.values = animation.values?.compactMap { transformValue($0, isOffset: isAdditive) }
      // a path is of points, which the transform moves by the same offset
      if let path = animation.path, let offset = transformValue(CGPoint.zero, isOffset: isAdditive) as? CGPoint {
        var translation = CGAffineTransform(translationX: offset.x, y: offset.y)
        animation.path = path.copy(using: &translation)
      }
    }
    return copy
  }
}
