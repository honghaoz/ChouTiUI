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

  func test_progress_springAnimation() {
    let animation = CABasicAnimation.makeAnimation(.spring(dampingRatio: 1, response: 1))
    expect(animation.progress(for: 0.0)).to(beApproximatelyEqual(to: 0, within: 1e-4))
    expect(animation.progress(for: 0.25)).to(beApproximatelyEqual(to: 0.56196046, within: 1e-4))
    expect(animation.progress(for: 0.5)).to(beApproximatelyEqual(to: 0.89003396, within: 1e-4))
    expect(animation.progress(for: 0.75)).to(beApproximatelyEqual(to: 0.976705, within: 1e-4))
    expect(animation.progress(for: 1.0)).to(beApproximatelyEqual(to: 0.99546117, within: 1e-4))
  }

  func test_progress_springAnimation_timingFunction() {
    // given: a spring and the same one with a timing function
    let spring = CABasicAnimation.makeAnimation(.spring(dampingRatio: 1, response: 1))
    let easedSpring = CABasicAnimation.makeAnimation(.spring(dampingRatio: 1, response: 1))
    let timingFunction = CAMediaTimingFunction(name: .easeIn)
    easedSpring.timingFunction = timingFunction

    // then: it shows the spring at the time that the timing function gives
    for time in [0, 0.25, 0.5, 0.75] as [Float] {
      let easedTime = Float(timingFunction.solveForInput(Double(time)))
      expect(easedSpring.progress(for: time)).to(beApproximatelyEqual(to: spring.progress(for: easedTime), within: 1e-5))
    }
    expect(easedSpring.progress(for: 0.5)) < spring.progress(for: 0.5)

    // then: it ends where the spring is, like in Core Animation
    expect(easedSpring.progress(for: 1)) == spring.progress(for: 1)
  }

  func test_progress_linearAnimation() {
    let animation = CABasicAnimation.makeAnimation(.linear(duration: 1))
    expect(animation.progress(for: 0.0)).to(beApproximatelyEqual(to: 0, within: 1e-4))
    expect(animation.progress(for: 0.25)).to(beApproximatelyEqual(to: 0.25, within: 1e-4))
    expect(animation.progress(for: 0.5)).to(beApproximatelyEqual(to: 0.5, within: 1e-4))
    expect(animation.progress(for: 0.75)).to(beApproximatelyEqual(to: 0.75, within: 1e-4))
    expect(animation.progress(for: 1.0)).to(beApproximatelyEqual(to: 1.0, within: 1e-4))
  }
}
