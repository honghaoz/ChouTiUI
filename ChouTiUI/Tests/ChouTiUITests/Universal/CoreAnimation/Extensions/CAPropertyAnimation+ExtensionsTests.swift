//
//  CAPropertyAnimation+ExtensionsTests.swift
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

import QuartzCore

import ChouTiTest

@testable import ChouTiUI

class CAPropertyAnimation_ExtensionsTests: XCTestCase {

  func test_copy_basic() throws {
    // given:
    let delegate = Delegate()
    let animation = CABasicAnimation(keyPath: "bounds.size.width")
    animation.fromValue = 10
    animation.toValue = 20
    animation.byValue = 5
    animation.duration = 3
    animation.delegate = delegate

    // when:
    let copy = try (animation.copy(keyPath: "position.x") { (value: CGFloat, isOffset) in isOffset ? value : value * 2 } as? CABasicAnimation).unwrap()

    // then: the `byValue` is an offset, and the original stays
    expect(copy.keyPath) == "position.x"
    expect(copy.fromValue as? CGFloat) == 20
    expect(copy.toValue as? CGFloat) == 40
    expect(copy.byValue as? CGFloat) == 5
    expect(copy.duration) == 3
    expect(copy.delegate) == nil
    expect(animation.keyPath) == "bounds.size.width"
    expect(animation.fromValue as? CGFloat) == 10
    expect(animation.delegate) === delegate
  }

  func test_copy_additive() throws {
    // given:
    let animation = CABasicAnimation(keyPath: "bounds.size.width")
    animation.fromValue = -10
    animation.toValue = 0
    animation.isAdditive = true

    // when:
    let copy = try (animation.copy(keyPath: "position.x") { (value: CGFloat, isOffset) in isOffset ? value / 2 : 1000 } as? CABasicAnimation).unwrap()

    // then: all its values are offsets, and a missing one stays missing
    expect(copy.fromValue as? CGFloat) == -5
    expect(copy.toValue as? CGFloat) == 0
    expect(copy.byValue) == nil
  }

  func test_copy_keyframes() throws {
    // given: keyframes, one of which isn't of the type
    let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
    animation.values = [1, 2.5, "3"]

    // when:
    let copy = try (animation.copy(keyPath: "position.x") { (value: CGFloat, _) in value * 2 } as? CAKeyframeAnimation).unwrap()

    // then:
    expect(copy.values as? [CGFloat]) == [2, 5]
  }

  func test_copy_path() throws {
    // given: keyframes along a path
    let animation = CAKeyframeAnimation(keyPath: "position")
    animation.path = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)

    // when: the copy moves the points
    let copy = try (animation.copy(keyPath: "position") { (value: CGPoint, _) in CGPoint(x: value.x + 5, y: value.y - 5) } as? CAKeyframeAnimation).unwrap()

    // then: the path moves
    expect(copy.path?.boundingBox) == CGRect(x: 5, y: -5, width: 10, height: 10)
  }
}

private class Delegate: NSObject, CAAnimationDelegate {}
