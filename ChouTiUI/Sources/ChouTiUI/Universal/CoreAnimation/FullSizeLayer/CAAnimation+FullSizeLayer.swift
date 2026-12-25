//
//  CAAnimation+FullSizeLayer.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/23/26.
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

extension CAAnimation {

  /// Returns copies of a layer's animation that keep another layer at the layer's bounds while they animate.
  ///
  /// The copies have the animation's timing, but not its delegate, which only expects calls for the original animation.
  ///
  /// - Parameters:
  ///   - bounds: The bounds of the animated layer.
  ///   - anchorPoint: The anchor point of the layer to add the copies to.
  /// - Returns: The copies, empty if the animation doesn't animate the bounds.
  func fullSizeCopies(bounds: CGRect, anchorPoint: CGPoint) -> [CAAnimation] {
    if let group = self as? CAAnimationGroup {
      let animations = (group.animations ?? []).flatMap { $0.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint) }
      guard !animations.isEmpty, let copy = group.copy() as? CAAnimationGroup else {
        return []
      }
      copy.delegate = nil
      copy.animations = animations
      return [copy]
    }

    guard let animation = self as? CAPropertyAnimation else {
      return []
    }

    // the layer's position is `bounds.origin + anchorPoint * bounds.size`. an animation of one of the two moves the
    // position from where the other one puts it
    let sizeOffset = CGPoint(x: anchorPoint.x * bounds.size.width, y: anchorPoint.y * bounds.size.height)

    switch animation.keyPath {
    case "bounds":
      return [
        animation.copy(keyPath: "position") { (value: CGRect, _) in
          CGPoint(
            x: value.origin.x + anchorPoint.x * value.size.width,
            y: value.origin.y + anchorPoint.y * value.size.height
          )
        },
        animation.copy(keyPath: "bounds.size") { (value: CGRect, _) in value.size },
      ]
    case "bounds.size":
      return [
        animation.copy(keyPath: "position") { (value: CGSize, isOffset) in
          CGPoint(
            x: (isOffset ? 0 : bounds.origin.x) + anchorPoint.x * value.width,
            y: (isOffset ? 0 : bounds.origin.y) + anchorPoint.y * value.height
          )
        },
        animation.copy(keyPath: "bounds.size") { (value: CGSize, _) in value },
      ]
    case "bounds.size.width":
      return [
        animation.copy(keyPath: "position.x") { (value: CGFloat, isOffset) in
          (isOffset ? 0 : bounds.origin.x) + anchorPoint.x * value
        },
        animation.copy(keyPath: "bounds.size.width") { (value: CGFloat, _) in value },
      ]
    case "bounds.size.height":
      return [
        animation.copy(keyPath: "position.y") { (value: CGFloat, isOffset) in
          (isOffset ? 0 : bounds.origin.y) + anchorPoint.y * value
        },
        animation.copy(keyPath: "bounds.size.height") { (value: CGFloat, _) in value },
      ]
    case "bounds.origin":
      return [
        animation.copy(keyPath: "position") { (value: CGPoint, isOffset) in
          CGPoint(x: value.x + (isOffset ? 0 : sizeOffset.x), y: value.y + (isOffset ? 0 : sizeOffset.y))
        },
      ]
    case "bounds.origin.x":
      return [
        animation.copy(keyPath: "position.x") { (value: CGFloat, isOffset) in value + (isOffset ? 0 : sizeOffset.x) },
      ]
    case "bounds.origin.y":
      return [
        animation.copy(keyPath: "position.y") { (value: CGFloat, isOffset) in value + (isOffset ? 0 : sizeOffset.y) },
      ]
    default:
      return []
    }
  }
}

private extension CAPropertyAnimation {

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
