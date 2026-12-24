//
//  CALayer+AnimationsChangeTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/23/26.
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

import ChouTi

import ChouTiTest

@testable import ChouTiUI

class CALayer_AnimationsChangeTests: XCTestCase {

  func test_onAnimationsChange() {
    // given: a layer with a block for its animations
    let layer = CALayer()
    var animationKeys: [[String]] = []
    let token = layer.onAnimationsChange { layer in
      animationKeys.append(layer.animationKeys() ?? [])
    }

    // when: animations are added
    layer.add(CABasicAnimation(keyPath: "opacity"), forKey: "opacity")
    layer.add(CABasicAnimation(keyPath: "bounds"), forKey: "bounds")

    // then: the block is called after each change
    expect(animationKeys) == [["opacity"], ["opacity", "bounds"]]

    // when: one animation is removed
    animationKeys = []
    layer.removeAnimation(forKey: "opacity")

    // then: the block is called after the change
    expect(animationKeys) == [["bounds"]]

    // when: all animations are removed
    animationKeys = []
    layer.removeAllAnimations()

    // then: the block is called after the change
    expect(animationKeys.last) == []

    // when: the token is cancelled
    animationKeys = []
    token.cancel()
    layer.add(CABasicAnimation(keyPath: "opacity"), forKey: "opacity")

    // then: the block isn't called
    expect(animationKeys) == []
    expect(layer.animationKeys()) == ["opacity"]
  }

  func test_onAnimationsChange_noKey() {
    // given: a layer with a block for its animations
    let layer = CALayer()
    var callCount = 0
    let token = layer.onAnimationsChange { _ in
      callCount += 1
    }
    defer { token.cancel() }

    // when: animations are added without a key
    layer.add(CABasicAnimation(keyPath: "opacity"), forKey: nil)
    layer.add(CABasicAnimation(keyPath: "bounds"), forKey: nil)

    // then: the block is called, and the layer lists both of them
    expect(callCount) == 2
    expect(layer.animations().compactMap { ($0 as? CABasicAnimation)?.keyPath }) == ["opacity", "bounds"]

    // when: an animation is added with a common key
    layer.add(CABasicAnimation(keyPath: "position"), forKey: "animation")

    // then: it doesn't replace the ones without a key
    expect(layer.animations().compactMap { ($0 as? CABasicAnimation)?.keyPath }) == ["opacity", "bounds", "position"]

    // when: all animations are removed
    layer.removeAllAnimations()

    // then: they are gone
    expect(layer.animationKeys()) == nil
  }

  func test_onAnimationsChange_implicitAnimation() {
    // given: a layer on screen, with a block for its animations
    let window = TestWindow()
    let layer = CALayer()
    window.layer.addSublayer(layer)
    expect(layer.presentation()).toEventuallyNot(beNil())
    var animationKeys: [[String]] = []
    let token = layer.onAnimationsChange { layer in
      animationKeys.append(layer.animationKeys() ?? [])
    }
    defer { token.cancel() }

    // when: a property animates implicitly
    layer.opacity = 0.5

    // then: the block is called
    expect(animationKeys) == [["opacity"]]
  }
}
