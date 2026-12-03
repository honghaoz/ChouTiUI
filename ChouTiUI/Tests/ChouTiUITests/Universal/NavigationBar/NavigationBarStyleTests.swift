//
//  NavigationBarStyleTests.swift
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

import ChouTiTest
import XCTest

@testable import ChouTiUI

class NavigationBarStyleTests: XCTestCase {

  func test_fonts() {
    // then: the titles have their sizes
    expect(NavigationBarStyle.titleFont.pointSize) == 20
    #if os(iOS)
    expect(NavigationBarStyle.buttonFont.pointSize) == 13
    #else
    expect(NavigationBarStyle.buttonFont.pointSize) == 14
    #endif
  }

  func test_titleShadow() {
    // given: the shadow of a title
    let shadow = NavigationBarStyle.titleShadow(opacity: 0.5)

    // then: it is a sharp white line below the text
    expect(shadow.shadowBlurRadius) == 0
    expect(shadow.shadowOffset) == CGSize(width: 0, height: 1)
    expect((shadow.shadowColor as? Color)?.cgColor.alpha) == 0.5
  }
}
