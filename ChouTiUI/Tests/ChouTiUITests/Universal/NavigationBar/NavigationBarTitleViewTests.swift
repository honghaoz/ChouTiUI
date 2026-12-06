//
//  NavigationBarTitleViewTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/5/26.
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

import ComposeUI

import ChouTiTest
import XCTest

@testable import ChouTiUI

class NavigationBarTitleViewTests: XCTestCase {

  func test_init() {
    // given: a title view with the default width
    let titleView = NavigationBarTitleView(content: { ColorNode(.red) })

    // then: it takes the preferred width
    expect(titleView.width(NavigationBarTitleView.Widths(preferred: 100, max: 200))) == 100
  }

  func test_widths() {
    // given: widths
    let widths = NavigationBarTitleView.Widths(preferred: 100, max: 200)

    // then: they keep their values
    expect(widths.preferred) == 100
    expect(widths.max) == 200
  }
}
