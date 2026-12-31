//
//  CAAnimation+ExtensionsTests.swift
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

class CAAnimation_ExtensionsTests: XCTestCase {

  private let beginTime: TimeInterval = 1000

  // MARK: - Time

  func test_beginTime() {
    // given: an animation with a begin time
    let animation = makeAnimation()

    // then: it doesn't depend on the commit
    expect(animation.beginTime(ifUncommitted: 10)) == beginTime

    // when: it isn't committed yet
    animation.beginTime = 0

    // then: it begins at the commit
    expect(animation.beginTime(ifUncommitted: 10)) == 10
  }

  func test_lastChangeTime() {
    // given: an animation that isn't committed yet
    let animation = makeAnimation()
    animation.duration = 2
    animation.beginTime = 0
    animation.speed = 0.5

    // then: it ends after its duration at its speed, from the commit or from its begin time
    expect(animation.isUncommitted) == true
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 14
    animation.beginTime = 5
    expect(animation.isUncommitted) == false
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 9
    animation.repeatCount = 3
    animation.autoreverses = true
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 29
    // a paused one doesn't end
    animation.speed = 0
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 5
    // a delayed one begins at an offset from the commit
    animation.setValue("relative", forKey: "beginTimeMode")
    expect(animation.isUncommitted) == true
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 15
    animation.speed = 0.5
    expect(animation.lastChangeTime(ifUncommitted: 10)) == 39
  }

  func test_isAtRest() {
    // given: a running animation
    let animation = makeAnimation()

    // then: it's not at rest, also after its end, when it's about to be removed
    expect(animation.isAtRest(at: beginTime + 0.5)) == false
    expect(animation.isAtRest(at: beginTime + 1.5)) == false

    // when: it isn't removed at its end
    animation.isRemovedOnCompletion = false

    // then: it's at rest after its end
    expect(animation.isAtRest(at: beginTime + 0.5)) == false
    expect(animation.isAtRest(at: beginTime + 1.5)) == true

    // when: it repeats, reversed
    animation.repeatCount = 2
    animation.autoreverses = true

    // then: it's at rest after its repeats
    expect(animation.isAtRest(at: beginTime + 3.5)) == false
    expect(animation.isAtRest(at: beginTime + 4)) == true

    // when: it repeats for a time
    animation.repeatDuration = 10

    // then: it's at rest after the time
    expect(animation.isAtRest(at: beginTime + 9)) == false
    expect(animation.isAtRest(at: beginTime + 10)) == true

    // when: it's paused
    animation.speed = 0

    // then: it's at rest
    expect(animation.isAtRest(at: beginTime)) == true
  }

  func test_isAtRest_pausedBeforeBegin() {
    // given: a paused animation that begins later
    let animation = makeAnimation()
    animation.speed = 0

    // then: it's at rest once it has begun
    expect(animation.isAtRest(at: beginTime - 1)) == false
    expect(animation.isAtRest(at: beginTime + 1)) == true

    // then: one that begins at an offset from the commit is at rest when the offset has passed
    animation.setValue("relative", forKey: "beginTimeMode")
    animation.beginTime = 0.5
    expect(animation.isAtRest(at: 10)) == false
    animation.beginTime = 0
    expect(animation.isAtRest(at: 10)) == true
  }

  // MARK: - Key Paths

  func test_animates() {
    // then: only an animation of one of the key paths, by itself or in a group, animates them
    let keyPaths: Set<String> = ["opacity", "position"]
    expect(CABasicAnimation(keyPath: "opacity").animates(keyPaths)) == true
    expect(CABasicAnimation(keyPath: "position.x").animates(keyPaths)) == false
    expect(CABasicAnimation().animates(keyPaths)) == false
    expect(CATransition().animates(keyPaths)) == false
    expect(self.makeGroup(["cornerRadius", "position"]).animates(keyPaths)) == true
    expect(self.makeGroup(["cornerRadius"]).animates(keyPaths)) == false
    expect(CAAnimationGroup().animates(keyPaths)) == false
  }

  func test_animatesSize() {
    for keyPath in ["bounds", "bounds.size", "bounds.size.width", "bounds.size.height"] {
      expect(CABasicAnimation(keyPath: keyPath).animatesSize, keyPath) == true
      expect(self.makeGroup(["opacity", keyPath]).animatesSize, keyPath) == true
    }
    expect(CABasicAnimation(keyPath: "bounds.origin").animatesSize) == false
    expect(self.makeGroup(["position"]).animatesSize) == false
  }

  func test_animatesTransform() {
    for keyPath in ["transform", "transform.scale", "transform.rotation.z"] {
      expect(CABasicAnimation(keyPath: keyPath).animatesTransform, keyPath) == true
      expect(self.makeGroup(["opacity", keyPath]).animatesTransform, keyPath) == true
    }
    expect(CABasicAnimation(keyPath: "sublayerTransform").animatesTransform) == false
    expect(CABasicAnimation().animatesTransform) == false
    expect(CATransition().animatesTransform) == false
    expect(CAAnimationGroup().animatesTransform) == false
  }

  // MARK: - Helpers

  /// Makes an animation that begins at `beginTime` and takes a second.
  private func makeAnimation() -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: "position.x")
    animation.fromValue = 0
    animation.toValue = 100
    animation.beginTime = beginTime
    animation.duration = 1
    return animation
  }

  private func makeGroup(_ keyPaths: [String]) -> CAAnimationGroup {
    let group = CAAnimationGroup()
    group.animations = keyPaths.map { CABasicAnimation(keyPath: $0) }
    return group
  }
}
