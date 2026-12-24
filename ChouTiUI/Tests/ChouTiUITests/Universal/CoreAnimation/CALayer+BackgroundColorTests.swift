//
//  CALayer+BackgroundColorTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 10/12/24.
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

@_spi(Private) @testable import ChouTiUI

class CALayer_BackgroundColorTests: XCTestCase {

  func test_fromNoColor_toNoColor() {
    let layer = CALayer()
    layer.isOpaque = true

    layer.background = nil
    expect(layer.backgroundColor) == nil
    expect(layer.isOpaque) == false
    expect(layer.backgroundGradientLayer) == nil
  }

  func test_fromNoColor_toSolidColor() {
    let layer = CALayer()

    // set opaque color
    do {
      layer.background = UnifiedColor.color(.red)
      expect(layer.backgroundColor) == Color.red.cgColor
      expect(layer.isOpaque) == true
      expect(layer.backgroundGradientLayer) == nil
    }

    // set non-opaque color
    do {
      layer.background = UnifiedColor.color(.green.opacity(0.5))
      expect(layer.backgroundColor) == Color.green.withAlphaComponent(0.5).cgColor
      expect(layer.isOpaque) == false
      expect(layer.backgroundGradientLayer) == nil
    }
  }

  func test_fromNoColor_toGradient() {
    let layer = CALayer()
    let sublayer = CALayer()
    layer.addSublayer(sublayer)

    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))
    expect(layer.backgroundColor) == nil
    expect(layer.isOpaque) == false
    expect(layer.backgroundGradientLayer) != nil
    expect(layer.backgroundGradientLayer?.frame) == layer.bounds
    expect(layer.sublayers?.first) === layer.backgroundGradientLayer // gradient layer is added to the root layer

    // change bounds
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(layer.backgroundGradientLayer?.frame) == layer.bounds

    // hack to test when gradient layer is removed
    layer.backgroundGradientLayer?.removeFromSuperlayer()

    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      expect(message) == "bounds change call must have gradient background layer"
    }

    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 200)

    Assert.resetTestAssertionFailureHandler()
  }

  func test_fromSolidColor_toNoColor() {
    let layer = CALayer()
    layer.background = UnifiedColor.color(.red)

    layer.background = nil
    expect(layer.backgroundColor) == nil
    expect(layer.isOpaque) == false
    expect(layer.backgroundGradientLayer) == nil
  }

  func test_fromSolidColor_toSolidColor() {
    let layer = CALayer()
    layer.background = UnifiedColor.color(.red)

    layer.background = UnifiedColor.color(.green)
    expect(layer.backgroundColor) == Color.green.cgColor
    expect(layer.isOpaque) == true
    expect(layer.backgroundGradientLayer) == nil
  }

  func test_fromSolidColor_toGradient() {
    let layer = CALayer()
    layer.background = UnifiedColor.color(.red)

    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))
    expect(layer.backgroundColor) == nil
    expect(layer.isOpaque) == false
    expect(layer.backgroundGradientLayer) != nil
    expect(layer.backgroundGradientLayer?.frame) == layer.bounds
    expect(layer.sublayers?.first) === layer.backgroundGradientLayer // gradient layer is added to the root layer
  }

  func test_fromGradient_toNoColor() {
    let layer = CALayer()
    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))

    layer.background = nil
    expect(layer.backgroundColor) == nil
    expect(layer.isOpaque) == false
    expect(layer.backgroundGradientLayer) == nil
  }

  func test_fromGradient_toSolidColor() {
    let layer = CALayer()
    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))

    layer.background = UnifiedColor.color(.green)
    expect(layer.backgroundColor) == Color.green.cgColor
    expect(layer.isOpaque) == true
    expect(layer.backgroundGradientLayer) == nil
  }

  func test_fromGradient_toGradient() {
    let layer = CALayer()
    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))

    layer.background = .linearGradient(LinearGradientColor([.green, .yellow]))
    expect(layer.backgroundColor) == nil
    expect(layer.isOpaque) == false
    expect(layer.backgroundGradientLayer) != nil
    expect(layer.backgroundGradientLayer?.frame) == layer.bounds
  }

  func test_setBackgroundColor_solid() {
    let layer = CALayer()
    layer.setBackgroundColor(.red)
    expect(layer.backgroundColor) == Color.red.cgColor
  }

  func test_setBackgroundColor_gradient() {
    let layer = CALayer()

    layer.setBackgroundColor(LinearGradientColor(colors: [.red, .blue]))
    expect(layer.backgroundColor) == nil
    expect(layer.backgroundGradientLayer?.type) == CAGradientLayerType.axial

    layer.setBackgroundColor(RadialGradientColor(colors: [.red, .blue], centerPoint: .center, endPoint: .bottom))
    expect(layer.backgroundColor) == nil
    expect(layer.backgroundGradientLayer?.type) == CAGradientLayerType.radial

    layer.setBackgroundColor(AngularGradientColor(colors: [.red, .yellow], centerPoint: .center, aimingPoint: .top))
    expect(layer.backgroundColor) == nil
    expect(layer.backgroundGradientLayer?.type) == CAGradientLayerType.conic
  }

  func test_removeBackgroundColor() {
    let layer = CALayer()
    layer.setBackgroundColor(.red)
    layer.removeBackgroundColor()
    expect(layer.backgroundColor) == nil
  }

  func test_gradient_hasLayerCorners() throws {
    // given: a layer with round corners
    let layer = CALayer()
    layer.cornerRadius = 20
    layer.cornerCurve = .continuous
    layer.maskedCorners = [.layerMinXMinYCorner]

    // when: it gets a gradient background
    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))

    // then: the gradient has the same corners
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    expect(gradientLayer.cornerRadius) == 20
    expect(gradientLayer.cornerCurve) == .continuous
    expect(gradientLayer.maskedCorners) == [.layerMinXMinYCorner]

    // when: the background animates to another gradient
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.green, .yellow])), timing: .linear(duration: 0.1))

    // then: the gradient of the animation has the same corners too
    expect(layer.test.animationGradientLayer?.cornerRadius) == 20
    expect(layer.test.animationGradientLayer?.maskedCorners) == [.layerMinXMinYCorner]
  }

  func test_boundsChange_nonAdditiveAnimation_beforeBoundsChange() throws {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.setBackgroundColor(LinearGradientColor(colors: [.red, .blue]))
    let backgroundGradientLayer = try layer.backgroundGradientLayer.unwrap()

    // non additive animation, animation added before the bounds change
    layer.add(
      {
        let animation = CABasicAnimation(keyPath: "bounds.size")
        animation.fromValue = CGSize(width: 100, height: 100)
        animation.toValue = CGSize(width: 200, height: 200)
        return animation
      }(),
      forKey: "bounds.size"
    )
    layer.bounds.size = CGSize(width: 200, height: 200)

    let waitExpectation = expectation(description: "wait")

    RunLoop.main.perform {
      expect(backgroundGradientLayer.animationKeys()) == ["position", "bounds.size"]
      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])
  }

  func test_boundsChange_nonAdditiveAnimation_afterBoundsChange() throws {
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.setBackgroundColor(LinearGradientColor(colors: [.red, .blue]))
    let backgroundGradientLayer = try layer.backgroundGradientLayer.unwrap()

    // non additive animation, animation added after the bounds change
    layer.bounds.size = CGSize(width: 200, height: 200)
    layer.add(
      {
        let animation = CABasicAnimation(keyPath: "bounds.size")
        animation.fromValue = CGSize(width: 100, height: 100)
        animation.toValue = CGSize(width: 200, height: 200)
        return animation
      }(),
      forKey: "bounds.size"
    )

    let waitExpectation = expectation(description: "wait")

    RunLoop.main.perform {
      expect(backgroundGradientLayer.animationKeys()) == ["position", "bounds.size"]
      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])
  }

  func test_boundsChange_additiveAnimation() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.setBackgroundColor(LinearGradientColor(colors: [.red, .blue]))
    window.layer.addSublayer(layer)

    let backgroundGradientLayer = try layer.backgroundGradientLayer.unwrap()

    // additive animation, animation added before the bounds change
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 150, height: 200), timing: .spring())

    let waitExpectation = expectation(description: "wait")

    RunLoop.main.perform {
      expect(backgroundGradientLayer.animationKeys()) == ["position", "bounds.size"]
      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])
  }

  func test_boundsChange_implicitAnimation() throws {
    let window = TestWindow()

    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.setBackgroundColor(LinearGradientColor(colors: [.red, .blue]))
    let backgroundGradientLayer = try layer.backgroundGradientLayer.unwrap()

    window.layer.addSublayer(layer)

    // wait for the layer to have a presentation layer
    expect(layer.presentation()).toEventuallyNot(beNil())

    layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 300)

    let waitExpectation = expectation(description: "wait")

    RunLoop.main.perform {
      expect(backgroundGradientLayer.animationKeys()) == ["position", "bounds.size"]
      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])
  }

  func test_animation_solidToSolid() throws {
    // when layer has no background and backgroundColor
    do {
      let window = TestWindow()
      let layer = CALayer()
      window.layer.addSublayer(layer)

      layer.animateBackground(to: UnifiedColor.color(.green), timing: .easeInEaseOut(duration: 0.05))
      let animation = try (layer.animation(forKey: "backgroundColor").unwrap() as? CABasicAnimation).unwrap()
      expect(animation.fromValue as! CGColor) == Color.clear.cgColor // swiftlint:disable:this force_cast
      expect(animation.toValue as! CGColor) == Color.green.cgColor // swiftlint:disable:this force_cast
      expect(animation.duration) == 0.05
      expect(layer.test.solidColorAnimation) != nil
      expect(layer.test.solidColorAnimation).toEventually(beEqual(to: nil))
    }

    // when layer has no background but has backgroundColor
    do {
      let window = TestWindow()
      let layer = CALayer()
      layer.backgroundColor = Color.red.cgColor // <---
      window.layer.addSublayer(layer)

      layer.animateBackground(to: UnifiedColor.color(.green), timing: .easeInEaseOut(duration: 0.05))
      let animation = try (layer.animation(forKey: "backgroundColor").unwrap() as? CABasicAnimation).unwrap()
      expect(animation.fromValue as! CGColor) == Color.red.cgColor // swiftlint:disable:this force_cast
      expect(animation.toValue as! CGColor) == Color.green.cgColor // swiftlint:disable:this force_cast
      expect(animation.duration) == 0.05
      expect(layer.test.solidColorAnimation) != nil
      expect(layer.test.solidColorAnimation).toEventually(beEqual(to: nil))
    }

    // when layer has background
    do {
      let window = TestWindow()
      let layer = CALayer()
      layer.background = UnifiedColor.color(.red) // <---
      window.layer.addSublayer(layer)

      layer.animateBackground(to: UnifiedColor.color(.green), timing: .easeInEaseOut(duration: 0.05))
      let animation = try (layer.animation(forKey: "backgroundColor").unwrap() as? CABasicAnimation).unwrap()
      expect(animation.fromValue as! CGColor) == Color.red.cgColor // swiftlint:disable:this force_cast
      expect(animation.toValue as! CGColor) == Color.green.cgColor // swiftlint:disable:this force_cast
      expect(animation.duration) == 0.05
      expect(layer.test.solidColorAnimation) != nil
      expect(layer.test.solidColorAnimation).toEventually(beEqual(to: nil))
    }

    // when layer has background, to color is nil
    do {
      let window = TestWindow()
      let layer = CALayer()
      layer.background = UnifiedColor.color(.red) // <---
      window.layer.addSublayer(layer)

      layer.animateBackground(to: nil, timing: .easeInEaseOut(duration: 0.05))
      let animation = try (layer.animation(forKey: "backgroundColor").unwrap() as? CABasicAnimation).unwrap()
      expect(animation.fromValue as! CGColor) == Color.red.cgColor // swiftlint:disable:this force_cast
      expect(animation.toValue as! CGColor) == Color.clear.cgColor // swiftlint:disable:this force_cast
      expect(animation.duration) == 0.05
      expect(layer.test.solidColorAnimation) != nil
      expect(layer.test.solidColorAnimation).toEventually(beEqual(to: nil))
    }

    // when there's a solid animation in progress
    do {
      let window = TestWindow()
      let layer = CALayer()
      layer.background = UnifiedColor.color(.red)
      window.layer.addSublayer(layer)

      // freeze the layer's timeline so that the in-progress animation state is deterministic, regardless of how busy/slow the test machine is.
      layer.speed = 0

      // first animation
      layer.animateBackground(to: UnifiedColor.color(.green), timing: .easeInEaseOut(duration: 0.2))
      var animation = try (layer.animation(forKey: "backgroundColor").unwrap() as? CABasicAnimation).unwrap()
      expect(animation.fromValue as! CGColor) == Color.red.cgColor // swiftlint:disable:this force_cast
      expect(animation.toValue as! CGColor) == Color.green.cgColor // swiftlint:disable:this force_cast
      expect(animation.duration) == 0.2
      expect(layer.test.solidColorAnimation) != nil

      // wait for the layer to have a presentation layer, i.e. the first animation is committed.
      // since the layer's timeline is frozen, the first animation stays in progress at its beginning, with the
      // presentation color being the from color (red).
      expect(layer.presentation()).toEventuallyNot(beNil())

      // second animation
      // the layer's model backgroundColor is green now, but the in-progress (presentation) color is still red, so the
      // checks below can verify the second animation starts from the in-progress color instead of the model color.
      let inProgressColor = try layer.presentation().unwrap().backgroundColor.unwrap()
      expect(inProgressColor) == Color.red.cgColor
      layer.animateBackground(to: UnifiedColor.color(.blue), timing: .easeInEaseOut(duration: 0.1))
      animation = try (layer.animation(forKey: "backgroundColor").unwrap() as? CABasicAnimation).unwrap()
      expect(animation.fromValue as! CGColor) != Color.green.cgColor // swiftlint:disable:this force_cast
      expect(animation.fromValue as! CGColor) == inProgressColor // swiftlint:disable:this force_cast
      expect(animation.toValue as! CGColor) == Color.blue.cgColor // swiftlint:disable:this force_cast
      expect(animation.duration) == 0.1
      expect(layer.test.solidColorAnimation) != nil

      // adding the second animation replaces the first one, which triggers the first animation's didStop callback on the next runloop turn.
      // give the runloop a turn so the callback fires.
      // the frozen timeline guarantees the second animation cannot complete during this wait.
      wait(timeout: 0.05)
      expect(layer.test.solidColorAnimation) != nil // the first animation completion doesn't clear the solidColorAnimation

      // resume the layer's timeline so that the second animation can complete and clean up.
      layer.speed = 1
      expect(layer.test.solidColorAnimation).toEventually(beEqual(to: nil))
    }
  }

  func test_animation_solidToGradient() throws {
    let window = TestWindow()
    let layer = CALayer()
    layer.background = .color(.red)
    window.layer.addSublayer(layer)

    let gradient = LinearGradientColor([.red, .blue, .yellow], [0, 0.2, 1], .topLeft, .bottomRight)
    layer.animateBackground(to: UnifiedColor.linearGradient(gradient), timing: .easeInEaseOut(duration: 0.05))
    let animationLayer = try layer.test.animationGradientLayer.unwrap()
    expect(animationLayer.type) == .axial
    expect(animationLayer.colors as! [CGColor]) == [Color.red, .blue, .yellow].map(\.cgColor) // swiftlint:disable:this force_cast
    expect(animationLayer.locations as! [CGFloat]) == [0, 0.2, 1] // swiftlint:disable:this force_cast
    expect(animationLayer.startPoint) == UnitPoint.topLeft.cgPoint
    expect(animationLayer.endPoint) == UnitPoint.bottomRight.cgPoint

    let animation = try (animationLayer.animation(forKey: "colors").unwrap() as? CABasicAnimation).unwrap()
    expect(animation.fromValue as! [CGColor]) == [Color.red.cgColor, Color.red.cgColor, Color.red.cgColor] // swiftlint:disable:this force_cast
    expect(animation.toValue as! [CGColor]) == [Color.red.cgColor, Color.blue.cgColor, Color.yellow.cgColor] // swiftlint:disable:this force_cast
    expect(animation.duration) == 0.05
    expect(layer.test.solidColorAnimation) == nil
    expect(layer.test.animationGradientLayer) != nil
    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
  }

  func test_animation_gradientToSolid() throws {
    let window = TestWindow()
    let layer = CALayer()
    window.layer.addSublayer(layer)

    let gradient = AngularGradientColor(colors: [.red, .blue, .yellow], locations: [0, 0.2, 1], startPoint: .topLeft, endPoint: .bottomRight)
    layer.animateBackground(from: UnifiedColor.angularGradient(gradient), to: .color(.red), timing: .easeInEaseOut(duration: 0.05))
    let animationLayer = try layer.test.animationGradientLayer.unwrap()
    expect(animationLayer.type) == .conic
    expect(animationLayer.colors as! [CGColor]) == [Color.red, .red, .red].map(\.cgColor) // swiftlint:disable:this force_cast
    expect(animationLayer.locations as! [CGFloat]) == [0, 0.2, 1] // swiftlint:disable:this force_cast
    expect(animationLayer.startPoint) == UnitPoint.topLeft.cgPoint
    expect(animationLayer.endPoint) == UnitPoint.bottomRight.cgPoint

    let animation = try (animationLayer.animation(forKey: "colors").unwrap() as? CABasicAnimation).unwrap()
    expect(animation.fromValue as! [CGColor]) == [Color.red.cgColor, Color.blue.cgColor, Color.yellow.cgColor] // swiftlint:disable:this force_cast
    expect(animation.toValue as! [CGColor]) == [Color.red.cgColor, Color.red.cgColor, Color.red.cgColor] // swiftlint:disable:this force_cast
    expect(animation.duration) == 0.05
    expect(layer.test.solidColorAnimation) == nil
    expect(layer.test.animationGradientLayer) != nil
    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
  }

  func test_animation_gradientToGradient() throws {
    let window = TestWindow()
    let layer = CALayer()
    window.layer.addSublayer(layer)

    let fromGradient = AngularGradientColor(colors: [.red, .blue, .yellow], locations: [0, 0.2, 1], startPoint: .topLeft, endPoint: .bottomRight)
    let toGradient = AngularGradientColor(colors: [.black, .green, .purple], locations: [0, 0.7, 1], startPoint: .topRight, endPoint: .bottom)
    layer.animateBackground(
      from: UnifiedColor.angularGradient(fromGradient),
      to: UnifiedColor.angularGradient(toGradient),
      timing: .easeInEaseOut(duration: 0.05)
    )
    let animationLayer = try layer.test.animationGradientLayer.unwrap()
    expect(animationLayer.type) == .conic
    expect(animationLayer.colors as! [CGColor]) == [Color.black, .green, .purple].map(\.cgColor) // swiftlint:disable:this force_cast
    expect(animationLayer.locations as! [CGFloat]) == [0, 0.7, 1] // swiftlint:disable:this force_cast
    expect(animationLayer.startPoint) == UnitPoint.topRight.cgPoint
    expect(animationLayer.endPoint) == UnitPoint.bottom.cgPoint

    let animation = try (animationLayer.animation(forKey: "colors").unwrap() as? CABasicAnimation).unwrap()
    expect(animation.fromValue as! [CGColor]) == [Color.red.cgColor, Color.blue.cgColor, Color.yellow.cgColor] // swiftlint:disable:this force_cast
    expect(animation.toValue as! [CGColor]) == [Color.black.cgColor, Color.green.cgColor, Color.purple.cgColor] // swiftlint:disable:this force_cast
    expect(animation.duration) == 0.05
    expect(layer.test.solidColorAnimation) == nil
    expect(layer.test.animationGradientLayer) != nil
    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
  }

  func test_animation_animationGradientLayerZOrder() throws {
    // verify that the animation gradient layer is inserted below the layer's content sublayers, so that the animating
    // background doesn't cover the layer's content.

    // solid -> gradient
    do {
      // given: a layer with a solid background and a content sublayer
      let window = TestWindow()
      let layer = CALayer()
      layer.background = .color(.red)
      window.layer.addSublayer(layer)

      let contentLayer = CALayer()
      layer.addSublayer(contentLayer)

      // when: animating to a gradient background
      layer.animateBackground(to: .linearGradient(LinearGradientColor([.red, .blue])), timing: .easeInEaseOut(duration: 0.05))

      // then: background gradient layer at the bottom, animation gradient layer above it, content on top
      let backgroundGradientLayer = try layer.backgroundGradientLayer.unwrap()
      let animationGradientLayer = try layer.test.animationGradientLayer.unwrap()
      let sublayers = try layer.sublayers.unwrap()
      expect(sublayers.count) == 3
      expect(sublayers[0]) === backgroundGradientLayer
      expect(sublayers[1]) === animationGradientLayer
      expect(sublayers[2]) === contentLayer

      // then: after the animation completes, the background gradient layer stays below the content
      expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
      let finalSublayers = try layer.sublayers.unwrap()
      expect(finalSublayers.count) == 2
      expect(finalSublayers[0]) === backgroundGradientLayer
      expect(finalSublayers[1]) === contentLayer
    }

    // gradient -> gradient
    do {
      // given: a layer with a gradient background and a content sublayer
      let window = TestWindow()
      let layer = CALayer()
      layer.background = .linearGradient(LinearGradientColor([.red, .blue]))
      window.layer.addSublayer(layer)

      let contentLayer = CALayer()
      layer.addSublayer(contentLayer)

      // when: animating to another gradient background
      layer.animateBackground(to: .linearGradient(LinearGradientColor([.green, .yellow])), timing: .easeInEaseOut(duration: 0.05))

      // then: animation gradient layer sits between the background gradient layer and the content
      let backgroundGradientLayer = try layer.backgroundGradientLayer.unwrap()
      let animationGradientLayer = try layer.test.animationGradientLayer.unwrap()
      let sublayers = try layer.sublayers.unwrap()
      expect(sublayers.count) == 3
      expect(sublayers[0]) === backgroundGradientLayer
      expect(sublayers[1]) === animationGradientLayer
      expect(sublayers[2]) === contentLayer

      expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
    }

    // gradient -> solid
    do {
      // given: a layer with a gradient background and a content sublayer
      let window = TestWindow()
      let layer = CALayer()
      layer.background = .linearGradient(LinearGradientColor([.red, .blue]))
      window.layer.addSublayer(layer)

      let contentLayer = CALayer()
      layer.addSublayer(contentLayer)

      // when: animating to a solid background
      layer.animateBackground(to: .color(.green), timing: .easeInEaseOut(duration: 0.05))

      // then: the background gradient layer is removed, animation gradient layer stays below the content
      expect(layer.backgroundGradientLayer) == nil
      let animationGradientLayer = try layer.test.animationGradientLayer.unwrap()
      let sublayers = try layer.sublayers.unwrap()
      expect(sublayers.count) == 2
      expect(sublayers[0]) === animationGradientLayer
      expect(sublayers[1]) === contentLayer

      expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
    }

    // gradient -> solid, then retarget to gradient while the animation is in progress
    do {
      // given: a layer with an in-progress gradient -> solid background animation
      let window = TestWindow()
      let layer = CALayer()
      layer.background = .linearGradient(LinearGradientColor([.red, .blue]))
      window.layer.addSublayer(layer)

      let contentLayer = CALayer()
      layer.addSublayer(contentLayer)

      layer.animateBackground(to: .color(.green), timing: .easeInEaseOut(duration: 0.05))
      let animationGradientLayer = try layer.test.animationGradientLayer.unwrap()

      // when: animating to a gradient background, reusing the animation gradient layer
      layer.animateBackground(to: .linearGradient(LinearGradientColor([.purple, .orange])), timing: .easeInEaseOut(duration: 0.05))

      // then: the new background gradient layer is inserted below the reused animation gradient layer
      expect(layer.test.animationGradientLayer) === animationGradientLayer
      let backgroundGradientLayer = try layer.backgroundGradientLayer.unwrap()
      let sublayers = try layer.sublayers.unwrap()
      expect(sublayers.count) == 3
      expect(sublayers[0]) === backgroundGradientLayer
      expect(sublayers[1]) === animationGradientLayer
      expect(sublayers[2]) === contentLayer

      expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
    }
  }

  func test_inProgressGradientAnimation_linear() throws {
    let window = TestWindow()
    let layer = CALayer()
    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))
    window.layer.addSublayer(layer)

    // freeze the layer's timeline so that the in-progress animation state is deterministic, regardless of how busy/slow the test machine is.
    layer.speed = 0

    // start first animation
    let firstGradient = LinearGradientColor([.green, .yellow])
    layer.animateBackground(to: UnifiedColor.linearGradient(firstGradient), timing: .easeInEaseOut(duration: 0.1))
    let animationLayer = try layer.test.animationGradientLayer.unwrap()
    expect(animationLayer.type) == .axial
    expect(layer.test.animationGradientLayer) != nil

    // give the runloop a turn so the first animation is committed.
    wait(timeout: 0.05)

    // start second animation while first is in progress
    let secondGradient = LinearGradientColor([.purple, .orange])
    layer.animateBackground(to: UnifiedColor.linearGradient(secondGradient), timing: .easeInEaseOut(duration: 0.1))

    // verify that the animation layer is still the same instance and properly configured
    expect(layer.test.animationGradientLayer) === animationLayer
    expect(animationLayer.type) == .axial
    expect(animationLayer.colors as! [CGColor]) == [Color.purple, .orange].map(\.cgColor) // swiftlint:disable:this force_cast

    // verify animation exists on the layer
    expect(animationLayer.animation(forKey: "colors")) != nil
    expect(layer.test.animationGradientLayer) != nil

    // adding the second animation replaces the first one, which triggers the first animation's didStop callback on the
    // next runloop turn.
    // give the runloop a turn so the callback fires.
    wait(timeout: 0.05)
    expect(layer.test.animationGradientLayer) === animationLayer // the first animation's completion doesn't tear down the animation gradient layer

    // resume the layer's timeline so that the second animation can complete and clean up.
    layer.speed = 1
    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
  }

  func test_inProgressGradientAnimation_radial() throws {
    let window = TestWindow()
    let layer = CALayer()
    layer.background = .radialGradient(RadialGradientColor(colors: [.red, .blue], centerPoint: .center, endPoint: .topRight))
    window.layer.addSublayer(layer)

    // freeze the layer's timeline so that the in-progress animation state is deterministic, regardless of how busy/slow the test machine is.
    layer.speed = 0

    // start first animation
    let firstGradient = RadialGradientColor(colors: [.green, .yellow], centerPoint: .center, endPoint: .bottom)
    layer.animateBackground(to: UnifiedColor.radialGradient(firstGradient), timing: .easeInEaseOut(duration: 0.1))
    let animationLayer = try layer.test.animationGradientLayer.unwrap()
    expect(animationLayer.type) == .radial
    expect(layer.test.animationGradientLayer) != nil

    // give the runloop a turn so the first animation is committed.
    wait(timeout: 0.05)

    // Start second animation while first is in progress
    let secondGradient = RadialGradientColor(colors: [.purple, .orange], centerPoint: .topLeft, endPoint: .bottomRight)
    layer.animateBackground(to: UnifiedColor.radialGradient(secondGradient), timing: .easeInEaseOut(duration: 0.1))

    // verify that the animation layer is still the same instance and properly configured
    expect(layer.test.animationGradientLayer) === animationLayer
    expect(animationLayer.type) == .radial
    expect(animationLayer.colors as! [CGColor]) == [Color.purple, .orange].map(\.cgColor) // swiftlint:disable:this force_cast
    expect(animationLayer.startPoint) == UnitPoint.topLeft.cgPoint
    expect(animationLayer.endPoint) == UnitPoint.bottomRight.cgPoint

    // verify animation exists on the layer
    expect(animationLayer.animation(forKey: "colors")) != nil
    expect(layer.test.animationGradientLayer) != nil

    // adding the second animation replaces the first one, which triggers the first animation's didStop callback on the next runloop turn.
    // give the runloop a turn so the callback fires.
    wait(timeout: 0.05)
    expect(layer.test.animationGradientLayer) === animationLayer // the first animation's completion doesn't tear down the animation gradient layer

    // resume the layer's timeline so that the second animation can complete and clean up.
    layer.speed = 1
    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
  }

  func test_inProgressGradientAnimation_angular() throws {
    let window = TestWindow()
    let layer = CALayer()
    layer.background = .angularGradient(AngularGradientColor(colors: [.red, .blue], centerPoint: .center, aimingPoint: .top))
    window.layer.addSublayer(layer)

    // freeze the layer's timeline so that the in-progress animation state is deterministic, regardless of how busy/slow the test machine is.
    layer.speed = 0

    // start first animation
    let firstGradient = AngularGradientColor(colors: [.green, .yellow], centerPoint: .center, aimingPoint: .bottom)
    layer.animateBackground(to: UnifiedColor.angularGradient(firstGradient), timing: .easeInEaseOut(duration: 0.1))
    let animationLayer = try layer.test.animationGradientLayer.unwrap()
    expect(animationLayer.type) == .conic
    expect(layer.test.animationGradientLayer) != nil

    // give the runloop a turn so the first animation is committed. The frozen timeline
    // keeps the first animation in progress no matter how long this wait takes.
    wait(timeout: 0.05)

    // start second animation while first is in progress
    let secondGradient = AngularGradientColor(colors: [.purple, .orange], centerPoint: .topLeft, aimingPoint: .bottomRight)
    layer.animateBackground(to: UnifiedColor.angularGradient(secondGradient), timing: .easeInEaseOut(duration: 0.1))

    // verify that the animation layer is still the same instance and properly configured
    expect(layer.test.animationGradientLayer) === animationLayer
    expect(animationLayer.type) == .conic
    expect(animationLayer.colors as! [CGColor]) == [Color.purple, .orange].map(\.cgColor) // swiftlint:disable:this force_cast
    expect(animationLayer.startPoint) == UnitPoint.topLeft.cgPoint
    expect(animationLayer.endPoint) == UnitPoint.bottomRight.cgPoint

    // verify animation exists on the layer
    expect(animationLayer.animation(forKey: "colors")) != nil
    expect(layer.test.animationGradientLayer) != nil

    // adding the second animation replaces the first one, which triggers the first animation's didStop callback on the next runloop turn. give the runloop a turn so the callback fires.
    wait(timeout: 0.05)
    expect(layer.test.animationGradientLayer) === animationLayer // the first animation's completion doesn't tear down the animation gradient layer

    // resume the layer's timeline so that the second animation can complete and clean up.
    layer.speed = 1
    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
  }

  func test_inProgressGradientAnimation_animationGradientLayerHasSizeAnimation() throws {
    // verify that animating the layer size while animating the gradient color will add a size animation to the animation layer
    let window = TestWindow()
    let layer = CALayer()
    layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.layer.addSublayer(layer)

    // start gradient animation
    //
    // Note: this test can't use the frozen timeline (`layer.speed = 0`) approach that other in-progress animation tests
    // use: committing the size synchronization animations onto a frozen layer prevents the "colors" animation from ever
    // starting/completing on the render server, so the cleanup check at the end would never happen. instead, use a
    // duration long enough that the animation is reliably still in progress when the runloop turn below runs, even on a
    // busy/slow test machine.
    let firstGradient = LinearGradientColor([.red, .blue])
    layer.animateBackground(to: UnifiedColor.linearGradient(firstGradient), timing: .easeInEaseOut(duration: 1))
    let animationGradientLayer = try layer.test.animationGradientLayer.unwrap()

    // Verify initial state
    expect(animationGradientLayer.animationKeys()) == ["colors"]
    expect(animationGradientLayer.frame) == layer.bounds

    // Animate layer size while gradient animation is in progress
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 150), timing: .spring())

    let waitExpectation = expectation(description: "wait for size animation")

    RunLoop.main.perform {
      // Verify that the animation gradient layer has size synchronization animations
      expect(animationGradientLayer.animationKeys()) == ["colors", "position", "bounds.size"]

      // Verify that the frame is updated
      expect(animationGradientLayer.frame) == CGRect(x: 0, y: 0, width: 200, height: 150)

      // Verify that the animations are the expected types
      expect(animationGradientLayer.animation(forKey: "position")) != nil
      expect(animationGradientLayer.animation(forKey: "bounds.size")) != nil

      waitExpectation.fulfill()
    }

    wait(for: [waitExpectation])

    // Verify cleanup eventually happens
    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
  }

  func test_animation_mismatchedGradient() throws {
    // given: a layer in a window
    let window = TestWindow()
    let layer = CALayer()
    window.layer.addSublayer(layer)

    let linearGradient = LinearGradientColor([.red, .blue])
    let radialGradient = RadialGradientColor(colors: [.green, .yellow], centerPoint: .center, endPoint: .bottom)

    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      expect(message) == "mismatch gradient layer type"
    }

    // when: animating between mismatched gradient types
    layer.animateBackground(
      from: UnifiedColor.linearGradient(linearGradient),
      to: UnifiedColor.radialGradient(radialGradient),
      timing: .easeInEaseOut(duration: 0.05)
    )

    Assert.resetTestAssertionFailureHandler()

    // then: the animation is skipped, the new background is applied directly
    expect(layer.test.animationGradientLayer) == nil
    expect(layer.background) == .radialGradient(radialGradient)
    expect(layer.backgroundGradientLayer?.type) == CAGradientLayerType.radial
  }

  func test_animation_mismatchedGradient_inProgressAnimation() throws {
    // given: a layer with an in-progress gradient animation
    let window = TestWindow()
    let layer = CALayer()
    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))
    window.layer.addSublayer(layer)

    layer.animateBackground(to: .linearGradient(LinearGradientColor([.green, .yellow])), timing: .easeInEaseOut(duration: 0.05))
    let animationGradientLayer = try layer.test.animationGradientLayer.unwrap()
    expect(animationGradientLayer.superlayer) === layer

    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      expect(message) == "mismatch gradient layer type"
    }

    // when: retargeting to a different gradient type while the animation is in progress
    let radialGradient = RadialGradientColor(colors: [.purple, .orange], centerPoint: .center, endPoint: .bottom)
    layer.animateBackground(to: UnifiedColor.radialGradient(radialGradient), timing: .easeInEaseOut(duration: 0.05))

    Assert.resetTestAssertionFailureHandler()

    // then: the in-progress animation gradient layer is torn down immediately so that it doesn't cover the new
    // background, and the new background is applied directly
    expect(layer.test.animationGradientLayer) == nil
    expect(animationGradientLayer.superlayer) == nil
    expect(layer.background) == .radialGradient(radialGradient)
    expect(layer.backgroundGradientLayer?.type) == CAGradientLayerType.radial
  }

  func test_animation_gradientToGradient_differentColorCounts() throws {
    // given: a layer with a 2-color gradient background
    let window = TestWindow()
    let layer = CALayer()
    layer.background = .linearGradient(LinearGradientColor([.red, .blue]))
    window.layer.addSublayer(layer)

    // when: animating to a 3-color gradient
    let toGradient = LinearGradientColor([.green, .yellow, .purple], [0, 0.4, 1])
    layer.animateBackground(to: UnifiedColor.linearGradient(toGradient), timing: .easeInEaseOut(duration: 0.05))

    // then: the from colors/locations are padded to 3 stops (repeating the last one) so that Core Animation
    // interpolates instead of jumping discretely
    let animationLayer = try layer.test.animationGradientLayer.unwrap()

    let colorsAnimation = try (animationLayer.animation(forKey: "colors").unwrap() as? CABasicAnimation).unwrap()
    expect(colorsAnimation.fromValue as! [CGColor]) == [Color.red.cgColor, Color.blue.cgColor, Color.blue.cgColor] // swiftlint:disable:this force_cast
    expect(colorsAnimation.toValue as! [CGColor]) == [Color.green.cgColor, Color.yellow.cgColor, Color.purple.cgColor] // swiftlint:disable:this force_cast

    let locationsAnimation = try (animationLayer.animation(forKey: "locations").unwrap() as? CABasicAnimation).unwrap()
    expect(locationsAnimation.fromValue as! [NSNumber]) == [0, 1, 1] // swiftlint:disable:this force_cast
    expect(locationsAnimation.toValue as! [NSNumber]) == [0, 0.4, 1] // swiftlint:disable:this force_cast

    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))

    // given: the layer now has the 3-color gradient background
    // when: animating back to a 2-color gradient
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.red, .blue])), timing: .easeInEaseOut(duration: 0.05))

    // then: the to colors/locations are padded to 3 stops
    let animationLayer2 = try layer.test.animationGradientLayer.unwrap()

    let colorsAnimation2 = try (animationLayer2.animation(forKey: "colors").unwrap() as? CABasicAnimation).unwrap()
    expect(colorsAnimation2.fromValue as! [CGColor]) == [Color.green.cgColor, Color.yellow.cgColor, Color.purple.cgColor] // swiftlint:disable:this force_cast
    expect(colorsAnimation2.toValue as! [CGColor]) == [Color.red.cgColor, Color.blue.cgColor, Color.blue.cgColor] // swiftlint:disable:this force_cast

    let locationsAnimation2 = try (animationLayer2.animation(forKey: "locations").unwrap() as? CABasicAnimation).unwrap()
    expect(locationsAnimation2.fromValue as! [NSNumber]) == [0, 0.4, 1] // swiftlint:disable:this force_cast
    expect(locationsAnimation2.toValue as! [NSNumber]) == [0, 1, 1] // swiftlint:disable:this force_cast

    expect(layer.test.animationGradientLayer).toEventually(beEqual(to: nil))
  }
}
