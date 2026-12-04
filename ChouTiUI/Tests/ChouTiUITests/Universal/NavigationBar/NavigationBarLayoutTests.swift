//
//  NavigationBarLayoutTests.swift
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

class NavigationBarLayoutTests: XCTestCase {

  func test_center() {
    // given: a title that fits in the center
    let layout = makeLayout(titleWidth: 100)

    // then: it is there, and the back button keeps its title
    expect(layout.titlePlacement) == .center
    expect(layout.titleWidth) == 100
    expect(layout.usesShortBackTitle) == false
  }

  func test_center_shortBack() {
    // given: a title that fits in the center only with a short back button
    let layout = makeLayout(titleWidth: 180)

    // then: the back button is short
    expect(layout.titlePlacement) == .center
    expect(layout.titleWidth) == 180
    expect(layout.usesShortBackTitle) == true
  }

  func test_side() {
    // given: a title that doesn't fit in the center
    // then: it goes next to the buttons of the wider side, which is the right side if both are equal
    expect(makeLayout(titleWidth: 230).titlePlacement) == .afterLeading
    expect(makeLayout(titleWidth: 230).titleWidth) == 230
    expect(makeLayout(titleWidth: 230, shortLeadingWidth: 30, trailingWidth: 60).titlePlacement) == .beforeTrailing
    expect(makeLayout(titleWidth: 235, shortLeadingWidth: 45, trailingWidth: 45).titlePlacement) == .beforeTrailing
  }

  func test_truncated() {
    // given: a title that is too long for the bar
    let layout = makeLayout(titleWidth: 1000)

    // then: it gets the space between the buttons
    expect(layout.titleWidth) == 230
    expect(layout.titlePlacement) == .afterLeading
  }

  func test_noSpace() {
    // given: buttons that leave no space
    let layout = makeLayout(titleWidth: 100, leadingWidth: 400, shortLeadingWidth: 300, trailingWidth: 100)

    // then: the title has no width
    expect(layout.titleWidth) == 0
  }

  func test_noBarWidth() {
    // given: a bar without a width
    let layout = NavigationBarLayout(barWidth: 0, titleWidth: 100, leadingWidth: 10, shortLeadingWidth: 10, trailingWidth: 10)

    // then: the title has no width
    expect(layout.titleWidth) == 0
  }

  // MARK: - Helpers

  private func makeLayout(titleWidth: CGFloat,
                          leadingWidth: CGFloat = 100,
                          shortLeadingWidth: CGFloat = 60,
                          trailingWidth: CGFloat = 30) -> NavigationBarLayout
  {
    NavigationBarLayout(
      barWidth: 320,
      titleWidth: titleWidth,
      leadingWidth: leadingWidth,
      shortLeadingWidth: shortLeadingWidth,
      trailingWidth: trailingWidth
    )
  }
}
