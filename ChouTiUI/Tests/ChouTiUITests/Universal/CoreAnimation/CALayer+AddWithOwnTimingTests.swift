//
//  CALayer+AddWithOwnTimingTests.swift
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

import QuartzCore

import ChouTiTest

@testable import ChouTiUI

class CALayer_AddWithOwnTimingTests: XCTestCase {

  func test_addWithOwnTiming() throws {
    // given: a transaction that has a timing function
    CATransaction.begin()
    defer { CATransaction.commit() }
    let transactionTimingFunction = CAMediaTimingFunction(name: .easeIn)
    CATransaction.setAnimationTimingFunction(transactionTimingFunction)

    for timingFunction in [nil, CAMediaTimingFunction(name: .easeOut)] {
      let animation = CABasicAnimation(keyPath: "opacity")
      animation.duration = 1
      animation.timingFunction = timingFunction

      // when: an animation is added
      let layer = CALayer()
      layer.addWithOwnTiming(animation, forKey: "own")
      layer.add(animation, forKey: "transaction")

      // then: it keeps its own timing function, which it otherwise doesn't
      try expect(layer.animation(forKey: "own").unwrap().timingFunction) == timingFunction
      try expect(layer.animation(forKey: "transaction").unwrap().timingFunction) == transactionTimingFunction
    }

    // then: the transaction still has its own
    expect(CATransaction.animationTimingFunction()) == transactionTimingFunction
  }
}
