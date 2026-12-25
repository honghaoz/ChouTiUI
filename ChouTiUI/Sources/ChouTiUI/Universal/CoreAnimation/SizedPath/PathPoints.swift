//
//  PathPoints.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

/// The segments and the points of a path.
struct PathPoints {

  private var segments: [CGPathElementType] = []
  private var points: [CGPoint] = []

  /// Initialize the segments and the points of a path.
  ///
  /// - Parameter path: The path.
  init(_ path: CGPath) {
    // enough for a rounded rectangle, since growing the arrays takes longer than filling them
    segments.reserveCapacity(16)
    points.reserveCapacity(32)
    path.applyWithBlock { element in
      let element = element.pointee
      segments.append(element.type)
      switch element.type {
      case .moveToPoint,
           .addLineToPoint:
        points.append(element.points[0])
      case .addQuadCurveToPoint:
        points.append(contentsOf: UnsafeBufferPointer(start: element.points, count: 2))
      case .addCurveToPoint:
        points.append(contentsOf: UnsafeBufferPointer(start: element.points, count: 3))
      case .closeSubpath:
        break
      @unknown default:
        break
      }
    }
  }

  /// Returns the path on the way to another path, point by point.
  ///
  /// - Parameters:
  ///   - other: The path at the end.
  ///   - progress: How far the path is on its way, from 0 to 1.
  /// - Returns: The path, or `nil` if the other path has different segments.
  func path(to other: PathPoints, progress: CGFloat) -> CGPath? {
    guard hasSameSegments(as: other) else {
      return nil
    }
    var points = zip(points, other.points).map { start, end in
      CGPoint(x: start.x + (end.x - start.x) * progress, y: start.y + (end.y - start.y) * progress)
    }[...]
    let path = CGMutablePath()
    for segment in segments {
      switch segment {
      case .moveToPoint:
        path.move(to: points.removeFirst())
      case .addLineToPoint:
        path.addLine(to: points.removeFirst())
      case .addQuadCurveToPoint:
        let control = points.removeFirst()
        path.addQuadCurve(to: points.removeFirst(), control: control)
      case .addCurveToPoint:
        let control1 = points.removeFirst()
        let control2 = points.removeFirst()
        path.addCurve(to: points.removeFirst(), control1: control1, control2: control2)
      case .closeSubpath:
        path.closeSubpath()
      @unknown default:
        break
      }
    }
    return path
  }

  /// Returns whether another path has the same segments, so that Core Animation can go from one to the other point by point.
  ///
  /// - Parameter other: The other path.
  /// - Returns: `true` if both have the same kinds of segments in the same order.
  func hasSameSegments(as other: PathPoints) -> Bool {
    segments == other.segments
  }

  /// Returns whether the points of a path move in proportion to its width and its height.
  ///
  /// The points of a round corner do, for example, but not once the corner takes half of the size.
  ///
  /// - Parameters:
  ///   - minSize: The smallest size.
  ///   - maxSize: The largest size.
  ///   - sizedPath: Returns the path for a size.
  /// - Returns: Whether the points move in proportion to the size between the two sizes.
  static func areProportional(from minSize: CGSize, to maxSize: CGSize, sizedPath: (CGSize) -> CGPath) -> Bool {
    /// Returns the path's points for a size.
    ///
    /// - Parameters:
    ///   - x: How far the width is from the smallest to the largest, from 0 to 1.
    ///   - y: How far the height is from the smallest to the largest, from 0 to 1.
    /// - Returns: The points.
    func points(_ x: CGFloat, _ y: CGFloat) -> PathPoints {
      PathPoints(sizedPath(CGSize(
        width: minSize.width + (maxSize.width - minSize.width) * x,
        height: minSize.height + (maxSize.height - minSize.height) * y
      )))
    }
    let origin = points(0, 0)
    let wide = points(1, 0)
    let tall = points(0, 1)
    guard origin.hasSameSegments(as: wide), origin.hasSameSegments(as: tall) else {
      return false
    }
    return Constants.checkedSizes.allSatisfy { x, y in
      let checked = points(x, y)
      return origin.hasSameSegments(as: checked) && checked.points.indices.allSatisfy { index in
        let start = origin.points[index]
        let expected = CGPoint(
          x: start.x + (wide.points[index].x - start.x) * x + (tall.points[index].x - start.x) * y,
          y: start.y + (wide.points[index].y - start.y) * x + (tall.points[index].y - start.y) * y
        )
        return abs(checked.points[index].x - expected.x) < Constants.tolerance && abs(checked.points[index].y - expected.y) < Constants.tolerance
      }
    }
  }

  // MARK: - Constants

  private enum Constants {

    /// The sizes to check, as fractions of the way from the smallest size to the largest.
    static let checkedSizes: [(CGFloat, CGFloat)] = [(1, 1), (0.5, 0.5), (0.3, 0.6)]

    /// The distance that a point can be off by, too short to be seen.
    static let tolerance: CGFloat = 0.01
  }
}
