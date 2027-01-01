//
//  CALayer+SizedPathAnimationTests.swift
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

import ChouTi
@_spi(Private) import ComposeUI

import ChouTiTest

@testable import ChouTiUI

class CALayer_SizedPathAnimationTests: XCTestCase {

  private var layer: CALayer!

  override func setUp() {
    super.setUp()

    layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
  }

  override func tearDown() {
    layer = nil
    super.tearDown()
  }

  // MARK: - Copy

  func test_copy_keepsTiming() throws {
    // given: a size animation with a timing and a delegate
    let animation = CASpringAnimation(keyPath: "bounds.size")
    animation.fromValue = CGSize(width: 100, height: 50)
    animation.toValue = CGSize(width: 200, height: 100)
    animation.damping = 7
    animation.duration = 3
    animation.beginTime = 5
    animation.fillMode = .both
    animation.delegate = Delegate()

    // then: the path has a copy of it, without the delegate
    let copy = try (pathAnimation([animation], at: 5) as? CASpringAnimation).unwrap()
    expect(copy.keyPath) == "path"
    expect(self.sizes(of: copy)) == [CGSize(width: 100, height: 50), CGSize(width: 200, height: 100)]
    expect(copy.damping) == 7
    expect(copy.duration) == 3
    expect(copy.beginTime) == 5
    expect(copy.fillMode) == .both
    expect(copy.delegate) == nil
    expect(animation.keyPath) == "bounds.size"
  }

  func test_copy_keyPaths() throws {
    let animations: [(CAPropertyAnimation, [CGSize])] = [
      (basic("bounds", CGRect(x: 5, y: 5, width: 10, height: 20), CGRect(x: 0, y: 0, width: 30, height: 40)), [CGSize(width: 10, height: 20), CGSize(width: 30, height: 40)]),
      (basic("bounds.size", CGSize(width: 10, height: 20), CGSize(width: 30, height: 40)), [CGSize(width: 10, height: 20), CGSize(width: 30, height: 40)]),
      (basic("bounds.size.width", 10, 30), [CGSize(width: 10, height: 100), CGSize(width: 30, height: 100)]),
      (basic("bounds.size.height", 20, 40), [CGSize(width: 200, height: 20), CGSize(width: 200, height: 40)]),
      (keyframes("bounds.size.width", [10, 50, 30]), [CGSize(width: 10, height: 100), CGSize(width: 50, height: 100), CGSize(width: 30, height: 100)]),
    ]
    for (animation, expectedSizes) in animations {
      let copy = try (pathAnimation([animation], at: 1000)).unwrap()
      expect(type(of: copy) == type(of: animation)) == true
      expect(self.sizes(of: copy), animation.keyPath) == expectedSizes
    }
  }

  func test_copy_additive() throws {
    // given: additive animations, whose values are offsets from the layer's size
    let animations: [CAPropertyAnimation] = [
      basic("bounds", CGRect(x: 0, y: 0, width: -50, height: 0), CGRect.zero),
      basic("bounds.size", CGSize(width: -50, height: 0), CGSize.zero),
      basic("bounds.size.width", -50, 0),
    ]
    for animation in animations {
      animation.isAdditive = true

      // then: the path goes through the sizes that they give
      let copy = try (pathAnimation([animation], at: 1000) as? CABasicAnimation).unwrap()
      expect(copy.isAdditive) == false
      expect(self.sizes(of: copy), animation.keyPath) == [CGSize(width: 150, height: 100), CGSize(width: 200, height: 100)]
    }

    let height = basic("bounds.size.height", -50, 0)
    height.isAdditive = true
    expect(try self.sizes(of: self.pathAnimation([height], at: 1000).unwrap())) == [CGSize(width: 200, height: 50), CGSize(width: 200, height: 100)]
  }

  func test_copy_group() throws {
    // given: a group with an animation of the size, and one of something else
    let group = CAAnimationGroup()
    group.animations = [basic("opacity", 0, 1), basic("bounds.size.width", 100, 200)]
    group.duration = 2
    group.beginTime = 1000
    group.delegate = Delegate()

    // then: the path has a copy of the group, with only the size's
    let copy = try (pathAnimation([group], at: 1000) as? CAAnimationGroup).unwrap()
    expect(copy.duration) == 2
    expect(copy.delegate) == nil
    expect(copy.animations?.count) == 1
    expect(try self.sizes(of: copy.animations.unwrap()[0])) == [CGSize(width: 100, height: 100), CGSize(width: 200, height: 100)]
  }

  func test_copy_endless() throws {
    // given: an animation that never ends
    let animation = basic("bounds.size.width", 100, 200)
    animation.repeatCount = .infinity
    animation.autoreverses = true

    // then: the path has a copy of it
    let copy = try (pathAnimation([animation], at: 1000) as? CABasicAnimation).unwrap()
    expect(copy.repeatCount) == .infinity
    expect(copy.autoreverses) == true
  }

  // MARK: - Keyframes

  func test_keyframes_manyAnimations() {
    // given: resizes that are each interrupted by the next one
    let animations = (0 ..< 9).map { _ in
      let animation = basic("bounds.size.width", -10, 0)
      animation.isAdditive = true
      return animation
    }

    // then: the path has keyframes for some of them, but not when there are too many
    expect(self.pathAnimation(Array(animations.dropLast()), at: 1000) is CAKeyframeAnimation) == true
    expect(self.pathAnimation(animations, at: 1000)) == nil
  }

  func test_keyframes_negativeValues() throws {
    // given: a growing resize whose layer is made small right away, and keyframes that are below zero for a moment
    let growing = basic("bounds.size.width", -300, 0)
    growing.isAdditive = true
    let dipping = keyframes("bounds.size.width", [100, 100, -50, 100, 100])
    dipping.keyTimes = [0, 0.501, 0.502, 0.503, 1]
    layer.bounds.size.width = 50

    for animation in [growing, dipping] {
      // when: the path is made
      var sizes: [CGSize] = []
      let pathAnimation = pathAnimation([animation], at: 1000) { size in
        sizes.append(size)
        return CGPath(rect: CGRect(origin: .zero, size: CGSize(width: abs(size.width), height: abs(size.height))), transform: nil)
      }

      // then: it has keyframes for the positive sizes that the layer shows
      expect(pathAnimation is CAKeyframeAnimation) == true
      expect((pathAnimation as? CAKeyframeAnimation)?.values?.count ?? 0) > 5
      expect(sizes.contains { $0.width < 0 || $0.height < 0 }) == false
    }
  }

  func test_keyframes_springPastZero() throws {
    // given: a layer that shrinks to nothing with a spring that goes past it
    layer.bounds.size.width = 0
    let animation = CASpringAnimation(keyPath: "bounds.size.width")
    animation.stiffness = 200
    animation.damping = 14
    animation.fromValue = 200
    animation.toValue = 0
    animation.duration = 0.9
    animation.beginTime = 1000

    // when: the width is on the other side of zero
    let size = try layer.animatedSize(at: 1000.23, animations: [animation], commitTime: 1000).unwrap()
    expect(size.width) > 30

    // then: the path has the positive width that Core Animation shows, instead of a copy that goes negative
    let pathAnimation = try (pathAnimation([animation], at: 1000) as? CAKeyframeAnimation).unwrap()
    expect(self.width(of: pathAnimation, at: 1000.23)).to(beApproximatelyEqual(to: size.width, within: 0.1))
  }

  func test_keyframes_springPastZero_backwards() throws {
    // given: a spring that shrinks to almost nothing and swings below zero, played backwards
    let animation = CASpringAnimation(keyPath: "bounds.size.width")
    animation.stiffness = 100
    animation.damping = 4
    animation.fromValue = 100
    animation.toValue = 10
    animation.duration = 2
    animation.beginTime = 1000
    animation.speed = -1

    // when: the width is on the other side of zero
    let sizes = layer.animatedSizes(animations: [animation], commitTime: 1000)
    let time = try stride(from: 1000, through: 1002, by: 0.01).min { (sizes($0)?.width ?? 0) < (sizes($1)?.width ?? 0) }.unwrap()
    let width = try sizes(time).unwrap().width
    expect(width) < -10

    // then: the path has the positive width that Core Animation shows, instead of a copy that goes negative
    let pathAnimation = try (pathAnimation([animation], at: 1000) as? CAKeyframeAnimation).unwrap()
    expect(self.width(of: pathAnimation, at: time)).to(beApproximatelyEqual(to: -width, within: 0.1))
  }

  func test_keyframes_pathNotInProportion() throws {
    // given: a shape whose corners change with the size
    let animation = basic("bounds.size.width", 20, 200)

    // then: the path has keyframes, each the shape for the size at its time
    let pathAnimation = try (pathAnimation([animation], at: 1000, sizedPath: { Capsule().path(in: CGRect(origin: .zero, size: $0)) }) as? CAKeyframeAnimation).unwrap()
    expect(pathAnimation.beginTime) == 1000
    expect(pathAnimation.duration).to(beApproximatelyEqual(to: 1, within: 1e-6))
    expect(pathAnimation.isRemovedOnCompletion) == true
    let index = try pathAnimation.keyTimes.unwrap().firstIndex { $0.doubleValue >= 0.25 }.unwrap()
    let path = try pathAnimation.values.unwrap()[index] as! CGPath // swiftlint:disable:this force_cast
    expect(path.boundingBoxOfPath.width).to(beApproximatelyEqual(to: 65, within: 1.6))
    expect(path.pathElements()) == Capsule().path(in: CGRect(x: 0, y: 0, width: path.boundingBoxOfPath.width, height: 100)).pathElements()
  }

  func test_keyframes_sum() throws {
    // given: an additive resize, interrupted half way by another one that takes twice as long
    let first = basic("bounds.size.width", -100, 0)
    first.isAdditive = true
    let second = basic("bounds.size.width", 60, 0)
    second.isAdditive = true
    second.beginTime = 1000.5
    second.duration = 2

    // then: the path's keyframes are at the sum of both
    let animation = try pathAnimation([first, second], at: 1000.5).unwrap()
    expect(self.width(of: animation, at: 1000.5)) == 200 - 50 + 60
    expect(self.width(of: animation, at: 1000.75)).to(beApproximatelyEqual(to: 200 - 25 + 52.5, within: 0.01))
    expect(self.width(of: animation, at: 1001)).to(beApproximatelyEqual(to: 200 + 45, within: 0.01))
    expect(self.width(of: animation, at: 1002)).to(beApproximatelyEqual(to: 200 + 15, within: 0.01))
    expect(self.width(of: animation, at: 1002.5)) == 200
    expect(animation.isRemovedOnCompletion) == true
  }

  func test_keyframes_uncommitted() throws {
    // given: a resize interrupted by one that isn't committed yet
    let first = basic("bounds.size.width", 0, 100)
    let second = basic("bounds.size.width", 60, 0)
    second.isAdditive = true
    second.beginTime = 0

    // then: the second one begins now, on top of the first
    let animation = try pathAnimation([first, second], at: 1000.5).unwrap()
    expect(self.width(of: animation, at: 1000.5)) == 50 + 60
    expect(self.width(of: animation, at: 1000.75)).to(beApproximatelyEqual(to: 75 + 45, within: 0.01))
  }

  func test_keyframes_allUncommitted() throws {
    // given: animations of the width and the height that aren't committed yet
    let width = basic("bounds.size.width", 100, 200)
    width.beginTime = 0
    let height = basic("bounds.size.height", 50, 100)
    height.beginTime = 0

    // then: the path's animation begins at the commit with them
    let animation = try pathAnimation([width, height], at: 1000).unwrap()
    expect(animation.beginTime) == 0
    expect(self.sizes(of: animation).first) == CGSize(width: 100, height: 50)
    expect(self.sizes(of: animation).last) == CGSize(width: 200, height: 100)
  }

  func test_keyframes_jump() throws {
    // given: an animation that ends away from the layer's size, during another one
    let first = basic("bounds.size.width", 100, 120)
    let second = basic("bounds.size.width", 10, 0)
    second.isAdditive = true
    second.duration = 2

    // then: the path jumps when it ends
    let animation = try pathAnimation([first, second], at: 1000).unwrap()
    expect(self.width(of: animation, at: 1000.9999)).to(beApproximatelyEqual(to: 125, within: 0.01))
    expect(self.width(of: animation, at: 1001.0001)).to(beApproximatelyEqual(to: 205, within: 0.01))
  }

  func test_keyframes_jumpInside() throws {
    // given: a resize that jumps between its values, with another one over it
    let discrete = keyframes("bounds.size.width", [100, 200, 150])
    discrete.calculationMode = .discrete
    discrete.keyTimes = [0, 0.4567, 0.7, 1]
    let other = basic("bounds.size.width", 10, 0)
    other.isAdditive = true

    // then: the path jumps with it
    let animation = try pathAnimation([discrete, other], at: 1000).unwrap()
    expect(self.width(of: animation, at: 1000.4566)).to(beApproximatelyEqual(to: 105.43, within: 0.1))
    expect(self.width(of: animation, at: 1000.4568)).to(beApproximatelyEqual(to: 205.43, within: 0.1))
  }

  func test_keyframes_otherSegments() throws {
    // given: a shape with other segments from a width on
    let sizedPath = { (size: CGSize) in
      size.width < 150.3 ? CGPath(rect: CGRect(origin: .zero, size: size), transform: nil) : CGPath(ellipseIn: CGRect(origin: .zero, size: size), transform: nil)
    }

    // then: the path doesn't go from one to the other, it jumps
    let animation = try (pathAnimation([basic("bounds.size.width", 100, 200)], at: 1000, sizedPath: sizedPath) as? CAKeyframeAnimation).unwrap()
    let points = try animation.values.unwrap().map { PathPoints($0 as! CGPath) } // swiftlint:disable:this force_cast
    let keyTimes = try animation.keyTimes.unwrap()
    let changes = points.indices.dropFirst().filter { !points[$0].hasSameSegments(as: points[$0 - 1]) }
    expect(changes.count) == 1
    expect(keyTimes[changes[0]]) == keyTimes[changes[0] - 1]
    expect(keyTimes[changes[0]].doubleValue).to(beApproximatelyEqual(to: 0.503, within: 1e-4))
  }

  func test_keyframes_overlappingResizes_accuracy() throws {
    let timings: [AnimationTiming] = [
      .easeInEaseOut(duration: 0.3),
      .easeInEaseOut(duration: 1),
      .spring(dampingRatio: 0.5, response: 0.6),
      .spring(dampingRatio: 1, response: 0.5),
      .spring(dampingRatio: 0.5, response: 0.6, speed: 0.2),
    ]
    for timing in timings {
      // taps that are not on a frame, at many places between two frames
      for gap in stride(from: 0.0503, through: 0.4, by: 0.0117) {
        // given: a layer that was resized back and forth, each time before the last resize had ended
        let now: TimeInterval = 1000
        let animations = (0 ..< 6).map { index -> CABasicAnimation in
          let isGrowing = index.isMultiple(of: 2)
          let animation = CABasicAnimation.makeAnimation(timing)
          animation.keyPath = "bounds.size"
          animation.fromValue = CGSize(width: isGrowing ? -200 : 200, height: isGrowing ? -180 : 180)
          animation.toValue = CGSize.zero
          animation.isAdditive = true
          animation.beginTime = now - TimeInterval(5 - index) * gap
          return animation
        }
        layer.bounds.size = CGSize(width: 200, height: 120)
        let sizes = layer.animatedSizes(animations: animations, commitTime: now)

        // when: the path is made after the last one
        let pathAnimation = layer.sizedPathAnimation(of: animations, at: now) { CGPath(rect: CGRect(origin: .zero, size: $0), transform: nil) }
        let keyframes = try unwrap(pathAnimation as? CAKeyframeAnimation)

        // then: it's at the layer's size, except for the moment that a jump takes
        let end = animations.map { $0.lastChangeTime(ifUncommitted: now) }.max() ?? now
        let jumps = animations.flatMap { [$0.beginTime, $0.lastChangeTime(ifUncommitted: now)] }
        let shownWidths = widths(of: keyframes, at: stride(from: now, to: end, by: 1 / 997).filter { time in !jumps.contains { abs($0 - time) < 1e-4 } })
        for (time, width) in shownWidths {
          let expectedWidth = try unwrap(sizes(time)).width
          expect(width, "\(timing) \(gap) \(time)").to(beApproximatelyEqual(to: abs(expectedWidth), within: 0.2))
        }
      }
    }
  }

  func test_keyframes_pointsJump() throws {
    // given: a shape that arranges its points in another way from some size on, with the same segments
    let sizedPath: (CGSize) -> CGPath = { size in
      let inset: CGFloat = size.width < 150.3 ? 0 : 10
      return CGPath(rect: CGRect(x: inset, y: 0, width: size.width - 2 * inset, height: size.height), transform: nil)
    }

    // when: it goes through that size
    let animation = try (pathAnimation([basic("bounds.size.width", 100, 200)], at: 1000, sizedPath: sizedPath) as? CAKeyframeAnimation).unwrap()

    // then: the points jump at that size within a frame, they don't move there over a few frames
    expect(self.width(of: animation, at: 1000.5)).to(beApproximatelyEqual(to: 150, within: 0.01))
    expect(self.width(of: animation, at: 1000.5084)).to(beApproximatelyEqual(to: 130.84, within: 0.01))
  }

  func test_keyframes_shortPulse() throws {
    // given: a width that gets larger and back to its value within two frames, and a height that animates along with it
    let width = CAKeyframeAnimation(keyPath: "bounds.size.width")
    width.values = [100, 100, 200, 100, 100]
    width.keyTimes = [0, 0.2, NSNumber(value: 25.0 / 120), NSNumber(value: 26.0 / 120), 1]
    width.beginTime = 1000
    width.duration = 1

    // when: the path is made
    let animation = try (pathAnimation([width, basic("bounds.size.height", 50, 100)], at: 1000) as? CAKeyframeAnimation).unwrap()

    // then: it gets as wide as the layer
    expect(self.width(of: animation, at: 1000 + 25.0 / 120)).to(beApproximatelyEqual(to: 200, within: 0.1))
  }

  func test_keyframes_numberOfPaths() throws {
    let paths: [(CGRect) -> CGPath] = [
      { CGPath(ellipseIn: $0, transform: nil) },
      { CGPath(ellipseIn: $0.insetBy(dx: 10, dy: 10), transform: nil) }, // has no finite points when it's smaller than the inset
      { CGPath(rect: CGRect(x: 0, y: 0, width: $0.width.rounded(), height: $0.height.rounded()), transform: nil) },
    ]
    for (index, path) in paths.enumerated() {
      // given: a layer that shrinks to nothing while its width still animates
      var pathCount = 0
      let animations = [basic("bounds.size.width", 100, 200), basic("bounds.size.height", 60, 0)]

      // when: the path is made
      let animation = pathAnimation(animations, at: 1000) { size in
        pathCount += 1
        return path(CGRect(origin: .zero, size: size))
      }

      // then: there isn't more than one path for each frame, and a few where the path gets other segments
      expect(animation, "\(index)") != nil
      expect(pathCount, "\(index)") < 150
    }
  }

  func test_keyframes_kept() throws {
    // given: a paused animation, and one that runs over it
    let paused = basic("bounds.size.width", 100, 200)
    paused.speed = 0
    paused.timeOffset = 0.5
    let running = basic("bounds.size.width", 20, 0)
    running.isAdditive = true

    // then: the path stays at the paused size after the other one ends
    let animation = try pathAnimation([paused, running], at: 1000).unwrap()
    expect(self.width(of: animation, at: 1000)) == 170
    expect(self.width(of: animation, at: 1001)) == 150
    expect(animation.isRemovedOnCompletion) == false
    expect(animation.fillMode) == .forwards
  }

  func test_keyframes_midResize() throws {
    // given: overlapping resizes that began a while ago
    let first = basic("bounds.size.width", 100, 200)
    let second = basic("bounds.size.width", 10, 0)
    second.isAdditive = true

    // then: the path has keyframes from their begin on, so that the layer can be paused and scrubbed back
    let animation = try pathAnimation([first, second], at: 1000.75).unwrap()
    expect(animation.beginTime) == 1000
    expect(self.width(of: animation, at: 1000.25)).to(beApproximatelyEqual(to: 132.5, within: 0.01))
    expect(self.width(of: animation, at: 1000.75)).to(beApproximatelyEqual(to: 177.5, within: 0.01))

    // when: the first one ended long ago, and stays on the layer
    first.beginTime = 100
    first.isRemovedOnCompletion = false
    first.fillMode = .forwards
    let otherAnimation = try pathAnimation([first, second], at: 1000.75).unwrap()

    // then: the keyframes don't go back to it
    expect(otherAnimation.beginTime) == 1000
    expect(self.width(of: otherAnimation, at: 1000.75)).to(beApproximatelyEqual(to: 202.5, within: 0.01))

    // when: the layer is paused after the end of resizes that stay
    layer.speed = 0
    layer.timeOffset = 1002
    first.beginTime = 1000
    second.isRemovedOnCompletion = false

    // then: it can be scrubbed back too
    try expect(pathAnimation([first, second], at: 1002).unwrap().beginTime) == 1000
  }

  func test_keyframes_longResizes() throws {
    // given: a resize of 8 seconds, interrupted by another one
    let first = basic("bounds.size.width", 100, 200)
    first.duration = 8
    let second = basic("bounds.size.width", 10, 0)
    second.isAdditive = true
    second.duration = 8
    second.beginTime = 1005

    // then: the time that has passed doesn't count towards the longest time to make keyframes for
    let animation = try pathAnimation([first, second], at: 1005).unwrap()
    expect(animation.beginTime).to(beApproximatelyEqual(to: 1003, within: 1e-6))
    expect(self.width(of: animation, at: 1006)).to(beApproximatelyEqual(to: 175 + 8.75, within: 0.01))

    // when: the layer is paused
    layer.speed = 0
    layer.timeOffset = 1005

    // then: it does, since the layer can be scrubbed back
    expect(self.pathAnimation([first, second], at: 1005)) == nil
  }

  func test_keyframes_delayed() throws {
    // given: a resize that begins at an offset from its commit, as UIKit delays it
    let animation = basic("bounds.size.width", 20, 200)
    animation.beginTime = 0.5
    animation.fillMode = .both
    animation.setValue("relative", forKey: "beginTimeMode")

    // then: the path begins at the commit, and waits for the delay
    let pathAnimation = try pathAnimation([animation], at: 1000, sizedPath: { Capsule().path(in: CGRect(origin: .zero, size: $0)) }).unwrap()
    expect(pathAnimation.beginTime) == 0
    expect(pathAnimation.duration).to(beApproximatelyEqual(to: 1.5, within: 1e-6))
    expect(self.width(of: pathAnimation, at: 0.4)).to(beApproximatelyEqual(to: 20, within: 0.01))
    expect(self.width(of: pathAnimation, at: 1)).to(beApproximatelyEqual(to: 110, within: 0.1))
  }

  // MARK: - None

  func test_none() {
    // paced keyframes can't be evaluated
    let paced = keyframes("bounds.size.width", [10, 50, 30])
    paced.calculationMode = .paced
    expect(self.pathAnimation([paced], at: 1000)) == nil

    // overlapping animations that take too long
    let endless = basic("bounds.size.width", 100, 200)
    endless.repeatCount = .infinity
    expect(self.pathAnimation([endless, self.basic("bounds.size.width", 100, 200)], at: 1000)) == nil
  }

  func test_paused_cornersTakeHalfOfSize() throws {
    // given: a resize paused half way, that begins at a size where the corners take half of it
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.fromValue = CGSize(width: 10, height: 10)
    animation.toValue = CGSize(width: 200, height: 100)
    animation.duration = 1
    animation.speed = 0
    animation.timeOffset = 0.5
    layer.add(animation, forKey: "size")

    // then: it isn't a copy, whose corners would be too small
    let pathAnimation = try layer.sizedPathAnimation(of: [animation], at: 0) { size in
      let radius = min(20, size.width / 2, size.height / 2)
      return CGPath(roundedRect: CGRect(origin: .zero, size: size), cornerWidth: radius, cornerHeight: radius, transform: nil)
    }.unwrap()
    expect(pathAnimation is CAKeyframeAnimation) == true
  }

  // MARK: - Helpers

  private func pathAnimation(_ animations: [CAAnimation], at now: TimeInterval, sizedPath: ((CGSize) -> CGPath)? = nil) -> CAAnimation? {
    layer.removeAllAnimations()
    for (index, animation) in animations.enumerated() {
      layer.add(animation, forKey: "\(index)")
    }
    return layer.sizedPathAnimation(of: layer.sizeAnimations(), at: now, sizedPath: sizedPath ?? { CGPath(rect: CGRect(origin: .zero, size: $0), transform: nil) })
  }

  /// Returns a linear animation that takes 1 second.
  private func basic(_ keyPath: String, _ from: Any, _ to: Any) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: keyPath)
    animation.fromValue = from
    animation.toValue = to
    animation.duration = 1
    animation.beginTime = 1000
    return animation
  }

  private func keyframes(_ keyPath: String, _ values: [Any]) -> CAKeyframeAnimation {
    let animation = CAKeyframeAnimation(keyPath: keyPath)
    animation.values = values
    animation.duration = 1
    animation.beginTime = 1000
    return animation
  }

  /// Returns the sizes that a path animation of rectangles goes through.
  private func sizes(of animation: CAAnimation) -> [CGSize] {
    let values = (animation as? CABasicAnimation).map { [$0.fromValue, $0.toValue].compactMap { $0 } } ?? (animation as? CAKeyframeAnimation)?.values ?? []
    return values.map { ($0 as! CGPath).boundingBoxOfPath.size } // swiftlint:disable:this force_cast
  }

  /// Returns the widths that keyframes of rectangles show at increasing times.
  private func widths(of animation: CAKeyframeAnimation, at times: [TimeInterval]) -> [(time: TimeInterval, width: CGFloat)] {
    let keyTimes = (animation.keyTimes ?? []).map { animation.beginTime + $0.doubleValue * animation.duration }
    let widths = sizes(of: animation).map(\.width)
    var next = 1
    return times.map { time in
      while next < keyTimes.count - 1, keyTimes[next] < time {
        next += 1
      }
      let fraction = (time - keyTimes[next - 1]) / (keyTimes[next] - keyTimes[next - 1])
      return (time, widths[next - 1] + (widths[next] - widths[next - 1]) * min(1, max(0, fraction)))
    }
  }

  /// Returns the width that keyframes of rectangles show at a time.
  private func width(of animation: CAAnimation, at time: TimeInterval) -> CGFloat? {
    guard let animation = animation as? CAKeyframeAnimation, let keyTimes = animation.keyTimes?.map(\.doubleValue) else {
      return nil
    }
    let progress = (time - animation.beginTime) / animation.duration
    let widths = sizes(of: animation).map(\.width)
    guard let next = keyTimes.firstIndex(where: { $0 > progress }), next > 0 else {
      return progress <= 0 ? widths.first : widths.last
    }
    let fraction = (progress - keyTimes[next - 1]) / (keyTimes[next] - keyTimes[next - 1])
    return widths[next - 1] + (widths[next] - widths[next - 1]) * fraction
  }
}

private final class Delegate: NSObject, CAAnimationDelegate {}
