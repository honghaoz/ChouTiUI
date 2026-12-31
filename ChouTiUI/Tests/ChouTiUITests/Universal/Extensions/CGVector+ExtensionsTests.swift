//
//  CGVector+ExtensionsTests.swift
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

import CoreGraphics

import ChouTiTest

@testable import ChouTiUI

class CGVector_ExtensionsTests: XCTestCase {

  func test_init_size() {
    expect(CGVector(CGSize(width: 1, height: 2))) == CGVector(dx: 1, dy: 2)
  }

  func test_arithmetic() {
    // given:
    let vector = CGVector(dx: 1, dy: 2)
    let other = CGVector(dx: 30, dy: 50)

    // then:
    expect(vector + other) == CGVector(dx: 31, dy: 52)
    expect(vector - other) == CGVector(dx: -29, dy: -48)
    expect(vector * -2) == CGVector(dx: -2, dy: -4)
  }

  func test_arithmetic_inPlace() {
    // given:
    var vector = CGVector(dx: 1, dy: 2)

    // when:
    vector += CGVector(dx: 30, dy: 50)

    // then:
    expect(vector) == CGVector(dx: 31, dy: 52)

    // when:
    vector -= CGVector(dx: 1, dy: 3)

    // then:
    expect(vector) == CGVector(dx: 30, dy: 49)
  }
}
