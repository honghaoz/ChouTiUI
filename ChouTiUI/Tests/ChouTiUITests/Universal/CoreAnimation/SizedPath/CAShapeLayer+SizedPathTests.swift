//
//  CAShapeLayer+SizedPathTests.swift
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

class CAShapeLayer_SizedPathTests: XCTestCase {

  private var window: TestWindow!
  private var layer: CAShapeLayer!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    window.orderInOffScreen()
    layer = CAShapeLayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    window.layer.addSublayer(layer)
    layer.sizedPath = Self.sizedPath
    wait(timeout: 0.05)
  }

  override func tearDown() {
    window.orderOutOffScreen()
    window = nil
    layer = nil
    super.tearDown()
  }

  // MARK: - At Rest

  func test_path() {
    // given: a layer with a path for its size
    expect(self.layer.path) == Self.sizedPath(CGSize(width: 200, height: 100))

    // when: the size changes
    layer.bounds.size.width = 300

    // then: the path follows right away, at rest
    expect(self.layer.path) == Self.sizedPath(CGSize(width: 300, height: 100))
    expect(self.layer.animationKeys()) == nil

    // when: it gets another path
    let ellipse = { (size: CGSize) in CGPath(ellipseIn: CGRect(origin: .zero, size: size), transform: nil) }
    layer.sizedPath = ellipse

    // then: it has the new path
    expect(self.layer.path) == ellipse(CGSize(width: 300, height: 100))
  }

  func test_nil() {
    // given: a layer in the middle of a resize
    layer.bounds.size.width = 300
    layer.add(sizeAnimation(from: 200, to: 300), forKey: "size")
    wait(timeout: 0.05)
    expect(self.layer.animation(forKey: "sizedPath")) != nil

    // when: it no longer has a path for its size
    layer.sizedPath = nil

    // then: the path stays where it is
    expect(self.layer.sizedPath == nil) == true
    expect(self.layer.animation(forKey: "sizedPath")) == nil
    layer.bounds.size.width = 400
    expect(self.layer.path) == Self.sizedPath(CGSize(width: 300, height: 100))
  }

  func test_released() {
    // given: a layer with a path for its size, in the middle of a resize
    weak var weakLayer: CAShapeLayer?
    autoreleasepool {
      let layer = CAShapeLayer()
      layer.sizedPath = Self.sizedPath
      layer.add(sizeAnimation(from: 200, to: 300), forKey: "size")
      weakLayer = layer
    }

    // then: nothing keeps it
    expect(weakLayer).toEventually(beNil())
  }

  // MARK: - Resize

  func test_resize() throws {
    layer.bounds.size.width = 300
    layer.add(sizeAnimation(from: 200, to: 300), forKey: "size")
    try expectPathOnScreen()
  }

  func test_resize_interrupted() throws {
    // given: a layer in the middle of a resize
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 300, height: 100), timing: .easeInEaseOut(duration: 1))
    wait(timeout: 0.1)

    // when: it resizes to another size
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 250, height: 300), timing: .easeInEaseOut(duration: 1))

    // then: the path follows both
    try expectPathOnScreen()
  }

  func test_resize_widthAndHeight() throws {
    // given: animations of the width and the height, with their own timings
    let width = CABasicAnimation(keyPath: "bounds.size.width")
    width.fromValue = 100
    width.duration = 1
    let height = CABasicAnimation(keyPath: "bounds.size.height")
    height.fromValue = 300
    height.duration = 2
    layer.add(width, forKey: "width")
    layer.add(height, forKey: "height")

    try expectPathOnScreen()
  }

  func test_resize_keyframes() throws {
    let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
    animation.values = [100, 400, 200]
    animation.duration = 1
    layer.add(animation, forKey: "size")
    try expectPathOnScreen()
  }

  func test_resize_beginTimesKnownAfterCommit() throws {
    // given: a layer in the middle of an additive resize
    let animation = sizeAnimation(from: -200, to: 0)
    animation.isAdditive = true
    layer.add(animation, forKey: "size")
    wait(timeout: 0.1)

    // when: another one begins, in a commit that takes long
    animation.fromValue = 100
    layer.add(animation, forKey: "other")
    layer.layoutIfNeeded()
    Thread.sleep(forTimeInterval: 0.1)
    wait(timeout: 0.1)

    // then: the path's keyframes are made again, for when the animations are known to begin
    try expectPathOnScreen()
  }

  func test_resize_cancelled() {
    // given: a layer in the middle of a resize
    layer.bounds.size.width = 300
    layer.add(sizeAnimation(from: 200, to: 300), forKey: "size")
    wait(timeout: 0.05)

    // when: it's cancelled
    layer.removeAnimation(forKey: "size")
    wait(timeout: 0.05)

    // then: the path is at rest too
    expect(self.layer.animationKeys()) == nil
    expect(self.layer.path) == Self.sizedPath(CGSize(width: 300, height: 100))
  }

  func test_resize_changedMidResize() throws {
    // given: a layer in the middle of a resize
    layer.bounds.size.width = 300
    let animation = sizeAnimation(from: 200, to: 300)
    // without a begin time, a busy system can begin it later than it tells
    animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil)
    layer.add(animation, forKey: "size")
    wait(timeout: 0.05)

    // when: it gets another path
    layer.sizedPath = { size in CGPath(rect: CGRect(x: 0, y: 0, width: size.width / 2, height: size.height), transform: nil) }
    wait(timeout: 0.05)

    // then: the new path follows the size on screen
    let presentationLayer = try layer.presentation().unwrap()
    try expect(presentationLayer.path.unwrap().boundingBoxOfPath.width).to(beApproximatelyEqual(to: presentationLayer.bounds.width / 2, within: 0.1))
    expect(presentationLayer.bounds.width) < 250
  }

  func test_resize_sizeChangedMidResize() throws {
    // given: a layer in the middle of a resize
    let animation = sizeAnimation(from: -100, to: 0)
    animation.isAdditive = true
    // without a begin time, a busy system can begin it later than it tells
    animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil)
    layer.add(animation, forKey: "size")
    wait(timeout: 0.05)

    // when: the size changes without an animation
    layer.bounds.size.width = 300

    // then: the path follows the sum
    try expectPathOnScreen()
  }

  func test_resize_pausedAndScrubbedBack() throws {
    // given: overlapping resizes
    layer.add(sizeAnimation(from: 20, to: 200), forKey: "first")
    wait(timeout: 0.2)
    let second = sizeAnimation(from: -10, to: 0)
    second.isAdditive = true
    layer.add(second, forKey: "second")
    wait(timeout: 0.1)

    // when: the layer is paused before the second one
    layer.speed = 0
    layer.timeOffset = try layer.animation(forKey: "first").unwrap().beginTime + 0.1

    // then: the path is at the size there
    try expectPathOnScreen()
    try expect(layer.presentation().unwrap().bounds.width).to(beApproximatelyEqual(to: 38, within: 0.5))
  }

  func test_resize_pausedAtZero() throws {
    // given: a layer that is paused at the time 0, with overlapping resizes
    layer.speed = 0
    layer.timeOffset = 0
    let first = sizeAnimation(from: 20, to: 200)
    first.fillMode = .both
    first.isRemovedOnCompletion = false
    layer.add(first, forKey: "first")
    let second = sizeAnimation(from: -10, to: 0)
    second.isAdditive = true
    layer.add(second, forKey: "second")
    wait(timeout: 0.05)

    // when: the layer is scrubbed, and laid out again
    layer.timeOffset = 0.5
    layer.setNeedsLayout()

    // then: the path is at the size there
    try expectPathOnScreen()
    try expect(layer.presentation().unwrap().bounds.width).to(beApproximatelyEqual(to: 105, within: 0.5))
  }

  #if canImport(UIKit)
  func test_resize_viewAnimation_delayed() throws {
    // given: views with a shape whose path is in proportion to the size, and one whose path isn't
    let shapes: [any Shape] = [Rectangle(), Capsule()]
    let views = shapes.map { shape in
      let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
      window.addSubview(view)
      view.layer.shape = shape
      return view
    }
    wait(timeout: 0.05)

    // when: the size animates after a delay
    UIView.animate(withDuration: 2, delay: 0.5, options: .curveLinear) {
      views.forEach { $0.frame.size = CGSize(width: 200, height: 50) }
    }

    // then: the masks are as big as the views, before the animation begins and while it runs
    for (time, widths) in [(0.05, 100.0 ... 100), (1.45, 101 ... 199)] {
      wait(timeout: time)
      for view in views {
        let width = try view.layer.presentation().unwrap().bounds.width
        let path = try (view.layer.mask as? CAShapeLayer).unwrap().presentation().unwrap().path.unwrap()
        expect(path.boundingBoxOfPath.width).to(beApproximatelyEqual(to: width, within: 0.5))
        expect(widths.contains(width)) == true
      }
    }
  }
  #endif

  func test_resize_transactionTimingFunction() throws {
    // when: the width and the height animate in a transaction that has a timing function
    CATransaction.begin()
    CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeIn))
    layer.add(sizeAnimation(from: 0, to: 200), forKey: "width")
    let height = sizeAnimation(from: 0, to: 100)
    height.keyPath = "bounds.size.height"
    layer.add(height, forKey: "height")
    layer.layoutIfNeeded()

    // then: it isn't in the keyframes twice
    try expect(layer.animation(forKey: "width").unwrap().timingFunction) != nil
    try expect(layer.animation(forKey: "sizedPath").unwrap().timingFunction) == nil
    CATransaction.commit()
    try expectPathOnScreen()
  }

  func test_resize_frozen() throws {
    // given: a layer whose time stands still at zero, where animations have no begin time after the commit either
    layer.speed = 0
    var layoutCount = 0
    layer.onLayoutSublayers { _ in layoutCount += 1 }

    // when: its size and its path animate
    layer.animateSizedPath(to: { CGPath(rect: CGRect(x: 0, y: 0, width: $0.width / 2, height: $0.height), transform: nil) }, timing: .linear(duration: 1))
    layer.add(sizeAnimation(from: 100, to: 200), forKey: "size")
    wait(timeout: 0.2)

    // then: it isn't laid out over and over
    expect(layoutCount) < 4
  }

  // MARK: - Animate

  func test_animateSizedPath_noSizedPath() throws {
    // given: a layer without a sized path
    let layer = CAShapeLayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.bounds.size = CGSize(width: 100, height: 50)

    // when: it animates to one
    layer.animateSizedPath(to: Self.sizedPath, timing: .linear(duration: 1))

    // then: it has the path
    expect(layer.path?.pathElements()) == Self.sizedPath(layer.bounds.size).pathElements()
    expect(layer.sizedPath) != nil
  }

  func test_animateSizedPath_beginsWithResize() throws {
    // when: the path changes, and a resize without a begin time is added, such as one from UIKit
    layer.animateSizedPath(to: { CGPath(rect: CGRect(x: 0, y: 0, width: $0.width / 2, height: $0.height), transform: nil) }, timing: .linear(duration: 1))
    layer.layoutIfNeeded()
    layer.add(sizeAnimation(from: 100, to: 200), forKey: "size")
    layer.layoutIfNeeded()

    // then: both wait for the commit
    let keys = ["size", "sizedPathProgress", "sizedPath"]
    expect(try? keys.map { try self.layer.animation(forKey: $0).unwrap().beginTime }) == [0, 0, 0]

    // when: they are committed
    wait(timeout: 0.05)

    // then: they begin together
    let beginTimes = try keys.map { try layer.animation(forKey: $0).unwrap().beginTime }
    expect(beginTimes[0]) > 0
    expect(Set(beginTimes).count) == 1

    // when: another change begins after a delay
    layer.animateSizedPath(to: Self.sizedPath, timing: .linear(duration: 1, delay: 5))
    layer.add(sizeAnimation(from: 100, to: 200), forKey: "size")
    layer.layoutIfNeeded()

    // then: it keeps its begin time
    try expect(layer.animation(forKey: "sizedPathProgress").unwrap().beginTime) > beginTimes[0] + 4
  }

  func test_animateSizedPath_liveFrames() {
    // given: a resize that can't be evaluated ahead of time
    let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
    animation.values = [100, 150, 200]
    animation.calculationMode = .paced
    animation.duration = 20
    layer.add(animation, forKey: "size")

    // when: the path changes to one that is half as high
    layer.animateSizedPath(to: { CGPath(rect: CGRect(x: 0, y: 0, width: $0.width, height: $0.height / 2), transform: nil) }, timing: .linear(duration: 20))
    layer.layoutIfNeeded()

    // then: it's the new path right away, which follows the size
    expect(self.layer.animationKeys()) == ["size"]
    expect(self.layer.path?.boundingBoxOfPath.height) == 50
    expect((self.layer.path?.boundingBoxOfPath.width ?? 0) < 150).toEventually(beTrue())

    // when: the resize ends
    layer.removeAnimation(forKey: "size")

    // then: it's at the final size
    expect(self.layer.path?.boundingBoxOfPath).toEventually(beEqual(to: CGRect(x: 0, y: 0, width: 200, height: 50)))
    expect(self.layer.animationKeys()) == nil
  }

  func test_animateSizedPath_interrupted_differentSegmentsForSomeSizes() throws {
    // given: a change from a path that has the segments of a rectangle only at the layer's size
    layer.sizedPath = { size in
      size.width == 200 ? Self.sizedPath(size) : CGPath(ellipseIn: CGRect(origin: .zero, size: size), transform: nil)
    }
    layer.animateSizedPath(to: Self.sizedPath, timing: .linear(duration: 10))
    layer.layoutIfNeeded()

    // when: another change interrupts it, along with a resize
    layer.animateSizedPath(to: Self.sizedPath, timing: .linear(duration: 10))
    layer.bounds.size.width = 300
    layer.add(sizeAnimation(from: 200, to: 300), forKey: "size")
    layer.layoutIfNeeded()

    // then: the new path follows the size
    try expectNewPathInResize(from: 200, to: 300)
  }

  func test_animateSizedPath_interruptedOften() throws {
    // given: a path that a change starts from
    var firstPathCount = 0
    let firstPath = { (size: CGSize) in
      firstPathCount += 1
      return Self.sizedPath(size)
    }
    layer.animateSizedPath(from: firstPath, to: Self.sizedPath, timing: .linear(duration: 10))
    layer.layoutIfNeeded()

    // when: other changes interrupt it, over and over
    for _ in 0 ..< 9 {
      layer.animateSizedPath(to: Self.sizedPath, timing: .linear(duration: 10))
    }
    layer.layoutIfNeeded()

    // then: the last one still starts from the path on screen
    try expect((layer.animation(forKey: "sizedPath") as? CABasicAnimation).unwrap().duration) == 10

    // when: a resize begins
    firstPathCount = 0
    layer.bounds.size.width = 300
    layer.add(sizeAnimation(from: 200, to: 300), forKey: "size")
    layer.layoutIfNeeded()

    // then: the first path isn't made for each keyframe, the new path follows the size
    expect(firstPathCount) == 0
    try expectNewPathInResize(from: 200, to: 300)
  }

  func test_animateSizedPath_afterFinishedChange() throws {
    // given: a paused layer, which keeps a change from a path with other segments after its end
    layer.speed = 0
    layer.timeOffset = 100
    layer.sizedPath = { CGPath(ellipseIn: CGRect(origin: .zero, size: $0), transform: nil) }
    layer.animateSizedPath(to: Self.sizedPath, timing: .linear(duration: 1))
    CATransaction.flush()
    layer.timeOffset = 110

    // when: its path changes again, along with a resize
    layer.animateSizedPath(to: { CGPath(rect: CGRect(x: 0, y: 0, width: $0.width / 2, height: $0.height), transform: nil) }, timing: .linear(duration: 1))
    layer.add(sizeAnimation(from: 100, to: 200), forKey: "size")
    layer.layoutIfNeeded()

    // then: it starts from the last path
    try expect((layer.animation(forKey: "sizedPath") as? CAKeyframeAnimation).unwrap().values.unwrap().count) > 2
    expect(self.layer.animation(forKey: "sizedPathProgress")) != nil
  }

  func test_animateSizedPath_nil() {
    // given: a layer whose path changes
    layer.animateSizedPath(to: Self.sizedPath, timing: .linear(duration: 10))
    layer.layoutIfNeeded()

    // when: it no longer has a path for its size
    layer.sizedPath = nil

    // then: it has no animations left
    expect(self.layer.animationKeys()) == nil
  }

  /// Expects the path to follow a resize without a change on its way.
  ///
  /// - Parameters:
  ///   - from: The width that the resize begins at.
  ///   - to: The width that it ends at.
  private func expectNewPathInResize(from: CGFloat, to: CGFloat) throws {
    let animation = try (layer.animation(forKey: "sizedPath") as? CABasicAnimation).unwrap()
    expect((animation.fromValue as! CGPath).boundingBoxOfPath.width) == from // swiftlint:disable:this force_cast
    expect((animation.toValue as! CGPath).boundingBoxOfPath.width) == to // swiftlint:disable:this force_cast
    expect(animation.duration) == 1
    expect(self.layer.animation(forKey: "sizedPathProgress")) == nil
  }

  // MARK: - Live Frames

  func test_liveFrames() throws {
    // given: a resize that can't be evaluated ahead of time
    let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
    animation.values = [100, 150, 200]
    animation.calculationMode = .paced
    animation.duration = 20
    layer.add(animation, forKey: "size")

    // then: the path follows on each frame
    expect((self.layer.path?.boundingBoxOfPath.width ?? 0) < 150).toEventually(beTrue())
    expect(self.layer.animation(forKey: "sizedPath")) == nil
    let layerWidth = try layer.presentation().unwrap().bounds.width
    try expect(layer.path.unwrap().boundingBoxOfPath.width).to(beApproximatelyEqual(to: layerWidth, within: 2))

    // when: it finishes by itself
    animation.duration = 0.1
    layer.add(animation, forKey: "size")

    // then: the live frames stop
    expect(self.layer.test.liveFrameChangeBlocksCount).toEventually(beEqual(to: 0))
    expect(self.layer.path?.boundingBoxOfPath.width) == 200
    animation.duration = 20
    layer.add(animation, forKey: "size")
    wait(timeout: 0.1)

    // when: it's replaced with one that can
    layer.add(sizeAnimation(from: 100, to: 200), forKey: "size")

    // then: the path has an animation again
    try expectPathOnScreen()
    expect(self.layer.path) == Self.sizedPath(CGSize(width: 200, height: 100))

    // when: it's cancelled
    layer.add(animation, forKey: "size")
    wait(timeout: 0.1)
    layer.removeAllAnimations()

    // then: the path is at the size
    expect(self.layer.path?.boundingBoxOfPath.width).toEventually(beEqual(to: 200))
  }

  func test_liveFrames_manyAnimations() throws {
    // when: resizes are each interrupted by the next one, as in a drag
    for index in 0 ..< 12 {
      layer.bounds.size.width += 10
      let animation = sizeAnimation(from: -10, to: 0)
      animation.isAdditive = true
      animation.duration = 8 // short enough for keyframes
      layer.add(animation, forKey: "size \(index)")
      layer.layoutIfNeeded()
    }
    wait(timeout: 0.2)

    // then: the path follows on each frame
    expect(self.layer.animation(forKey: "sizedPath")) == nil
    let layerWidth = try layer.presentation().unwrap().bounds.width
    expect(layerWidth) < 320
    try expect(layer.path.unwrap().boundingBoxOfPath.width).to(beApproximatelyEqual(to: layerWidth, within: 2))

    // when: the resizes end
    layer.removeAllAnimations()

    // then: the live frames stop
    expect(self.layer.test.liveFrameChangeBlocksCount).toEventually(beEqual(to: 0))
    expect(self.layer.path) == Self.sizedPath(CGSize(width: 320, height: 100))
  }

  func test_liveFrames_pathChanged() {
    // given: a paused resize that can't be evaluated
    layer.add(pausedCurveAnimation(), forKey: "size")
    expect(self.layer.path?.boundingBoxOfPath.width).toEventually(beApproximatelyEqual(to: 150, within: 0.1))

    // when: it gets another path
    layer.sizedPath = { size in CGPath(rect: CGRect(x: 0, y: 0, width: size.width / 2, height: size.height), transform: nil) }
    wait(timeout: 0.1)

    // then: the new path has the size on screen
    expect(self.layer.path?.boundingBoxOfPath.width).to(beApproximatelyEqual(to: 75, within: 0.1))
  }

  func test_liveFrames_sizeChanged() {
    // given: a height resize that can't be evaluated, which is paused
    let animation = pausedCurveAnimation()
    animation.keyPath = "bounds.size.height"
    layer.add(animation, forKey: "size")
    expect(self.layer.path?.boundingBoxOfPath.height).toEventually(beApproximatelyEqual(to: 150, within: 0.1))
    expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())

    // when: the width changes without an animation
    layer.bounds.size.width = 300

    // then: the path has it too
    expect(self.layer.path?.boundingBoxOfPath.width).toEventually(beEqual(to: 300))
    expect(self.layer.path?.boundingBoxOfPath.height).to(beApproximatelyEqual(to: 150, within: 0.1))
  }

  func test_liveFrames_delayed() {
    // when: the size changes, and endless resizes begin later
    layer.bounds.size.width = 300
    let beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + 100
    for keyPath in ["bounds.size.width", "bounds.size.height"] {
      let animation = CABasicAnimation(keyPath: keyPath)
      animation.fromValue = 10
      animation.toValue = 20
      animation.duration = 1
      animation.repeatCount = .infinity
      animation.beginTime = beginTime
      layer.add(animation, forKey: keyPath)
    }
    wait(timeout: 0.1)

    // then: the path has the new size until then
    expect(self.layer.path?.boundingBoxOfPath.width) == 300
  }

  func test_liveFrames_transformed() {
    // given: a layer with a transform
    layer.transform = CATransform3DMakeScale(2, 2, 1)

    // when: it has a resize that can't be evaluated
    layer.add(pausedCurveAnimation(), forKey: "size")
    wait(timeout: 0.1)

    // then: the path has the size without the transform
    expect(self.layer.path?.boundingBoxOfPath.width).toEventually(beApproximatelyEqual(to: 150, within: 0.1))
  }

  func test_liveFrames_transformAnimated() throws {
    // given: a resize that needs live frames, while the layer scales up to its own size
    let animation = pausedCurveAnimation()
    animation.speed = 1
    animation.timeOffset = 0
    layer.add(animation, forKey: "size")
    let scale = CABasicAnimation(keyPath: "transform.scale")
    scale.fromValue = 0.1
    scale.toValue = 0.1
    scale.duration = 2
    layer.add(scale, forKey: "scale")

    // then: the path is at the size without the scale
    wait(timeout: 0.3)
    try expect(layer.path.unwrap().boundingBoxOfPath.width) >= 100
  }

  func test_liveFrames_resizedWhilePaused() throws {
    // given: a paused layer with endless resizes
    for keyPath in ["bounds.size.width", "bounds.size.height"] {
      let animation = CABasicAnimation(keyPath: keyPath)
      animation.fromValue = -20
      animation.toValue = 0
      animation.isAdditive = true
      animation.duration = 1
      animation.repeatCount = .infinity
      // without a begin time, a busy system can begin it later than it tells
      animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil)
      layer.add(animation, forKey: keyPath)
    }
    wait(timeout: 0.1)
    let time = layer.convertTime(CACurrentMediaTime(), from: nil)
    layer.speed = 0
    layer.timeOffset = time
    wait(timeout: 0.1)

    // when: it's resized
    layer.bounds.size.width = 400
    let resize = sizeAnimation(from: -200, to: 0)
    resize.isAdditive = true
    layer.add(resize, forKey: "resize")
    wait(timeout: 0.1)

    // then: the path has the size on screen
    let width = try layer.presentation().unwrap().bounds.width
    expect(width) < 220
    expect(self.layer.path?.boundingBoxOfPath.width).to(beApproximatelyEqual(to: width, within: 0.1))
  }

  func test_liveFrames_shortResizeBeforeDelayedOne() {
    // given: a short resize, and one that begins too late to know ahead of time
    let now = layer.convertTime(CACurrentMediaTime(), from: nil)
    for delay in [0.0, 100] {
      let animation = sizeAnimation(from: 100, to: 200)
      animation.beginTime = now + delay
      animation.duration = 0.1
      layer.add(animation, forKey: "\(delay)")
    }
    layer.layoutIfNeeded()

    // when: the first tick comes after the short one has ended
    layer.test.tickLiveFrame(at: now + 0.2)

    // then: the path is back at the layer's size
    expect(self.layer.path?.boundingBoxOfPath.width) == 200
  }

  func test_liveFrames_stopWhilePaused() {
    // given: a paused resize that can't be evaluated
    layer.add(pausedCurveAnimation(), forKey: "size")
    expect(self.layer.path?.boundingBoxOfPath.width).toEventually(beApproximatelyEqual(to: 150, within: 0.1))

    // then: the live frames stop, since nothing moves
    expect(self.layer.test.isLiveFrameTicking).toEventually(beFalse())
    for _ in 0 ..< 10 {
      wait(timeout: 0.02)
      expect(self.layer.test.isLiveFrameTicking) == false
    }
  }

  // MARK: - Helpers

  /// Returns a rectangle.
  ///
  /// - Parameter size: The size of the rectangle.
  /// - Returns: The path.
  private static func sizedPath(_ size: CGSize) -> CGPath {
    CGPath(rect: CGRect(origin: .zero, size: size), transform: nil)
  }

  /// Returns an animation of the width that takes 1 second.
  ///
  /// - Parameters:
  ///   - from: The width at the start.
  ///   - to: The width at the end.
  /// - Returns: The animation.
  private func sizeAnimation(from: CGFloat, to: CGFloat) -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: "bounds.size.width")
    animation.fromValue = from
    animation.toValue = to
    animation.duration = 1
    return animation
  }

  /// Returns an animation of the width that can't be evaluated ahead of time, and is paused at a width of 150.
  ///
  /// - Returns: The animation.
  private func pausedCurveAnimation() -> CAKeyframeAnimation {
    let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
    animation.values = [100, 150, 200]
    animation.calculationMode = .cubic
    animation.duration = 2
    animation.speed = 0
    animation.timeOffset = 1
    return animation
  }

  /// Expects the path to be as big as the layer on screen, a few times in a row.
  private func expectPathOnScreen(file: StaticString = #filePath, line: UInt = #line) throws {
    for _ in 0 ..< 5 {
      wait(timeout: 0.03)
      let presentationLayer = try layer.presentation().unwrap(file: file, line: line)
      let pathSize = try presentationLayer.path.unwrap(file: file, line: line).boundingBoxOfPath.size
      expect(pathSize.width, file: file, line: line).to(beApproximatelyEqual(to: presentationLayer.bounds.width, within: 0.5))
      expect(pathSize.height, file: file, line: line).to(beApproximatelyEqual(to: presentationLayer.bounds.height, within: 0.5))
    }
  }
}
