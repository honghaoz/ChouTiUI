//
//  Range+ExtensionsTests.swift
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

import ChouTiTest

@testable import ChouTiUI

class Range_ExtensionsTests: XCTestCase {

  func test_union() {
    // then: the union covers both ranges, and an empty one adds nothing
    expect((0 ..< 2).union(4 ..< 6)) == 0 ..< 6
    expect((4 ..< 6).union(0 ..< 5)) == 0 ..< 6
    expect((0.5 ..< 1).union(2 ..< 2.5)) == 0.5 ..< 2.5
    expect((0 ..< 0).union(4 ..< 6)) == 4 ..< 6
    expect((4 ..< 6).union(9 ..< 9)) == 4 ..< 6
  }
}
