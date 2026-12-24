//
//  CALayer+ShapeTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 3/22/22.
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

#if canImport(UIKit)
import UIKit
#endif
import QuartzCore

import ChouTi

import ChouTiTest

import ChouTiUI

class CALayer_ShapeTests: XCTestCase {

  // MARK: - Constants

  private enum Constants {
    static let nextRunLoopWait: TimeInterval = 1e-6
    static let explicitAnimationDuration: TimeInterval = 0.1
    static let implicitAnimationDuration: TimeInterval = 0.25
  }

  // MARK: - Shape

  func test_shape() {
    let layer = CALayer()

    // initially nil
    expect(layer.shape) == nil
    expect(layer.mask) == nil

    // set a rectangle shape
    let rectangle = SuperEllipse(cornerRadius: SuperEllipse.CornerRadius(topLeft: 1, topRight: 2, bottomRight: 3, bottomLeft: 4))
    layer.shape = rectangle
    expect(layer.shape?.isEqual(to: rectangle)) == true
    expect(layer.mask?.frame) == layer.bounds

    // set the same shape again
    layer.shape = rectangle
    expect(layer.shape?.isEqual(to: rectangle)) == true
    expect(layer.mask?.frame) == layer.bounds

    // set a circle shape
    let circle = Circle()
    layer.shape = circle
    expect(layer.shape.isEqual(to: circle)) == true
    expect(layer.mask?.frame) == layer.bounds

    // set back to nil
    layer.shape = nil
    expect(layer.shape) == nil
    expect(layer.mask) == nil
  }

  func test_shape_maskIsRemoved_sameShape() {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    let rectangle = Rectangle()
    layer.shape = rectangle
    expect(layer.mask) != nil

    // remove the mask
    layer.mask = nil
    expect(layer.mask) == nil

    Assert.setTestAssertionFailureHandler { message, metadata, file, line, column in
      expect(message) == "should have mask layer"
    }

    // set the same shape again
    layer.shape = rectangle
    expect(layer.mask) != nil // should create a new mask layer

    Assert.resetTestAssertionFailureHandler()
  }

  func test_shape_maskIsRemoved_differentShape() {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    let rectangle = Rectangle()
    layer.shape = rectangle
    expect(layer.mask) != nil

    // remove the mask
    layer.mask = nil
    expect(layer.mask) == nil

    Assert.setTestAssertionFailureHandler { message, metadata, file, line, column in
      expect(message) == "should have mask layer"
    }

    // set a different shape
    let circle = Circle()
    layer.shape = circle
    expect(layer.mask) != nil // should create a new mask layer

    Assert.resetTestAssertionFailureHandler()
  }

  func test_shape_update_thenBoundsChange_usesNewShape() throws {
    // given: a layer whose shape is updated from a rectangle to a circle
    let window = TestWindow()
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    layer.shape = Circle()

    // when: the layer's bounds changes
    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 200)
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    // then: the mask path should use the current (circle) shape, not the original (rectangle) shape
    let maskLayer = try (layer.mask as? CAShapeLayer).unwrap()
    let newBounds = CGRect(x: 0, y: 0, width: 200, height: 200)
    expect(maskLayer.path?.pathElements()) == Circle().path(in: newBounds).pathElements()
  }

  func test_shape_animateShape_thenBoundsChange_usesNewShape() throws {
    // given: a layer whose shape is animated from a rectangle to a circle
    let window = TestWindow()
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    layer.animateShape(to: Circle(), timing: .easeInEaseOut(duration: 0.05))

    // when: the layer's bounds changes after the shape animation
    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 200)
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    // then: the mask path should use the new (circle) shape
    let maskLayer = try (layer.mask as? CAShapeLayer).unwrap()
    let newBounds = CGRect(x: 0, y: 0, width: 200, height: 200)
    expect(maskLayer.path?.pathElements()) == Circle().path(in: newBounds).pathElements()
  }

  func test_shape_nilToNil_keepsExternalMask() {
    // given: a layer with a user-installed mask, no shape
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    let customMask = CALayer()
    layer.mask = customMask

    // when: setting shape to nil (shape was already nil)
    layer.shape = nil

    // then: the user-installed mask should be untouched
    expect(layer.mask) === customMask
  }

  func test_shape_someToNil_keepsExternalMask() {
    // given: a layer with a shape
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Circle()

    // when: setting the mask to a custom layer
    let customMask = CALayer()
    layer.mask = customMask

    // when: setting shape to nil while the mask is still the custom layer
    layer.shape = nil

    // then: the user-installed mask should be untouched
    expect(layer.mask) === customMask
  }

  func test_shape_externalMaskRemoval_untracksOldMaskLayer() throws {
    // given: a layer with a shape, whose mask is removed externally, then a new shape is set
    let window = TestWindow()
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    let oldMaskLayer = try (layer.mask as? CAShapeLayer).unwrap()

    layer.mask = nil // external mask removal

    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      expect(message) == "should have mask layer"
    }
    layer.shape = Circle() // creates a new mask layer
    Assert.resetTestAssertionFailureHandler()

    // when: the layer's bounds changes
    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 200)
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    // then: the old mask layer should not be tracked anymore, i.e. its frame is not updated
    expect(oldMaskLayer.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)

    // then: the new mask layer follows the host layer's bounds
    let newMaskLayer = try (layer.mask as? CAShapeLayer).unwrap()
    expect(newMaskLayer.frame) == CGRect(x: 0, y: 0, width: 200, height: 200)
    expect(newMaskLayer.path?.pathElements()) == Circle().path(in: CGRect(x: 0, y: 0, width: 200, height: 200)).pathElements()
  }

  func test_shape_maskReplacedExternally_reinstallsOnShapeUpdate() throws {
    // given: a layer with a shape, whose mask is replaced externally with another shape layer
    let window = TestWindow()
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    let oldMaskLayer = try (layer.mask as? CAShapeLayer).unwrap()

    let externalMask = CAShapeLayer()
    layer.mask = externalMask // external mask replacement

    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      expect(message) == "mask layer should be the shape-installed mask layer"
    }

    // when: updating the shape
    layer.shape = Circle()

    Assert.resetTestAssertionFailureHandler()

    // then: the shape-installed mask layer is reinstalled, restoring the shape
    let newMaskLayer = try (layer.mask as? CAShapeLayer).unwrap()
    expect(newMaskLayer) !== externalMask
    expect(newMaskLayer) !== oldMaskLayer
    expect(newMaskLayer.path?.pathElements()) == Circle().path(in: CGRect(x: 0, y: 0, width: 100, height: 100)).pathElements()

    // then: the old mask layer is not tracked anymore
    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 200)
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop
    expect(oldMaskLayer.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(newMaskLayer.frame) == CGRect(x: 0, y: 0, width: 200, height: 200)
  }

  func test_shape_boundsChange_afterShapeRemoved() {
    let window = TestWindow()

    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    let maskLayer = layer.mask
    expect(maskLayer) != nil

    // remove the shape, the mask layer should be untracked
    layer.shape = nil
    expect(layer.mask) == nil

    // trigger bounds change, the mask layer should not be updated because it's no longer tracked
    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 200)
    wait(timeout: 1e-6) // wait until next runloop

    // mask layer path should not be updated (it's no longer tracked)
    expect((maskLayer as? CAShapeLayer)?.path?.pathElements()) == Rectangle().path(in: CGRect(x: 0, y: 0, width: 100, height: 100)).pathElements()
  }

  // MARK: - Size Change No Animation

  func test_shape_onLiveFrameChange_updatesMaskPath_whenMaskBoundsChanges() throws {
    // given: a layer with a shape that records every path request
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    let recorder = PathRecordingRectangle.Recorder()
    layer.shape = PathRecordingRectangle(recorder: recorder)

    let maskLayer = try (layer.mask as? CAShapeLayer).unwrap()
    recorder.rects.removeAll()

    // when: mask layer bounds changes (which should trigger onLiveFrameChange)
    maskLayer.bounds = CGRect(x: 0, y: 0, width: 220, height: 330)
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    // then: shape.path(in:) should be called with the updated live frame size and mask path should be updated
    expect(recorder.rects.count) > 0
    try expect(recorder.rects.last.unwrap()) == CGRect(x: 0, y: 0, width: 220, height: 330)
    expect(maskLayer.path?.pathElements()) == Rectangle().path(in: CGRect(x: 0, y: 0, width: 220, height: 330)).pathElements()
  }

  func test_shape_noAnimation_boundsChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 300)
    wait(timeout: 1e-6) // wait until next runloop

    expect(layer.animationKeys()) == nil
    expect(layer.mask?.animationKeys()) == nil
  }

  // MARK: - Size Change Explicit Animation

  func test_shape_explicitAnimation_boundsChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 300)
    let animation = CABasicAnimation(keyPath: "bounds")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.explicitAnimationDuration
    animation.fromValue = CGRect(x: 0, y: 0, width: 100, height: 100)
    animation.toValue = CGRect(x: 0, y: 0, width: 200, height: 300)
    layer.add(animation, forKey: "bounds")

    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    expect(layer.mask?.animation(forKey: "path")) == nil
  }

  func test_shape_explicitAnimation_boundsSizeChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds.size = CGSize(width: 200, height: 300)
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.explicitAnimationDuration
    animation.fromValue = CGSize(width: 100, height: 100)
    animation.toValue = CGSize(width: 200, height: 300)
    layer.add(animation, forKey: "bounds.size")

    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    expect(layer.mask?.animation(forKey: "path")) == nil
  }

  func test_shape_explicitAnimation_boundsSizeWidthChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds.size.width = 200
    let animation = CABasicAnimation(keyPath: "bounds.size.width")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.explicitAnimationDuration
    animation.fromValue = 100
    animation.toValue = 200
    layer.add(animation, forKey: "bounds.size.width")

    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    expect(layer.mask?.animation(forKey: "path")) == nil
  }

  func test_shape_explicitAnimation_boundsSizeHeightChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds.size.height = 300
    let animation = CABasicAnimation(keyPath: "bounds.size.height")
    animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    animation.duration = Constants.explicitAnimationDuration
    animation.fromValue = 100
    animation.toValue = 300
    layer.add(animation, forKey: "bounds.size.height")

    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    expect(layer.mask?.animation(forKey: "path")) == nil
  }

  // MARK: - Size Change Implicit Animation

  func test_boundsChange_implicitAnimation_boundsChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 300)
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    let boundsAnimation = try (layer.animation(forKey: "bounds") as? CABasicAnimation).unwrap()
    expect(boundsAnimation.duration) == Constants.implicitAnimationDuration

    expect(layer.mask?.animation(forKey: "path")) == nil
  }

  func test_boundsChange_implicitAnimation_boundsSizeChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds.size = CGSize(width: 200, height: 300)
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    let boundsAnimation = try (layer.animation(forKey: "bounds") as? CABasicAnimation).unwrap()
    expect(boundsAnimation.duration) == Constants.implicitAnimationDuration

    expect(layer.mask?.animation(forKey: "path")) == nil
  }

  func test_boundsChange_implicitAnimation_boundsSizeWidthChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds.size.width = 200
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    let boundsAnimation = try (layer.animation(forKey: "bounds") as? CABasicAnimation).unwrap()
    expect(boundsAnimation.duration) == Constants.implicitAnimationDuration

    expect(layer.mask?.animation(forKey: "path")) == nil
  }

  func test_boundsChange_implicitAnimation_boundsSizeHeightChanged() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds.size.height = 300
    wait(timeout: Constants.nextRunLoopWait) // wait until next runloop

    let boundsAnimation = try (layer.animation(forKey: "bounds") as? CABasicAnimation).unwrap()
    expect(boundsAnimation.duration) == Constants.implicitAnimationDuration

    expect(layer.mask?.animation(forKey: "path")) == nil
  }

  // MARK: - Shape Animation

  func test_shapeAnimation_noShape_fromShapeIsNil() throws {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    Assert.setTestAssertionFailureHandler { message, metadata, file, line, column in
      expect(message) == "layer has no shape and no from shape"
    }

    layer.animateShape(to: Circle(), timing: .easeInEaseOut(duration: 0.25))

    Assert.resetTestAssertionFailureHandler()
  }

  func test_shapeAnimation_hasShape_noMaskLayer() throws {
    // given: a layer with a shape, whose mask is removed externally
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()
    layer.mask = nil

    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, metadata, file, line, column in
      assertionMessages.append(message)
    }

    // when: animating the shape
    layer.animateShape(to: Circle(), timing: .easeInEaseOut(duration: 0.25))

    Assert.resetTestAssertionFailureHandler()

    // then: the animation is skipped, the new shape is applied directly with a reinstalled mask layer
    expect(assertionMessages) == ["no mask layer", "should have mask layer"]
    expect(layer.shape?.isEqual(to: Circle())) == true
    let maskLayer = try (layer.mask as? CAShapeLayer).unwrap()
    expect(maskLayer.animation(forKey: "path")) == nil
    expect(maskLayer.path?.pathElements()) == Circle().path(in: layer.bounds).pathElements()
  }

  func test_shapeAnimation_hasShape_maskReplacedExternally() throws {
    // given: a layer with a shape, whose mask is replaced externally with another shape layer
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()

    let externalMask = CAShapeLayer()
    layer.mask = externalMask

    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, metadata, file, line, column in
      assertionMessages.append(message)
    }

    // when: animating the shape
    layer.animateShape(to: Circle(), timing: .easeInEaseOut(duration: 0.25))

    Assert.resetTestAssertionFailureHandler()

    // then: the animation is skipped (not applied to the external mask), the new shape is applied directly with a
    // reinstalled mask layer
    expect(assertionMessages) == ["no mask layer", "mask layer should be the shape-installed mask layer"]
    expect(externalMask.animation(forKey: "path")) == nil
    expect(layer.shape?.isEqual(to: Circle())) == true
    let maskLayer = try (layer.mask as? CAShapeLayer).unwrap()
    expect(maskLayer) !== externalMask
    expect(maskLayer.path?.pathElements()) == Circle().path(in: layer.bounds).pathElements()
  }

  func test_shapeAnimation_hasShape_fromShapeIsNil() throws {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()

    layer.animateShape(to: Circle(), timing: .easeInEaseOut(duration: 0.25))

    let maskPathAnimation = try (layer.mask?.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(maskPathAnimation.keyPath) == "path"
    expect((maskPathAnimation.fromValue as! CGPath).pathElements()) == Rectangle().path(in: layer.bounds).pathElements() // swiftlint:disable:this force_cast
    expect((maskPathAnimation.toValue as! CGPath).pathElements()) == Circle().path(in: layer.bounds).pathElements() // swiftlint:disable:this force_cast
    expect(maskPathAnimation.isAdditive) == false
    expect(maskPathAnimation.duration) == 0.25
    expect(maskPathAnimation.timingFunction) == CAMediaTimingFunction(name: .easeInEaseOut)

    expect(layer.shape?.isEqual(to: Circle())) == true
  }

  func test_shapeAnimation_noShape_fromShapeIsNotNil() throws {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)

    layer.animateShape(from: Capsule(), to: Circle(), timing: .easeInEaseOut(duration: 0.25))

    let maskPathAnimation = try (layer.mask?.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(maskPathAnimation.keyPath) == "path"
    expect((maskPathAnimation.fromValue as! CGPath).pathElements()) == Capsule().path(in: layer.bounds).pathElements() // swiftlint:disable:this force_cast
    expect((maskPathAnimation.toValue as! CGPath).pathElements()) == Circle().path(in: layer.bounds).pathElements() // swiftlint:disable:this force_cast
    expect(maskPathAnimation.isAdditive) == false
    expect(maskPathAnimation.duration) == 0.25
    expect(maskPathAnimation.timingFunction) == CAMediaTimingFunction(name: .easeInEaseOut)

    expect(layer.shape?.isEqual(to: Circle())) == true
  }

  func test_shapeAnimation_hasShape_fromShapeIsNotNil() throws {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.shape = Rectangle()

    layer.animateShape(from: Capsule(), to: Circle(), timing: .easeInEaseOut(duration: 0.25))

    let maskPathAnimation = try (layer.mask?.animation(forKey: "path") as? CABasicAnimation).unwrap()
    expect(maskPathAnimation.keyPath) == "path"
    expect((maskPathAnimation.fromValue as! CGPath).pathElements()) == Capsule().path(in: layer.bounds).pathElements() // swiftlint:disable:this force_cast
    expect((maskPathAnimation.toValue as! CGPath).pathElements()) == Circle().path(in: layer.bounds).pathElements() // swiftlint:disable:this force_cast
    expect(maskPathAnimation.isAdditive) == false
    expect(maskPathAnimation.duration) == 0.25
    expect(maskPathAnimation.timingFunction) == CAMediaTimingFunction(name: .easeInEaseOut)

    expect(layer.shape?.isEqual(to: Circle())) == true
  }

  func test_shape_setMidResize() throws {
    // given: a layer in the middle of a resize
    let window = TestWindow()
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    window.layer.addSublayer(layer)
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.fromValue = CGSize(width: 100, height: 100)
    animation.toValue = CGSize(width: 200, height: 100)
    animation.duration = 20
    // without a begin time, a busy system can begin it later than it tells
    animation.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil)
    layer.add(animation, forKey: "size")
    wait(timeout: 0.1)

    // when: it gets a shape
    layer.shape = Rectangle()

    // then: the mask's path follows the size on screen
    wait(timeout: 0.1)
    let maskLayer = try (layer.mask as? CAShapeLayer).unwrap()
    let widthOnScreen = try layer.presentation().unwrap().bounds.width
    expect(widthOnScreen) < 150
    try expect(maskLayer.presentation().unwrap().path.unwrap().boundingBoxOfPath.width).to(beApproximatelyEqual(to: widthOnScreen, within: 0.1))
  }

  func test_shape_changedDuringPausedResize() throws {
    // given: a layer with a shape, whose resize is paused half way
    let window = TestWindow()
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    layer.shape = Rectangle()
    window.layer.addSublayer(layer)
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.fromValue = CGSize(width: 100, height: 100)
    animation.toValue = CGSize(width: 200, height: 100)
    animation.duration = 1
    animation.speed = 0
    animation.timeOffset = 0.5
    layer.add(animation, forKey: "size")
    wait(timeout: 0.1)

    // when: its shape changes
    layer.shape = Ellipse()
    wait(timeout: 0.1)

    // then: the mask has the new shape at the size on screen
    let presentationLayer = try (layer.mask?.presentation() as? CAShapeLayer).unwrap()
    let pathBounds = try presentationLayer.path.unwrap().boundingBoxOfPath
    expect(pathBounds.width).to(beApproximatelyEqual(to: 150, within: 0.1))
    expect(pathBounds.height).to(beApproximatelyEqual(to: 100, within: 0.1))
    expect(presentationLayer.path?.pathElements().count) == Ellipse().path(in: layer.bounds).pathElements().count
  }

  #if canImport(UIKit)
  func test_shape_propertyAnimator_paused() throws {
    // given: a view with a shape, resized by a property animator
    let window = TestWindow()
    let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.layer.shape = Rectangle()
    window.contentView().addSubview(view)
    let animator = UIViewPropertyAnimator(duration: 10, curve: .linear) {
      view.frame = CGRect(x: 0, y: 0, width: 200, height: 300)
    }
    animator.startAnimation()
    wait(timeout: 0.1)

    // when: the animator pauses
    animator.pauseAnimation()
    wait(timeout: 0.1)

    // then: the mask has the paused animation of the view, without an assertion
    let maskLayer = try view.layer.mask.unwrap()
    let animation = try view.layer.animation(forKey: "bounds.size").unwrap()
    let maskAnimation = try maskLayer.animation(forKey: "bounds.size").unwrap()
    expect(maskAnimation.speed) == 0
    expect(maskAnimation.timeOffset) == animation.timeOffset
    try expectMaskPathOnScreen(of: view)

    // when: the animator is scrubbed
    animator.fractionComplete = 0.6
    wait(timeout: 0.1)

    // then: the mask's path follows
    try expect(view.layer.presentation().unwrap().bounds.width).to(beApproximatelyEqual(to: 160, within: 0.5))
    try expectMaskPathOnScreen(of: view)
    animator.stopAnimation(true)
  }

  func test_shape_propertyAnimator_resumedAfterLongPause() throws {
    // given: a view with a shape, whose resize is paused for longer than it takes
    let window = TestWindow()
    let view = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    view.layer.shape = Rectangle()
    window.contentView().addSubview(view)
    let animator = UIViewPropertyAnimator(duration: 0.5, curve: .linear) {
      view.frame = CGRect(x: 0, y: 0, width: 200, height: 300)
    }
    animator.startAnimation()
    animator.pauseAnimation()
    wait(timeout: 1)

    // when: it's scrubbed
    animator.fractionComplete = 0.4
    wait(timeout: 0.1)

    // then: the mask's path follows
    try expectMaskPathOnScreen(of: view)

    // when: it resumes and finishes
    animator.startAnimation()
    expect(view.layer.animationKeys()).toEventually(beNil())

    // then: the mask's path is at the final size
    let maskLayer = try (view.layer.mask as? CAShapeLayer).unwrap()
    expect(maskLayer.path?.boundingBoxOfPath.size).toEventually(beEqual(to: CGSize(width: 200, height: 300)))
  }

  private func expectMaskPathOnScreen(of view: UIView) throws {
    let maskLayer = try (view.layer.mask?.presentation() as? CAShapeLayer).unwrap()
    let size = try maskLayer.path.unwrap().boundingBoxOfPath.size
    let sizeOnScreen = try view.layer.presentation().unwrap().bounds.size
    expect(size.width).to(beApproximatelyEqual(to: sizeOnScreen.width, within: 0.5))
    expect(size.height).to(beApproximatelyEqual(to: sizeOnScreen.height, within: 0.5))
  }
  #endif
}

private struct PathRecordingRectangle: Shape {

  final class Recorder {
    var rects: [CGRect] = []
  }

  let recorder: Recorder

  func path(in rect: CGRect) -> CGPath {
    recorder.rects.append(rect)
    return Rectangle().path(in: rect)
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.recorder === rhs.recorder
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(ObjectIdentifier(recorder))
  }
}
