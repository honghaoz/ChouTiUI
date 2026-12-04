//
//  ContainerPageTests.swift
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

@testable import ChouTi

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class ContainerPageTests: XCTestCase {

  func test_init() {
    // given: a page
    let view = TestView()
    let page = ContainerPage(item: view, cornerRadius: 12)

    // then: its host view has the item's view, and nothing slides
    expect(page.item.view) === view
    expect(view.isDescendant(of: page.hostView)) == true
    expect(page.slides.isSliding) == false
    expect(page.isLeaving) == false
  }

  func test_slides() {
    // given: a page
    let page = ContainerPage(item: TestView(), cornerRadius: 0)

    // when: move it with its slides
    page.slides.moveAlong(to: CGRect(x: 10, y: 20, width: 30, height: 40), animated: false)

    // then: the host view moves
    expect(page.hostView.frame) == CGRect(x: 10, y: 20, width: 30, height: 40)
  }
}
