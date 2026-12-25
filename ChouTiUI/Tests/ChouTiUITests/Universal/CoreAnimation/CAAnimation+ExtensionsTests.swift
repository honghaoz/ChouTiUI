//
//  CAAnimation+ExtensionsTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/1/25.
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

import QuartzCore

@_spi(Private) import ComposeUI

import ChouTiTest

import ChouTiUI

class CAAnimation_ExtensionsTests: XCTestCase {

  func test_progress_springAnimation() throws {
    let animation = CABasicAnimation.makeAnimation(.spring(dampingRatio: 1, response: 1))
    try expect(animation.progress(for: 0.0).unwrap()) == 0
    try expect(animation.progress(for: 0.25).unwrap()) == 0.56196046
    try expect(animation.progress(for: 0.5).unwrap()) == 0.89003396
    try expect(animation.progress(for: 0.75).unwrap()) == 0.976705
    try expect(animation.progress(for: 1.0).unwrap()) == 0.99546117
  }

  func test_progress_springAnimation_timingFunction() throws {
    // given: a spring and the same one with a timing function
    let spring = CABasicAnimation.makeAnimation(.spring(dampingRatio: 1, response: 1))
    let easedSpring = CABasicAnimation.makeAnimation(.spring(dampingRatio: 1, response: 1))
    let timingFunction = CAMediaTimingFunction(name: .easeIn)
    easedSpring.timingFunction = timingFunction

    // then: it shows the spring at the time that the timing function gives
    for time in [0, 0.25, 0.5, 0.75] as [Float] {
      let easedTime = try timingFunction.solveForInput(time).unwrap()
      try expect(easedSpring.progress(for: time).unwrap()) == spring.progress(for: easedTime).unwrap()
    }
    try expect(easedSpring.progress(for: 0.5).unwrap()) < spring.progress(for: 0.5).unwrap()

    // then: it ends at its end value, like in Core Animation
    expect(easedSpring.progress(for: 1)) == 1
  }

  func test_progress_linearAnimation() throws {
    let animation = CABasicAnimation.makeAnimation(.linear(duration: 1))
    try expect(animation.progress(for: 0.0).unwrap()) == 0
    try expect(animation.progress(for: 0.25).unwrap()) == 0.25
    try expect(animation.progress(for: 0.5).unwrap()) == 0.5
    try expect(animation.progress(for: 0.75).unwrap()) == 0.75
    try expect(animation.progress(for: 1.0).unwrap()) == 1.0
  }
}
