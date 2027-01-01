//
//  SizedPathTrackerTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/31/26.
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

class SizedPathTrackerTests: XCTestCase {

  private var window: TestWindow!
  private var hostLayer: CALayer!
  private var firstLayer: CAShapeLayer!
  private var secondLayer: CAShapeLayer!

  /// The sizes that the tracker asked a path for.
  private var requestedSizes: [CGSize] = []

  override func setUp() {
    super.setUp()

    window = TestWindow()
    window.orderInOffScreen()
    hostLayer = CALayer()
    hostLayer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    hostLayer.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    window.layer.addSublayer(hostLayer)
    firstLayer = CAShapeLayer()
    secondLayer = CAShapeLayer()
    hostLayer.addSublayer(firstLayer)
    hostLayer.addSublayer(secondLayer)
    wait(timeout: 0.05) // live frames need a window that is on screen
  }

  override func tearDown() {
    window.orderOutOffScreen()
    window = nil
    hostLayer = nil
    firstLayer = nil
    secondLayer = nil
    requestedSizes = []

    super.tearDown()
  }

  // MARK: - Path Layers

  func test_path_madeOnce() {
    // given: two layers that have the path
    let tracker = makeTracker()
    tracker.addPathLayer(secondLayer)
    expect(self.requestedSizes) == [CGSize(width: 100, height: 50)]
    expectSamePath(width: 100)

    // when: the host layer's size changes
    requestedSizes = []
    hostLayer.bounds.size.width = 200

    // then: the path is made once, for both
    expect(self.requestedSizes) == [CGSize(width: 200, height: 50)]
    expectSamePath(width: 200)
  }

  func test_animation_madeOnce() {
    // given: a layer that has the path, in the middle of overlapping resizes
    let tracker = makeTracker()
    addResizes()
    firstLayer.layoutIfNeeded()
    let count = requestedSizes.count
    expect(count) > 100

    // when: another layer has the path too
    tracker.addPathLayer(secondLayer)

    // then: it has the animation right away, and no path is made for it
    expect(self.requestedSizes.count) == count
    expectSamePath(width: 200)
    expectSameAnimation()

    // when: there is another resize
    requestedSizes = []
    addResizes(count: 1)
    layoutLayers()

    // then: the animation is made once, for both
    expect(self.requestedSizes.count) < Int(1.5 * Double(count))
    expectSameAnimation()
  }

  func test_removePathLayer_midResize() {
    // given: two layers that have the path, in the middle of a resize
    let tracker = makeTracker()
    tracker.addPathLayer(secondLayer)
    addResizes()
    layoutLayers()
    expectSameAnimation()

    // when: the second one is removed
    tracker.removePathLayer(secondLayer)
    hostLayer.bounds.size.width = 300

    // then: it stays at its path without an animation, and the other one goes on
    expect(self.secondLayer.animationKeys()) == nil
    expect(self.secondLayer.path?.boundingBoxOfPath.width) == 200
    expect(self.firstLayer.path?.boundingBoxOfPath.width) == 300
    expect(self.pathAnimation(of: self.firstLayer)) != nil
  }

  func test_tracker_released() {
    // given: two layers that have the path, in the middle of a resize
    var tracker: SizedPathTracker? = makeTracker()
    tracker?.addPathLayer(secondLayer)
    addResizes()
    layoutLayers()
    expectSameAnimation()

    // when: the tracker is gone
    tracker = nil
    expect(tracker) == nil

    // then: the layers stay at their path without an animation
    for layer in [firstLayer, secondLayer] {
      expect(layer?.animationKeys()) == nil
      expect(layer?.path?.boundingBoxOfPath.width) == 200
    }
  }

  // MARK: - Morph

  func test_animate() throws {
    // given: two layers that have the path
    let tracker = makeTracker()
    tracker.addPathLayer(secondLayer)
    layoutLayers()

    for isResizing in [false, true] {
      // when: it changes to another path
      if isResizing {
        addResizes()
      }
      tracker.animate(from: { Rectangle(cornerRadius: 4).path(in: CGRect(origin: .zero, size: $0)) }, to: { Rectangle(cornerRadius: 16).path(in: CGRect(origin: .zero, size: $0)) }, timing: .linear(duration: 5))
      layoutLayers()

      // then: both have the same animation of it
      let animations = try [firstLayer, secondLayer].map { try unwrap($0?.animation(forKey: "sizedPath") as? CAPropertyAnimation) }
      expect(paths(of: animations[0]).count) >= 2
      expect(paths(of: animations[0])) == paths(of: animations[1])
      expect(animations[0].duration) == animations[1].duration
      expect(animations[0].beginTime) == animations[1].beginTime
      expect(self.firstLayer.path) == self.secondLayer.path
    }
  }

  // MARK: - Live Frames

  func test_liveFrames() {
    // given: two layers that have the path
    let tracker = makeTracker()
    tracker.addPathLayer(secondLayer)

    // when: the host layer has a resize that can't be evaluated ahead of time
    let animation = CAKeyframeAnimation(keyPath: "bounds.size.width")
    animation.values = [20, 50, 100]
    animation.calculationMode = .paced
    animation.duration = 20
    hostLayer.add(animation, forKey: "size")
    CATransaction.flush()

    // then: the path follows on each frame, for both
    expect((self.firstLayer.path?.boundingBoxOfPath.width ?? 100) < 90).toEventually(beTrue())
    expect(self.firstLayer.path) == self.secondLayer.path
    expect(self.pathAnimation(of: self.firstLayer)) == nil
    expect(self.pathAnimation(of: self.secondLayer)) == nil
  }

  // MARK: - Interception

  func test_doesNotChangeCALayerMethods() {
    // given: the methods of `CALayer`
    let selectors = [#selector(CALayer.layoutSublayers), #selector(CALayer.add(_:forKey:)), #selector(CALayer.removeAnimation(forKey:)), #selector(CALayer.removeAllAnimations)]
    let methods = selectors.map { class_getMethodImplementation(CALayer.self, $0) }

    // when: a layer gets a shape and a border, and is resized
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 50)
    window.layer.addSublayer(layer)
    layer.shape = Capsule()
    layer.border = Border(.red, 2)
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 100), timing: .linear(duration: 5))
    layer.borderLayer?.layoutIfNeeded()
    CATransaction.flush()

    // then: only the layers' own classes have changed
    for (selector, method) in zip(selectors, methods) {
      expect(that: class_getMethodImplementation(CALayer.self, selector) == method, "\(selector)")
    }
  }

  // MARK: - Helpers

  /// Returns a tracker of the host layer whose first path layer is `firstLayer`. The path is an ellipse.
  private func makeTracker() -> SizedPathTracker {
    SizedPathTracker(hostLayer: hostLayer, pathLayer: firstLayer) { [weak self] size in
      self?.requestedSizes.append(size)
      return CGPath(ellipseIn: CGRect(origin: .zero, size: size), transform: nil)
    }
  }

  /// Makes the host layer 200 points wide with additive resizes, which need keyframes when there is more than one.
  private func addResizes(count: Int = 2) {
    hostLayer.bounds.size.width = 200
    for _ in 0 ..< count {
      let animation = CABasicAnimation(keyPath: "bounds.size")
      animation.fromValue = CGSize(width: -40, height: -10)
      animation.toValue = CGSize.zero
      animation.isAdditive = true
      animation.duration = 5
      hostLayer.add(animation, forKey: UUID().uuidString)
    }
  }

  private func layoutLayers() {
    hostLayer.sublayers?.forEach { $0.layoutIfNeeded() }
  }

  private func pathAnimation(of layer: CALayer) -> CAKeyframeAnimation? {
    layer.animation(forKey: "sizedPath") as? CAKeyframeAnimation
  }

  private func paths(of animation: CAAnimation?) -> [CGPath] {
    let values = (animation as? CABasicAnimation).map { [$0.fromValue, $0.toValue].compactMap { $0 } } ?? (animation as? CAKeyframeAnimation)?.values ?? []
    return values.map { $0 as! CGPath } // swiftlint:disable:this force_cast
  }

  private func expectSamePath(width: CGFloat, file: StaticString = #filePath, line: UInt = #line) {
    expect(self.firstLayer.path?.boundingBoxOfPath.width, "width of the path", file: file, line: line) == width
    expect(self.secondLayer.path, "second layer's path", file: file, line: line) == firstLayer.path
  }

  /// Expects both layers to have the same keyframes.
  private func expectSameAnimation(file: StaticString = #filePath, line: UInt = #line) {
    let first = pathAnimation(of: firstLayer)
    let second = pathAnimation(of: secondLayer)
    expect(first, "first layer's animation", file: file, line: line) != nil
    expect(that: self.paths(of: second) == self.paths(of: first), "both layers have the same animated paths", file: file, line: line)
    expect(that: second?.keyTimes == first?.keyTimes, "both layers have the same key times", file: file, line: line)
    expect(second?.beginTime, "begin time", file: file, line: line) == first?.beginTime
    expect(second?.duration, "duration", file: file, line: line) == first?.duration
  }
}
