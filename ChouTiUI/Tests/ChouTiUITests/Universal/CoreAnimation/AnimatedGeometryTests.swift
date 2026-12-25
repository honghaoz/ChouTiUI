//
//  AnimatedGeometryTests.swift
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

class AnimatedGeometryTests: XCTestCase {

  private var layer: CALayer!

  override func setUp() {
    super.setUp()

    layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 10, y: 20, width: 200, height: 100)
  }

  override func tearDown() {
    layer = nil
    super.tearDown()
  }

  func test_frame_manyTimes() {
    // given: two animations, one on top of the other
    let resize = basic("bounds.size", from: CGSize(width: 100, height: 100), to: CGSize(width: 200, height: 300))
    let offset = basic("bounds.size.width", from: CGFloat(-40), to: CGFloat(0))
    offset.isAdditive = true

    // when: evaluating one reading at many times
    let geometry = AnimatedGeometry(layer: layer, animations: [resize, offset], keyPaths: FrameGeometry.frameKeyPaths, commitTime: 0)

    // then: it has the sum of both, in any order of the times
    expect(geometry.size(at: 10.5)) == CGSize(width: 130, height: 200)
    expect(geometry.size(at: 10)) == CGSize(width: 60, height: 100)
    expect(geometry.size(at: 12)) == CGSize(width: 200, height: 100)
    expect(geometry.frame(at: 10.5)) == CGRect(x: 45, y: -30, width: 130, height: 200)
  }

  func test_size_negative() {
    // given: an animation that shrinks past zero
    let animation = basic("bounds.size.width", from: CGFloat(100), to: CGFloat(-100))
    let geometry = AnimatedGeometry(layer: layer, animations: [animation], keyPaths: FrameGeometry.sizeKeyPaths, commitTime: 0)

    // then: a negative size is positive, or not known when it isn't allowed
    expect(geometry.size(at: 10.75)) == CGSize(width: 50, height: 100)
    expect(geometry.size(at: 10.75, allowsNegativeSize: false)) == nil
    expect(geometry.size(at: 10.25, allowsNegativeSize: false)) == CGSize(width: 50, height: 100)
  }

  func test_otherKeyPaths() {
    // given: a resize and a move along a path, which can't be evaluated, in a group and by themselves
    let move = CAKeyframeAnimation(keyPath: "position")
    move.path = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)
    move.duration = 1
    let resize = basic("bounds.size.width", from: CGFloat(100), to: CGFloat(200))
    resize.beginTime = 0
    let group = CAAnimationGroup()
    group.animations = [move, resize]
    group.beginTime = 10
    group.duration = 1

    let ungroupedResize = basic("bounds.size.width", from: CGFloat(100), to: CGFloat(200))
    let ungroupedMove = move.copy() as! CAKeyframeAnimation // swiftlint:disable:this force_cast
    ungroupedMove.beginTime = 10

    // then: only the size is known
    for animations in [[group], [ungroupedMove, ungroupedResize]] {
      expect(AnimatedGeometry(layer: self.layer, animations: animations, keyPaths: FrameGeometry.sizeKeyPaths, commitTime: 0).size(at: 10.5)) == CGSize(width: 150, height: 100)
      expect(AnimatedGeometry(layer: self.layer, animations: animations, keyPaths: FrameGeometry.frameKeyPaths, commitTime: 0).frame(at: 10.5)) == nil
    }
  }

  func test_valuesOfAnotherKind() {
    // given: animations with values that don't fit the key path
    let size = basic("bounds.size", from: CGFloat(1), to: CGFloat(2))
    let keyframes = CAKeyframeAnimation(keyPath: "bounds.size.width")
    keyframes.values = [CGFloat(1), CGSize(width: 1, height: 2)]
    keyframes.beginTime = 10
    keyframes.duration = 1

    // then: the size isn't known while they run
    for animation in [size, keyframes] {
      let geometry = AnimatedGeometry(layer: layer, animations: [animation], keyPaths: FrameGeometry.sizeKeyPaths, commitTime: 0)
      expect(geometry.size(at: 10.5)) == nil
      expect(geometry.size(at: 9)) == CGSize(width: 200, height: 100)
    }
  }

  // MARK: - Helpers

  /// Returns an animation that begins at 10 and takes 1 second.
  ///
  /// - Parameters:
  ///   - keyPath: The key path.
  ///   - from: The from value.
  ///   - to: The to value.
  /// - Returns: The animation.
  private func basic(_ keyPath: String, from: Any, to: Any) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = from
    animation.toValue = to
    animation.beginTime = 10
    animation.duration = 1
    return animation
  }
}
