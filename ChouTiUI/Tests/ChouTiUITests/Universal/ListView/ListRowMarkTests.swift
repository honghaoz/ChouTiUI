//
//  ListRowMarkTests.swift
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

class ListRowMarkTests: XCTestCase {

  func test_path_fitsSize() {
    for mark in [ListRowMark.arrow, .checkmark] {
      // when: get the mark's path
      let bounds = mark.path.boundingBoxOfPath

      // then: it's in the mark's size and nearly fills it
      expect(CGRect(origin: .zero, size: mark.size).contains(bounds)) == true
      expect(bounds.width) >= mark.size.width - 2
      expect(bounds.height) >= mark.size.height - 2
    }
  }

  func test_arrow_pointsRight() {
    // given: an arrow
    let path = ListRowMark.arrow.path
    let size = ListRowMark.arrow.size

    // then: its tip is in the middle of the right side, and it's open on the left
    expect(path.contains(CGPoint(x: size.width - 2, y: size.height / 2))) == true
    expect(path.contains(CGPoint(x: 1, y: size.height / 2))) == false
  }
}
