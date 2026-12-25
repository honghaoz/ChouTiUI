//
//  ListRowPositionsTests.swift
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

import CoreGraphics

import ChouTiTest

@testable import ChouTiUI

class ListRowPositionsTests: XCTestCase {

  func test_noRows() {
    // given: positions of no rows
    let positions = ListRowPositions(heights: [])

    // then: they have no height
    expect(positions.height) == 0
    expect(positions.rows(fromY: 0, toY: 480)) == 0 ..< 0
  }

  func test_positions() {
    // given: rows with different heights
    let positions = ListRowPositions(heights: [48, 100, 48, 60])

    // then: each starts at the end of the one before it
    expect(positions.height) == 256
    expect((0 ..< 4).map { positions.range(ofRowAt: $0).minY }) == [0, 48, 148, 196]
    expect((0 ..< 4).map { positions.range(ofRowAt: $0).maxY }) == [48, 148, 196, 256]

    // then: the place below the last row is at its end
    expect((0 ... 4).map(positions.minY(ofRowAt:))) == [0, 48, 148, 196, 256]
  }

  func test_rowsInRange() {
    // given: rows with different heights, at 0, 48, 148 and up to 196
    let positions = ListRowPositions(heights: [48, 100, 48])

    for (minY, maxY, expected) in [
      (0, 196, 0 ..< 3),
      (0, 48, 0 ..< 1),
      (0, 48.5, 0 ..< 2),
      (47.5, 48, 0 ..< 1),
      (48, 148, 1 ..< 2),
      (60, 70, 1 ..< 2),
      (147, 149, 1 ..< 3),
      (-100, 10, 0 ..< 1),
      (190, 500, 2 ..< 3),
    ] as [(CGFloat, CGFloat, Range<Int>)] {
      // then: the rows that are at least partly in the range are returned
      expect(positions.rows(fromY: minY, toY: maxY)) == expected
    }

    // then: there are none above the first row and below the last one
    expect(positions.rows(fromY: -100, toY: 0).isEmpty) == true
    expect(positions.rows(fromY: 196, toY: 500).isEmpty) == true
  }
}
