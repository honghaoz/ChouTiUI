//
//  CAAnimation+FullSizeLayerTests.swift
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

class CAAnimation_FullSizeLayerTests: XCTestCase {

  private let bounds = CGRect(x: 10, y: 20, width: 200, height: 300)
  private let anchorPoint = CGPoint(x: 0.5, y: 0.25)

  func test_otherAnimations() {
    expect(CABasicAnimation(keyPath: "opacity").fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint)) == []
    expect(CABasicAnimation(keyPath: "position").fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint)) == []
    expect(CATransition().fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint)) == []
  }

  func test_timing() throws {
    // given: a size animation with a timing and a delegate
    let animation = CASpringAnimation(keyPath: "bounds.size")
    animation.damping = 7
    animation.duration = 3
    animation.beginTime = 5
    animation.fillMode = .both
    animation.delegate = Delegate()

    // when: making copies
    let copies = animation.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint)

    // then: the copies have the timing, but not the delegate
    expect(copies.count) == 2
    for copy in copies {
      let copy = try (copy as? CASpringAnimation).unwrap()
      expect(copy.damping) == 7
      expect(copy.duration) == 3
      expect(copy.beginTime) == 5
      expect(copy.fillMode) == .both
      expect(copy.delegate) == nil
    }

    // then: the animation isn't changed
    expect(animation.keyPath) == "bounds.size"
    expect(animation.delegate) != nil
  }

  func test_size() throws {
    // given: a size animation
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.fromValue = CGSize(width: 100, height: 100)
    animation.toValue = CGSize(width: 200, height: 300)

    // when: making copies
    let (position, size) = try copies(of: animation)

    // then: the position is from the size and the bounds origin
    expect(position.keyPath) == "position"
    expect(position.fromValue as? CGPoint) == CGPoint(x: 10 + 50, y: 20 + 25)
    expect(position.toValue as? CGPoint) == CGPoint(x: 10 + 100, y: 20 + 75)
    expect(size.keyPath) == "bounds.size"
    expect(size.fromValue as? CGSize) == CGSize(width: 100, height: 100)
    expect(size.toValue as? CGSize) == CGSize(width: 200, height: 300)
  }

  func test_expansion() throws {
    // given: animations of each part of the bounds, that go from another value to the bounds'
    let animations: [(keyPath: String, from: Any, to: Any)] = [
      ("bounds", CGRect(x: 0, y: 0, width: 100, height: 100), bounds),
      ("bounds.size", CGSize(width: 100, height: 100), bounds.size),
      ("bounds.size.width", 100, bounds.width),
      ("bounds.size.height", 100, bounds.height),
      ("bounds.origin", CGPoint.zero, bounds.origin),
      ("bounds.origin.x", 0, bounds.origin.x),
      ("bounds.origin.y", 0, bounds.origin.y),
    ]
    for (keyPath, from, to) in animations {
      let animation = CABasicAnimation(keyPath: keyPath)
      animation.fromValue = from
      animation.toValue = to
      animation.duration = 1
      animation.beginTime = 1000
      animation.fillMode = .both

      // when: a layer has copies for a frame that is 7 points bigger on each edge
      let layer = CALayer()
      layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
      layer.anchorPoint = anchorPoint
      layer.frame = bounds.expanded(by: 7)
      let copies = animation.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint, expansion: 7)
      func frame(at time: TimeInterval) throws -> CGRect {
        try layer.animatedFrame(at: time, animations: copies).unwrap()
      }

      // then: the layer ends at its frame, and starts at the frame for the other value
      try expect(frame(at: 1001), keyPath) == bounds.expanded(by: 7)
      var startBounds = bounds
      switch keyPath {
      case "bounds":
        startBounds = CGRect(x: 0, y: 0, width: 100, height: 100)
      case "bounds.size":
        startBounds.size = CGSize(width: 100, height: 100)
      case "bounds.size.width":
        startBounds.size.width = 100
      case "bounds.size.height":
        startBounds.size.height = 100
      case "bounds.origin":
        startBounds.origin = .zero
      case "bounds.origin.x":
        startBounds.origin.x = 0
      default:
        startBounds.origin.y = 0
      }
      try expect(frame(at: 1000), keyPath) == startBounds.expanded(by: 7)

      // then: an additive animation has the same copies whatever the expansion, since its values are offsets
      animation.isAdditive = true
      let additiveCopies = animation.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint, expansion: 7)
      let expectedCopies = animation.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint)
      expect(additiveCopies.count) == expectedCopies.count
      for (copy, expectedCopy) in zip(additiveCopies, expectedCopies) {
        expect(((copy as? CABasicAnimation)?.fromValue as? NSObject), keyPath) == ((expectedCopy as? CABasicAnimation)?.fromValue as? NSObject)
      }
    }
  }

  func test_integerKeyframes() throws {
    // given: keyframes with integers
    let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
    animation.values = [100, 300]

    // then: the copies have them all
    let copies = animation.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint)
    expect(copies.map { ($0 as? CAKeyframeAnimation)?.values as? [CGFloat] }) == [[60, 160], [100, 300]]
  }

  func test_size_additive() throws {
    // given: an additive size animation
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.isAdditive = true
    animation.fromValue = CGSize(width: -100, height: -200)
    animation.toValue = CGSize.zero

    // when: making copies
    let (position, size) = try copies(of: animation)

    // then: the position is an offset, without the bounds origin
    expect(position.isAdditive) == true
    expect(position.fromValue as? CGPoint) == CGPoint(x: -50, y: -50)
    expect(position.toValue as? CGPoint) == .zero
    expect(size.isAdditive) == true
    expect(size.fromValue as? CGSize) == CGSize(width: -100, height: -200)
  }

  func test_size_byValue() throws {
    // given: a size animation with a by value and no to value
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.fromValue = CGSize(width: 100, height: 100)
    animation.byValue = CGSize(width: 20, height: 40)

    // when: making copies
    let (position, _) = try copies(of: animation)

    // then: the by value is an offset, and the to value stays unset
    expect(position.fromValue as? CGPoint) == CGPoint(x: 60, y: 45)
    expect(position.byValue as? CGPoint) == CGPoint(x: 10, y: 10)
    expect(position.toValue == nil) == true
  }

  func test_widthAndHeight() throws {
    // given: a width animation and a height animation
    let width = CABasicAnimation(keyPath: "bounds.size.width")
    width.fromValue = 100
    let height = CABasicAnimation(keyPath: "bounds.size.height")
    height.fromValue = 100

    // when: making copies
    let (positionX, widthCopy) = try copies(of: width)
    let (positionY, heightCopy) = try copies(of: height)

    // then: each has the position of its axis
    expect(positionX.keyPath) == "position.x"
    expect(positionX.fromValue as? CGFloat) == 60
    expect(widthCopy.keyPath) == "bounds.size.width"
    expect(widthCopy.fromValue as? CGFloat) == 100
    expect(positionY.keyPath) == "position.y"
    expect(positionY.fromValue as? CGFloat) == 45
    expect(heightCopy.keyPath) == "bounds.size.height"
    expect(heightCopy.fromValue as? CGFloat) == 100
  }

  func test_bounds() throws {
    // given: a bounds animation
    let animation = CABasicAnimation(keyPath: "bounds")
    animation.fromValue = CGRect(x: 1, y: 2, width: 100, height: 100)

    // when: making copies
    let (position, size) = try copies(of: animation)

    // then: the position is from the animation's origin and size
    expect(position.keyPath) == "position"
    expect(position.fromValue as? CGPoint) == CGPoint(x: 51, y: 27)
    expect(size.keyPath) == "bounds.size"
    expect(size.fromValue as? CGSize) == CGSize(width: 100, height: 100)
  }

  func test_boundsOrigin() throws {
    // given: animations of the bounds origin
    let origin = CABasicAnimation(keyPath: "bounds.origin")
    origin.fromValue = CGPoint(x: 1, y: 2)
    let x = CABasicAnimation(keyPath: "bounds.origin.x")
    x.fromValue = 1
    let y = CABasicAnimation(keyPath: "bounds.origin.y")
    y.isAdditive = true
    y.fromValue = 2

    // when: making copies
    let animations = [origin, x, y].flatMap { $0.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint) }
    let copies = animations.compactMap { $0 as? CABasicAnimation }

    // then: only the position animates, from the size unless it's an offset
    expect(copies.map(\.keyPath)) == ["position", "position.x", "position.y"]
    try expect(copies[safe: 0].unwrap().fromValue as? CGPoint) == CGPoint(x: 101, y: 77)
    try expect(copies[safe: 1].unwrap().fromValue as? CGFloat) == 101
    try expect(copies[safe: 2].unwrap().fromValue as? CGFloat) == 2
  }

  func test_boundsOrigin_path() throws {
    // given: an animation of the bounds origin along a path, and an additive one
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 80, height: 60), transform: nil)
    let animation = CAKeyframeAnimation(keyPath: "bounds.origin")
    animation.path = path
    let additiveAnimation = CAKeyframeAnimation(keyPath: "bounds.origin")
    additiveAnimation.path = path
    additiveAnimation.isAdditive = true

    // when: making copies
    let copies = [animation, additiveAnimation]
      .flatMap { $0.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint) }
      .compactMap { $0 as? CAKeyframeAnimation }

    // then: the position's path is moved by the size, unless it's of offsets
    expect(copies.map(\.keyPath)) == ["position", "position"]
    try expect(copies[safe: 0].unwrap().path?.boundingBoxOfPath) == CGRect(x: 100, y: 75, width: 80, height: 60)
    try expect(copies[safe: 1].unwrap().path?.boundingBoxOfPath) == CGRect(x: 0, y: 0, width: 80, height: 60)
  }

  func test_keyframes() throws {
    // given: a size animation with keyframes
    let animation = CAKeyframeAnimation(keyPath: "bounds.size")
    animation.values = [CGSize(width: 100, height: 100), CGSize(width: 200, height: 300)]
    animation.keyTimes = [0, 1]

    // when: making copies
    let copies = animation.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint).compactMap { $0 as? CAKeyframeAnimation }

    // then: every keyframe is copied
    expect(copies.map(\.keyPath)) == ["position", "bounds.size"]
    expect(copies.first?.values as? [CGPoint]) == [CGPoint(x: 60, y: 45), CGPoint(x: 110, y: 95)]
    expect(copies.first?.keyTimes) == [0, 1]
    expect(copies.last?.values as? [CGSize]) == [CGSize(width: 100, height: 100), CGSize(width: 200, height: 300)]
  }

  func test_group() throws {
    // given: a group with a size animation and another animation
    let group = CAAnimationGroup()
    group.duration = 3
    group.delegate = Delegate()
    group.animations = [CABasicAnimation(keyPath: "opacity"), CABasicAnimation(keyPath: "bounds.size")]

    // when: making copies
    let copies = group.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint)

    // then: it's a group with only the size animation's copies
    expect(copies.count) == 1
    let copy = try (copies.first as? CAAnimationGroup).unwrap()
    expect(copy.duration) == 3
    expect(copy.delegate) == nil
    expect(copy.animations?.compactMap { ($0 as? CAPropertyAnimation)?.keyPath }) == ["position", "bounds.size"]
    expect(group.animations?.count) == 2
  }

  func test_group_noBoundsAnimation() {
    // given: a group without a bounds animation
    let group = CAAnimationGroup()
    group.animations = [CABasicAnimation(keyPath: "opacity")]

    // then: there's nothing to copy
    expect(group.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint)) == []
  }

  func test_cornerCopies() throws {
    // given: an animation of the corner radius
    let animation = CABasicAnimation(keyPath: "cornerRadius")
    animation.fromValue = 10
    animation.toValue = 30
    animation.duration = 3
    animation.delegate = Delegate()

    // when: making copies
    let copies = animation.cornerCopies()

    // then: it's the same animation, without the delegate
    expect(copies.count) == 1
    let copy = try (copies.first as? CABasicAnimation).unwrap()
    expect(copy) !== animation
    expect(copy.keyPath) == "cornerRadius"
    expect(copy.fromValue as? Int) == 10
    expect(copy.toValue as? Int) == 30
    expect(copy.duration) == 3
    expect(copy.delegate) == nil

    // then: an animation of something else has no copies
    expect(CABasicAnimation(keyPath: "bounds.size").cornerCopies()) == []
    expect(CATransition().cornerCopies()) == []
  }

  func test_cornerCopies_expansion() throws {
    // given: a corner radius animation, and one that adds up
    let animation = CABasicAnimation(keyPath: "cornerRadius")
    animation.fromValue = 0
    animation.toValue = 20
    let additiveAnimation = try unwrap(animation.copy() as? CABasicAnimation)
    additiveAnimation.isAdditive = true

    // when: copied for a layer that extends past the edges
    let copy = try unwrap(animation.cornerCopies(expansion: 2).first as? CABasicAnimation)
    let additiveCopy = try unwrap(additiveAnimation.cornerCopies(expansion: 2).first as? CABasicAnimation)

    // then: the radius is larger by the expansion, an offset isn't
    expect(copy.fromValue as? CGFloat) == 2
    expect(copy.toValue as? CGFloat) == 22
    expect(additiveCopy.fromValue as? CGFloat) == 0
    expect(additiveCopy.toValue as? CGFloat) == 20
  }

  func test_cornerCopies_group() throws {
    // given: a group with a corner radius animation and another animation
    let group = CAAnimationGroup()
    group.duration = 3
    group.animations = [CABasicAnimation(keyPath: "bounds.size"), CABasicAnimation(keyPath: "cornerRadius")]

    // when: making copies
    let copies = group.cornerCopies()

    // then: it's a group with only the corner radius animation
    expect(copies.count) == 1
    let copy = try (copies.first as? CAAnimationGroup).unwrap()
    expect(copy.duration) == 3
    expect(copy.animations?.compactMap { ($0 as? CAPropertyAnimation)?.keyPath }) == ["cornerRadius"]
  }

  private func copies(of animation: CABasicAnimation) throws -> (position: CABasicAnimation, size: CABasicAnimation) {
    let copies = animation.fullSizeCopies(bounds: bounds, anchorPoint: anchorPoint).compactMap { $0 as? CABasicAnimation }
    expect(copies.count) == 2
    return try (copies.first.unwrap(), copies.last.unwrap())
  }

  private class Delegate: NSObject, CAAnimationDelegate {}
}
