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

import QuartzCore

import ChouTi

extension AnimationTimeline {

  /// A change of one property of a layer.
  enum PropertyChange {

    /// Where a geometry change ends.
    enum Target {

      case value(CGVector)
      case offset(CGVector)
    }

    /// A change of the position or the size. An additive one adds to the property's other animations, so overlapping moves
    /// blend. Otherwise, it replaces them.
    case geometry(GeometryProperty, from: CGVector?, to: Target, isAdditive: Bool)

    /// A change of any other property. It replaces the property's other animations, since Core Animation can't add values
    /// such as colors, and clamps opacities after each animation it adds.
    case value(keyPath: String, from: Any?, to: Any)

    /// The key path of the property whose other animations the change replaces, or `nil` when it adds to them.
    var replacedKeyPath: String? {
      switch self {
      case .geometry(let property, _, _, let isAdditive):
        return isAdditive ? nil : property.rawValue
      case .value(let keyPath, _, _):
        return keyPath
      }
    }
  }

  /// A layer property whose animations can add up.
  enum GeometryProperty: String, CaseIterable {

    case position
    case size = "bounds.size"

    /// Reads the property.
    ///
    /// - Parameter layer: The layer.
    /// - Returns: The model value.
    func value(of layer: CALayer) -> CGVector {
      switch self {
      case .position:
        return layer.position.asVector()
      case .size:
        return CGVector(layer.bounds.size)
      }
    }

    /// Converts a vector to the property's type.
    ///
    /// - Parameter vector: The vector.
    /// - Returns: The value for Core Animation.
    func boxed(_ vector: CGVector) -> Any {
      switch self {
      case .position:
        return CGPoint(x: vector.dx, y: vector.dy)
      case .size:
        return CGSize(width: vector.dx, height: vector.dy)
      }
    }

    /// Converts a value of the property's type to a vector.
    ///
    /// - Parameter value: The value from Core Animation.
    /// - Returns: The vector, or `nil` for a value of another type.
    func unboxed(_ value: Any?) -> CGVector? {
      switch self {
      case .position:
        return (value as? CGPoint)?.asVector()
      case .size:
        return (value as? CGSize).map { CGVector($0) }
      }
    }
  }
}

extension CGVector {

  init(_ size: CGSize) {
    self.init(dx: size.width, dy: size.height)
  }

  static func + (lhs: CGVector, rhs: CGVector) -> CGVector {
    CGVector(dx: lhs.dx + rhs.dx, dy: lhs.dy + rhs.dy)
  }

  static func - (lhs: CGVector, rhs: CGVector) -> CGVector {
    CGVector(dx: lhs.dx - rhs.dx, dy: lhs.dy - rhs.dy)
  }

  static func += (lhs: inout CGVector, rhs: CGVector) {
    lhs = lhs + rhs
  }

  static func -= (lhs: inout CGVector, rhs: CGVector) {
    lhs = lhs - rhs
  }

  static func * (lhs: CGVector, rhs: Double) -> CGVector {
    CGVector(dx: lhs.dx * rhs, dy: lhs.dy * rhs)
  }
}
