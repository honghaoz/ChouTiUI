//
//  NavigationBackButtonShapeTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/3/26.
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
import XCTest

@testable import ChouTiUI

class NavigationBackButtonShapeTests: XCTestCase {

  func test_path() {
    for rect in [CGRect(x: 0, y: 0, width: 60, height: 30), CGRect(x: 3, y: 4, width: 70, height: 34)] {
      // given: the path of a back button
      let path = NavigationBackButtonShape(scale: DisplayScale(2)).path(in: rect)

      // then: it fills the rect
      let bounds = path.boundingBoxOfPath
      expect(abs(bounds.minX - rect.minX) < 1e-6) == true
      expect(abs(bounds.minY - rect.minY) < 1e-6) == true
      expect(abs(bounds.maxX - rect.maxX) < 1e-6) == true
      expect(abs(bounds.maxY - rect.maxY) < 1e-6) == true

      // then: it has an arrow on the left side
      expect(path.contains(CGPoint(x: rect.minX + 1, y: rect.midY))) == true
      expect(path.contains(CGPoint(x: rect.minX + 1, y: rect.midY - 5))) == false
      expect(path.contains(CGPoint(x: rect.minX + 1, y: rect.midY + 5))) == false

      // then: it has rounded corners on the right side
      expect(path.contains(CGPoint(x: rect.maxX - 0.2, y: rect.minY + 0.2))) == false
      expect(path.contains(CGPoint(x: rect.maxX - 0.2, y: rect.maxY - 0.2))) == false
      expect(path.contains(CGPoint(x: rect.maxX - 0.2, y: rect.midY))) == true

      // then: the top half mirrors the bottom half
      for x in stride(from: rect.minX + 0.5, to: rect.maxX, by: 1) {
        for y in stride(from: rect.minY + 0.5, to: rect.midY, by: 1) {
          // a point right on an edge can be on either side, so it is left out
          let isInside = path.contains(CGPoint(x: x, y: y))
          let isOnEdge = [-0.01, 0.01].contains { path.contains(CGPoint(x: x + $0, y: y)) != isInside }
          if !isOnEdge {
            expect(path.contains(CGPoint(x: x, y: rect.maxY - (y - rect.minY)))) == isInside
          }
        }
      }
    }
  }

  func test_path_scale() {
    for (scale, arrowWidth) in [(1, 11), (2, 11), (3, 32 / 3)] as [(CGFloat, CGFloat)] {
      // given: the path of a back button for a scale
      let path = NavigationBackButtonShape(scale: DisplayScale(scale)).path(in: CGRect(x: 0, y: 0, width: 60, height: 30))

      // then: the arrow's sides go from the tip to the edge of the arrow, in whole pixels of that scale
      for y in [13, 14, 16, 17] as [CGFloat] {
        let x = abs(y - 15) / 15 * arrowWidth
        expect(path.contains(CGPoint(x: x - 0.01, y: y))) == false
        expect(path.contains(CGPoint(x: x + 0.01, y: y))) == true
      }
    }
  }

  func test_equal() {
    // then: all back button shapes for the same scale are the same
    expect(NavigationBackButtonShape(scale: DisplayScale(2))) == NavigationBackButtonShape(scale: DisplayScale(2))
    expect(NavigationBackButtonShape(scale: DisplayScale(2)).isEqual(to: Rectangle())) == false
    expect(NavigationBackButtonShape(scale: DisplayScale(2)).isEqual(to: NavigationBackButtonShape(scale: DisplayScale(3)))) == false
  }
}
