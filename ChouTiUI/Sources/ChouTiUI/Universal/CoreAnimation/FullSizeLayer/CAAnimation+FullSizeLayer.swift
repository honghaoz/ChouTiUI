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
  ///   - expansion: How far the layer to add the copies to extends past each edge of the bounds.
  /// - Returns: The copies, empty if the animation doesn't animate the bounds.
  func fullSizeCopies(bounds: CGRect, anchorPoint: CGPoint, expansion: CGFloat = 0) -> [CAAnimation] {
    if let group = self as? CAAnimationGroup {
      return group.copies { $0.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint, expansion: expansion) }
    }

    guard let animation = self as? CAPropertyAnimation else {
      return []
    }

    // the layer's frame is the bounds with the expansion around it. an animation of the bounds' origin or size moves the
    // layer's position from where the other one puts it, and an offset, as in an additive animation, leaves out both
    func position(origin: CGPoint, size: CGSize) -> CGPoint {
      CGPoint(
        x: origin.x - expansion + anchorPoint.x * (size.width + 2 * expansion),
        y: origin.y - expansion + anchorPoint.y * (size.height + 2 * expansion)
      )
    }
    func positionOffset(origin: CGPoint, size: CGSize) -> CGPoint {
      CGPoint(x: origin.x + anchorPoint.x * size.width, y: origin.y + anchorPoint.y * size.height)
    }
    func length(_ length: CGFloat, isOffset: Bool) -> CGFloat {
      isOffset ? length : length + 2 * expansion
    }
    func size(_ size: CGSize, isOffset: Bool) -> CGSize {
      CGSize(width: length(size.width, isOffset: isOffset), height: length(size.height, isOffset: isOffset))
    }

    switch animation.keyPath {
    case "bounds":
      return [
        animation.copy(keyPath: "position") { (value: CGRect, isOffset) in
          isOffset ? positionOffset(origin: value.origin, size: value.size) : position(origin: value.origin, size: value.size)
        },
        animation.copy(keyPath: "bounds.size") { (value: CGRect, isOffset) in size(value.size, isOffset: isOffset) },
      ]
    case "bounds.size":
      return [
        animation.copy(keyPath: "position") { (value: CGSize, isOffset) in
          isOffset ? positionOffset(origin: .zero, size: value) : position(origin: bounds.origin, size: value)
        },
        animation.copy(keyPath: "bounds.size") { (value: CGSize, isOffset) in size(value, isOffset: isOffset) },
      ]
    case "bounds.size.width":
      return [
        animation.copy(keyPath: "position.x") { (value: CGFloat, isOffset) in
          let size = CGSize(width: value, height: 0)
          return (isOffset ? positionOffset(origin: .zero, size: size) : position(origin: bounds.origin, size: size)).x
        },
        animation.copy(keyPath: "bounds.size.width") { (value: CGFloat, isOffset) in length(value, isOffset: isOffset) },
      ]
    case "bounds.size.height":
      return [
        animation.copy(keyPath: "position.y") { (value: CGFloat, isOffset) in
          let size = CGSize(width: 0, height: value)
          return (isOffset ? positionOffset(origin: .zero, size: size) : position(origin: bounds.origin, size: size)).y
        },
        animation.copy(keyPath: "bounds.size.height") { (value: CGFloat, isOffset) in length(value, isOffset: isOffset) },
      ]
    case "bounds.origin":
      return [
        animation.copy(keyPath: "position") { (value: CGPoint, isOffset) in
          isOffset ? value : position(origin: value, size: bounds.size)
        },
      ]
    case "bounds.origin.x":
      return [
        animation.copy(keyPath: "position.x") { (value: CGFloat, isOffset) in
          isOffset ? value : position(origin: CGPoint(x: value, y: 0), size: bounds.size).x
        },
      ]
    case "bounds.origin.y":
      return [
        animation.copy(keyPath: "position.y") { (value: CGFloat, isOffset) in
          isOffset ? value : position(origin: CGPoint(x: 0, y: value), size: bounds.size).y
        },
      ]
    default:
      return []
    }
  }
}

extension CAAnimation {

  /// Returns copies of a layer's animation that keep another layer's corners like the layer's while they animate.
  ///
  /// The copies have the animation's timing, but not its delegate, which only expects calls for the original animation.
  ///
  /// - Parameter expansion: How far the layer to add the copies to extends past each edge of the bounds. Its corner
  ///   radius is larger by as much.
  /// - Returns: The copies, empty if the animation doesn't animate the corners.
  func cornerCopies(expansion: CGFloat = 0) -> [CAAnimation] {
    if let group = self as? CAAnimationGroup {
      return group.copies { $0.cornerCopies(expansion: expansion) }
    }

    guard let animation = self as? CAPropertyAnimation, let keyPath = animation.keyPath, Constants.cornerKeyPaths.contains(keyPath) else {
      return []
    }
    if keyPath == Constants.cornerRadiusKeyPath {
      return [
        animation.copy(keyPath: keyPath) { (value: CGFloat, isOffset) in
          isOffset ? value : max(0, value + expansion)
        },
      ]
    }
    guard let copy = animation.copy() as? CAAnimation else {
      return []
    }
    copy.delegate = nil
    return [copy]
  }
}

private extension CAAnimationGroup {

  /// Returns a copy of the group with copies of its animations, without the delegate.
  ///
  /// - Parameter makeCopies: Returns the copies of an animation in the group.
  /// - Returns: The copy, empty if there are no copies of its animations.
  func copies(_ makeCopies: (CAAnimation) -> [CAAnimation]) -> [CAAnimation] {
    let animations = (animations ?? []).flatMap(makeCopies)
    guard !animations.isEmpty, let copy = self.copy() as? CAAnimationGroup else {
      return []
    }
    copy.delegate = nil
    copy.animations = animations
    return [copy]
  }
}

// MARK: - Constants

private enum Constants {
  static let cornerRadiusKeyPath = "cornerRadius"
  static let cornerKeyPaths = [cornerRadiusKeyPath, "cornerCurve", "maskedCorners"]
}
