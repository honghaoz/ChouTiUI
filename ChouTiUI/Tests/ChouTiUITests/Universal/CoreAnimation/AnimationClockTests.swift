//
//  AnimationClockTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/25/26.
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

class AnimationClockTests: XCTestCase {

  private var animation: CABasicAnimation!

  override func setUp() {
    super.setUp()

    animation = CABasicAnimation(keyPath: "position.x")
    animation.beginTime = 10
    animation.duration = 2
  }

  override func tearDown() {
    animation = nil
    super.tearDown()
  }

  func test_elapsedTime() {
    // an animation with a begin time
    expect(AnimationClock(self.animation).elapsedTime(at: 11, ifUncommitted: 5)) == 1

    // an animation that waits for the commit
    animation.beginTime = 0
    expect(AnimationClock(self.animation).elapsedTime(at: 11, ifUncommitted: 5)) == 6
  }

  func test_isSupported() {
    expect(AnimationClock(self.animation).isSupported) == true

    animation.speed = 0
    expect(AnimationClock(self.animation).isSupported) == true

    animation.speed = -1
    expect(AnimationClock(self.animation).isSupported) == false

    animation.speed = 1
    animation.duration = 0
    expect(AnimationClock(self.animation).isSupported) == false
  }

  func test_progress() {
    // without a timing function, it's linear, and only while the animation runs
    var clock = AnimationClock(animation)
    expect([-1, 0, 0.5, 2].map { clock.progress(elapsedTime: $0) }) == [nil, 0, 0.25, nil]

    // with a timing function
    animation.timingFunction = CAMediaTimingFunction(name: .easeIn)
    clock = AnimationClock(animation)
    expect(clock.progress(elapsedTime: 1)).to(beApproximatelyEqual(to: 0.315, within: 0.001))

    // with a fill mode, before and after
    animation.timingFunction = nil
    animation.fillMode = .both
    clock = AnimationClock(animation)
    expect(clock.progress(elapsedTime: -1)) == 0
    expect(clock.progress(elapsedTime: 3)).to(beApproximatelyEqual(to: 1, within: 1e-6))
  }

  func test_groupTime() {
    let clock = AnimationClock(animation)
    expect(clock.groupTime(elapsedTime: 0.5)) == 0.5
    expect(clock.groupTime(elapsedTime: 2)) == nil
  }

  func test_readsOnce() {
    // given: a clock of an animation
    let clock = AnimationClock(animation)

    // when: the animation changes
    animation.beginTime = 100
    animation.timingFunction = CAMediaTimingFunction(name: .easeIn)

    // then: the clock doesn't
    expect(clock.beginTime) == 10
    expect(clock.progress(elapsedTime: 1)) == 0.5
  }
}
