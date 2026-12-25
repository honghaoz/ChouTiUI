//
//  PathPointsTests.swift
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

import ChouTiTest

@testable import ChouTiUI

class PathPointsTests: XCTestCase {

  func test_hasSameSegments() {
    let rect = CGRect(x: 0, y: 0, width: 100, height: 50)
    let points = PathPoints(CGPath(rect: rect, transform: nil))

    // the same segments through other points
    expect(points.hasSameSegments(as: PathPoints(CGPath(rect: rect.offsetBy(dx: 10, dy: 0), transform: nil)))) == true
    // other segments
    expect(points.hasSameSegments(as: PathPoints(CGPath(ellipseIn: rect, transform: nil)))) == false
  }

  func test_pathToOther() throws {
    // given: a path with every kind of segment
    func path(_ scale: CGFloat) -> CGPath {
      let path = CGMutablePath()
      path.move(to: CGPoint(x: 1 * scale, y: 0))
      path.addLine(to: CGPoint(x: 10 * scale, y: 0))
      path.addQuadCurve(to: CGPoint(x: 20 * scale, y: 10), control: CGPoint(x: 20 * scale, y: 0))
      path.addCurve(to: CGPoint(x: 0, y: 30), control1: CGPoint(x: 20 * scale, y: 20), control2: CGPoint(x: 10 * scale, y: 30))
      path.closeSubpath()
      return path
    }

    // then: the path on the way has each point on the way, also past the end
    for progress in [0, 0.25, 1, 1.5] as [CGFloat] {
      let pathOnTheWay = try PathPoints(path(1)).path(to: PathPoints(path(3)), progress: progress).unwrap()
      expect(pathOnTheWay.pathElements()) == path(1 + 2 * progress).pathElements()
    }

    // then: there is none to other segments
    expect(PathPoints(path(1)).path(to: PathPoints(CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)), progress: 0.5)) == nil
  }

  func test_quadCurve() {
    // given: a path with a quad curve
    func path(controlX: CGFloat) -> (CGSize) -> CGPath {
      { size in
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addQuadCurve(to: CGPoint(x: size.width, y: 0), control: CGPoint(x: controlX * size.width * size.width, y: size.height))
        return path
      }
    }

    // then: its control point counts too
    expect(self.isProportional(path(controlX: 0))) == true
    expect(self.isProportional(path(controlX: 1))) == false
  }

  func test_areProportional() {
    // a shape whose points keep their distance to the edges, or are at a fraction of the size
    expect(self.isProportional { CGPath(rect: CGRect(origin: .zero, size: $0), transform: nil) }) == true
    expect(self.isProportional { CGPath(ellipseIn: CGRect(origin: .zero, size: $0), transform: nil) }) == true
    expect(self.isProportional { Rectangle(cornerRadius: 12).path(in: CGRect(origin: .zero, size: $0)) }) == true

    // corners that take half of the smaller size
    expect(self.isProportional { Capsule().path(in: CGRect(origin: .zero, size: $0)) }) == false
    expect(self.isProportional { Rectangle(cornerRadius: 40).path(in: CGRect(origin: .zero, size: $0)) }) == false

    // other segments at some of the sizes
    expect(self.isProportional { $0.width > 150 ? CGPath(ellipseIn: CGRect(origin: .zero, size: $0), transform: nil) : CGPath(rect: CGRect(origin: .zero, size: $0), transform: nil) }) == false
    expect(self.isProportional { $0.width == 150 ? CGPath(ellipseIn: CGRect(origin: .zero, size: $0), transform: nil) : CGPath(rect: CGRect(origin: .zero, size: $0), transform: nil) }) == false
  }

  private func isProportional(_ sizedPath: (CGSize) -> CGPath) -> Bool {
    PathPoints.areProportional(from: CGSize(width: 100, height: 50), to: CGSize(width: 200, height: 150), sizedPath: sizedPath)
  }
}
