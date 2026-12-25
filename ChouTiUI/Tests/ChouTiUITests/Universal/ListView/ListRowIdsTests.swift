//
//  ListRowIdsTests.swift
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

import ChouTiTest

@testable import ChouTiUI

class ListRowIdsTests: XCTestCase {

  func test_noRows() {
    // given: ids of no rows
    let ids = ListRowIds([])

    // then: there is nothing to find
    expect(ids.count) == 0
    expect(ids.index(of: "a")) == nil
  }

  func test_ids() {
    // given: ids of rows
    let ids = ListRowIds(["a", "b", "c"])

    // then: they are found by their index
    expect(ids.count) == 3
    expect((0 ..< 3).map { ids[$0] }) == ["a", "b", "c"]

    // then: the indices are found by their ids
    expect(["a", "b", "c", "d"].map(ids.index(of:))) == [0, 1, 2, nil]
  }
}
