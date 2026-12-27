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

    // then: the gradient still has the same corners
    expect(layer.backgroundGradientLayer) === gradientLayer
    expect(gradientLayer.cornerRadius) == 20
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
      expect(layer.animation(forKey: "backgroundColor")) != nil
      expect(self.runningAnimationKeys(of: layer)).toEventually(beNil())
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
      expect(layer.animation(forKey: "backgroundColor")) != nil
      expect(self.runningAnimationKeys(of: layer)).toEventually(beNil())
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
      expect(layer.animation(forKey: "backgroundColor")) != nil
      expect(self.runningAnimationKeys(of: layer)).toEventually(beNil())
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
      expect(layer.animation(forKey: "backgroundColor")) != nil
      expect(self.runningAnimationKeys(of: layer)).toEventually(beNil())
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
      expect(layer.animation(forKey: "backgroundColor")) != nil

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
      expect(layer.animation(forKey: "backgroundColor")) != nil

      // adding the second animation replaces the first one, which triggers the first animation's didStop callback on the next runloop turn.
      // give the runloop a turn so the callback fires.
      // the frozen timeline guarantees the second animation cannot complete during this wait.
      wait(timeout: 0.05)
      expect(layer.animation(forKey: "backgroundColor")) != nil // the first animation's completion doesn't affect the second one

      // resume the layer's timeline so that the second animation can complete and clean up.
      layer.speed = 1
      expect(self.runningAnimationKeys(of: layer)).toEventually(beNil())
    }
  }

  func test_animation_solidToGradient() throws {
    // given: a layer with a solid background and a content sublayer
    let (window, layer) = makeLayer(background: .color(.red))
    let contentLayer = CALayer()
    layer.addSublayer(contentLayer)

    // when: animating to a gradient
    let gradient = LinearGradientColor([.red, .blue, .yellow], [0, 0.2, 1], .topLeft, .bottomRight)
    layer.animateBackground(to: .linearGradient(gradient), timing: .easeInEaseOut(duration: 0.05))

    // then: the background's gradient layer animates from the solid color, below the content
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    expect(layer.sublayers) == [gradientLayer, contentLayer]
    expect(gradientLayer.type) == .axial
    expect(gradientLayer.locations) == [0, 0.2, 1]
    expect(gradientLayer.startPoint) == UnitPoint.topLeft.cgPoint
    expect(gradientLayer.endPoint) == UnitPoint.bottomRight.cgPoint
    expect(self.colors(of: gradientLayer)) == [Color.red, .blue, .yellow].map(\.cgColor)
    let animation = try colorsAnimation(of: gradientLayer)
    expect(animation.from) == [Color.red, .red, .red].map(\.cgColor)
    expect(animation.to) == [Color.red, .blue, .yellow].map(\.cgColor)
    expect(gradientLayer.animationKeys()) == ["colors"]
    expect(layer.backgroundColor) == nil

    // then: the gradient layer stays after the animation
    expect(self.runningAnimationKeys(of: gradientLayer)).toEventually(beNil())
    expect(layer.sublayers) == [gradientLayer, contentLayer]
    withExtendedLifetime(window) {}
  }

  func test_animation_gradientToSolid() throws {
    // given: a layer with a gradient background and a content sublayer
    let gradient = AngularGradientColor(colors: [.red, .blue, .yellow], locations: [0, 0.2, 1], startPoint: .topLeft, endPoint: .bottomRight)
    let (window, layer) = makeLayer(background: .angularGradient(gradient))
    let contentLayer = CALayer()
    layer.addSublayer(contentLayer)
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()

    // when: animating to a solid color
    layer.animateBackground(to: .color(.green), timing: .easeInEaseOut(duration: 0.05))

    // then: the same gradient layer animates to the solid color
    expect(layer.background) == .color(.green)
    expect(layer.sublayers) == [gradientLayer, contentLayer]
    expect(gradientLayer.type) == .conic
    let animation = try colorsAnimation(of: gradientLayer)
    expect(animation.from) == [Color.red, .blue, .yellow].map(\.cgColor)
    expect(animation.to) == [Color.green, .green, .green].map(\.cgColor)

    // then: the layer's own color shows when the gradient layer's animation ends, not before and not together with it
    let backgroundColorAnimation = try (layer.animation(forKey: "backgroundColor") as? CABasicAnimation).unwrap()
    expect(backgroundColorAnimation.fromValue as! CGColor) == Color.clear.cgColor // swiftlint:disable:this force_cast
    expect(backgroundColorAnimation.toValue as! CGColor) == Color.clear.cgColor // swiftlint:disable:this force_cast
    expect(backgroundColorAnimation.beginTime) == gradientLayer.animation(forKey: "colors")?.beginTime
    expect(backgroundColorAnimation.duration) == gradientLayer.animation(forKey: "colors")?.duration
    expect(layer.backgroundColor) == Color.green.cgColor
    expect(self.colors(of: gradientLayer).map(\.alpha)) == [0, 0, 0]

    // then: the gradient layer is removed after the animation
    expect(layer.backgroundGradientLayer).toEventually(beNil())
    expect(layer.sublayers) == [contentLayer]
    expect(layer.animationKeys()) == nil
    withExtendedLifetime(window) {}
  }

  func test_animation_gradientToGradient() throws {
    // given: a layer without a background
    let (window, layer) = makeLayer(background: nil)

    // when: animating from a gradient to another gradient
    let fromGradient = AngularGradientColor(colors: [.red, .blue, .yellow], locations: [0, 0.2, 1], startPoint: .topLeft, endPoint: .bottomRight)
    let toGradient = AngularGradientColor(colors: [.black, .green, .purple], locations: [0, 0.7, 1], startPoint: .topRight, endPoint: .bottom)
    layer.animateBackground(from: .angularGradient(fromGradient), to: .angularGradient(toGradient), timing: .easeInEaseOut(duration: 0.05))

    // then: everything that differs animates, and begins at the same time
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    expect(layer.sublayers) == [gradientLayer]
    expect(gradientLayer.type) == .conic
    expect(self.colors(of: gradientLayer)) == [Color.black, .green, .purple].map(\.cgColor)
    expect(gradientLayer.locations) == [0, 0.7, 1]
    expect(gradientLayer.startPoint) == UnitPoint.topRight.cgPoint
    expect(gradientLayer.endPoint) == UnitPoint.bottom.cgPoint
    expect(gradientLayer.animationKeys()) == ["colors", "locations", "startPoint", "endPoint"]
    let beginTimes = try gradientLayer.animationKeys().unwrap().compactMap { gradientLayer.animation(forKey: $0)?.beginTime }
    expect(Set(beginTimes).count) == 1
    let animation = try colorsAnimation(of: gradientLayer)
    expect(animation.from) == [Color.red, .blue, .yellow].map(\.cgColor)
    expect(animation.to) == [Color.black, .green, .purple].map(\.cgColor)

    expect(self.runningAnimationKeys(of: gradientLayer)).toEventually(beNil())
    expect(layer.backgroundGradientLayer) === gradientLayer
    withExtendedLifetime(window) {}
  }

  func test_animation_clear_keepsGradientColors() throws {
    // given: a layer without a background
    let (window, layer) = makeLayer(background: nil)
    let clearColors = [Color.red, .blue].map { $0.withAlphaComponent(0).cgColor }

    // when: animating to a gradient
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.red, .blue])), timing: .easeInEaseOut(duration: 0.05))

    // then: the gradient's own colors fade in
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    expect(try self.colorsAnimation(of: gradientLayer).from) == clearColors
    expect(self.runningAnimationKeys(of: gradientLayer)).toEventually(beNil())

    // when: animating to no background
    layer.animateBackground(to: nil, timing: .easeInEaseOut(duration: 0.05))

    // then: the gradient's own colors fade out
    expect(try self.colorsAnimation(of: gradientLayer).to) == clearColors
    expect(layer.backgroundGradientLayer).toEventually(beNil())
    withExtendedLifetime(window) {}
  }

  func test_animation_colorAndOpacity() throws {
    // given: a layer with a gradient background, with its time stopped
    let from = LinearGradientColor([Color.blue.withAlphaComponent(0.2), .red])
    let to = LinearGradientColor([Color.red.withAlphaComponent(0.8), .blue])
    let (window, layer) = makeLayer(background: .linearGradient(from))
    layer.speed = 0

    // when: animating to a gradient with another opacity
    layer.animateBackground(to: .linearGradient(to), timing: .linear(duration: 1, delay: 2, speed: 2))

    // then: the colors are mixed with their opacity, with the same timing as a solid color
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    let keyframes = try (gradientLayer.animation(forKey: "colors") as? CAKeyframeAnimation).unwrap()
    let values = try (keyframes.values as? [[CGColor]]).unwrap()
    expect(values.count) == 31 // for half a second on screen
    let middle = values[15].map { $0.components ?? [] }
    expect(middle[0][0]).to(beApproximatelyEqual(to: 0.8, within: 1e-6))
    expect(middle[0][2]).to(beApproximatelyEqual(to: 0.2, within: 1e-6))
    expect(middle[0][3]).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
    expect(middle[1][0]).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
    expect(middle[1][3]) == 1

    let solidLayer = CALayer()
    layer.addSublayer(solidLayer)
    solidLayer.animateBackground(from: .color(.red), to: .color(.blue), timing: .linear(duration: 1, delay: 2, speed: 2))
    let solidAnimation = try solidLayer.animation(forKey: "backgroundColor").unwrap()
    expect(keyframes.beginTime).to(beApproximatelyEqual(to: solidAnimation.beginTime, within: 1e-3))
    expect(keyframes.duration) == solidAnimation.duration
    expect(keyframes.speed) == solidAnimation.speed
    expect(keyframes.fillMode) == solidAnimation.fillMode

    // then: the gradient has the final colors
    expect(self.colors(of: gradientLayer)) == to.colors.map(\.cgColor)
    withExtendedLifetime(window) {}
  }

  func test_animation_colorOrOpacity() throws {
    let gradients: [(from: LinearGradientColor, to: LinearGradientColor)] = [
      (LinearGradientColor([.red, .blue]), LinearGradientColor([.green, .yellow])),
      (LinearGradientColor([.red, .blue]), LinearGradientColor([Color.red.withAlphaComponent(0.2), Color.blue.withAlphaComponent(0.6)])),
      // the same colors in another color space
      (LinearGradientColor([Color(white: 0, alpha: 1), Color(white: 1, alpha: 1)]), LinearGradientColor([Color(red: 0, green: 0, blue: 0, alpha: 0.5), Color(red: 1, green: 1, blue: 1, alpha: 0.5)])),
    ]
    for (from, to) in gradients {
      // given: a layer with a gradient background
      let (window, layer) = makeLayer(background: .linearGradient(from))

      // when: only the colors, or only their opacity, animate
      layer.animateBackground(to: .linearGradient(to), timing: .linear(duration: 1))

      // then: it needs no keyframes
      let animation = try colorsAnimation(of: layer.backgroundGradientLayer.unwrap())
      expect(animation.from) == from.colors.map(\.cgColor)
      expect(animation.to) == to.colors.map(\.cgColor)
      withExtendedLifetime(window) {}
    }
  }

  func test_animation_pattern() throws {
    // given: a layer with a gradient background that has a pattern
    let pattern = Color(patternImage: .imageWithColor(.red))
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([pattern, .red])))

    // when: animating to translucent colors
    let to = LinearGradientColor([Color.blue.withAlphaComponent(0.5), .blue])
    layer.animateBackground(to: .linearGradient(to), timing: .linear(duration: 1))

    // then: the pattern can't be mixed, so there are no keyframes
    let animation = try colorsAnimation(of: layer.backgroundGradientLayer.unwrap())
    expect(animation.to) == to.colors.map(\.cgColor)
    withExtendedLifetime(window) {}
  }

  func test_inProgressAnimation_colorAndOpacity() throws {
    // given: a layer in the middle of an animation of the colors and their opacity, with its time stopped
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([Color.blue.withAlphaComponent(0.2), .red])))
    layer.speed = 0
    layer.animateBackground(to: .linearGradient(LinearGradientColor([Color.red.withAlphaComponent(0.8), .blue])), timing: .linear(duration: 1))
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    layer.timeOffset = try gradientLayer.animation(forKey: "colors").unwrap().beginTime + 0.5
    CATransaction.flush()

    // when: animating to a solid color
    layer.animateBackground(to: .color(Color.green.withAlphaComponent(0.1)), timing: .linear(duration: 0.1))

    // then: it starts from the colors on screen
    let keyframes = try (gradientLayer.animation(forKey: "colors") as? CAKeyframeAnimation).unwrap()
    let first = try (keyframes.values?.first as? [CGColor]).unwrap().map { $0.components ?? [] }
    for (color, expected) in zip(first, [[0.8, 0, 0.2, 0.5], [0.5, 0, 0.5, 1]]) {
      for (component, expectedComponent) in zip(color, expected) {
        expect(component).to(beApproximatelyEqual(to: expectedComponent, within: 0.01))
      }
    }

    // then: the gradient layer is removed after the animation
    expect(layer.backgroundGradientLayer) === gradientLayer
    layer.speed = 1
    layer.timeOffset = 0
    expect(layer.backgroundGradientLayer).toEventually(beNil())
    withExtendedLifetime(window) {}
  }

  func test_animation_colorAndOpacity_timing() throws {
    // given: a layer with its time stopped, and two gradients with other colors and opacity
    let from = LinearGradientColor([Color.blue.withAlphaComponent(0.2), .red])
    let to = LinearGradientColor([Color.red.withAlphaComponent(0.8), .blue])
    let (window, layer) = makeLayer(background: .linearGradient(from))
    layer.speed = 0

    // when: animating in a transaction with another timing function than the timing's
    CATransaction.begin()
    CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
    layer.animateBackground(to: .linearGradient(to), timing: .easeIn(duration: 1))
    CATransaction.commit()

    // then: the colors follow the timing's own curve once
    var keyframes = try (layer.backgroundGradientLayer?.animation(forKey: "colors") as? CAKeyframeAnimation).unwrap()
    let middle = try (keyframes.values?[30] as? [CGColor]).unwrap()
    expect(middle[0].alpha).to(beApproximatelyEqual(to: 0.2 + 0.6 * 0.3154, within: 1e-3)) // ease in is at 0.3154 halfway
    expect(keyframes.timingFunction) == nil

    // when: a slow animation takes a second
    layer.animateBackground(from: .linearGradient(from), to: .linearGradient(to), timing: .linear(duration: 0.01, speed: 0.01))

    // then: it has keyframes for a second
    keyframes = try (layer.backgroundGradientLayer?.animation(forKey: "colors") as? CAKeyframeAnimation).unwrap()
    expect(keyframes.values?.count) == 61

    // when: animating with a spring that never ends
    layer.animateBackground(from: .linearGradient(from), to: .linearGradient(to), timing: .spring(dampingRatio: 0, response: 0.5))

    // then: it has no keyframes
    expect(try self.colorsAnimation(of: layer.backgroundGradientLayer.unwrap()).to) == to.colors.map(\.cgColor)
    withExtendedLifetime(window) {}
  }

  func test_animation_colorAndOpacity_clearStops() throws {
    // given: a layer with its time stopped
    let color = LinearGradientColor([.blue, .green])
    let (window, layer) = makeLayer(background: .linearGradient(color))
    layer.speed = 0

    for alpha in [0, 0.05] {
      // when: animating from or to a stop that is nearly clear next to one that isn't
      let fading = LinearGradientColor([.red, Color.red.withAlphaComponent(alpha)])
      layer.animateBackground(from: .linearGradient(fading), to: .linearGradient(color), timing: .linear(duration: 1))
      let fromFading = try colorsAnimation(of: layer.backgroundGradientLayer.unwrap())
      layer.animateBackground(from: .linearGradient(color), to: .linearGradient(fading), timing: .linear(duration: 1))
      let toFading = try colorsAnimation(of: layer.backgroundGradientLayer.unwrap())

      // then: it has no keyframes, which would jump to the other color
      expect(fromFading.from) == fading.colors.map(\.cgColor)
      expect(toFading.to) == fading.colors.map(\.cgColor)
    }

    // when: animating from a gradient that is clear everywhere
    layer.animateBackground(from: .linearGradient(LinearGradientColor([.clear, .clear])), to: .linearGradient(color), timing: .linear(duration: 1))

    // then: the other colors fade in
    let keyframes = try (layer.backgroundGradientLayer?.animation(forKey: "colors") as? CAKeyframeAnimation).unwrap()
    let middle = try (keyframes.values?[30] as? [CGColor]).unwrap()
    expect(middle[0].components?[2] ?? 0).to(beApproximatelyEqual(to: 1, within: 1e-6))
    expect(middle[0].alpha).to(beApproximatelyEqual(to: 0.5, within: 1e-6))
    withExtendedLifetime(window) {}
  }

  func test_animation_delay() throws {
    // given: a layer with a gradient background
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .red])))

    // when: animating to a solid color after a delay
    layer.animateBackground(to: .color(.blue), timing: .linear(duration: 1, delay: 5))
    wait(timeout: 0.05)

    // then: the layer still shows the gradient
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    expect(try self.colors(of: gradientLayer.presentation().unwrap())) == [Color.red, .red].map(\.cgColor)
    expect(layer.presentation()?.backgroundColor?.alpha) == 0
    withExtendedLifetime(window) {}
  }

  func test_animation_noDuration() {
    // given: a layer with a gradient background
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .blue])))

    // when: animating to a solid color in no time
    layer.animateBackground(to: .color(.green), timing: .linear(duration: 0))

    // then: only the solid color is left
    expect(layer.backgroundGradientLayer) == nil
    expect(layer.sublayers) == nil
    expect(layer.backgroundColor) == Color.green.cgColor
    expect(layer.animationKeys()) == nil
    withExtendedLifetime(window) {}
  }

  func test_inProgressAnimation_toGradient() throws {
    let gradients: [(first: UnifiedColor, second: UnifiedColor, type: CAGradientLayerType)] = [
      (
        .linearGradient(LinearGradientColor([.green, .yellow])),
        .linearGradient(LinearGradientColor([.purple, .orange])),
        .axial
      ),
      (
        .radialGradient(RadialGradientColor(colors: [.green, .yellow], centerPoint: .center, endPoint: .bottom)),
        .radialGradient(RadialGradientColor(colors: [.purple, .orange], centerPoint: .topLeft, endPoint: .bottomRight)),
        .radial
      ),
      (
        .angularGradient(AngularGradientColor(colors: [.green, .yellow], centerPoint: .center, aimingPoint: .bottom)),
        .angularGradient(AngularGradientColor(colors: [.purple, .orange], centerPoint: .topLeft, aimingPoint: .bottomRight)),
        .conic
      ),
    ]
    for (first, second, type) in gradients {
      // given: a layer whose background is about to animate from red to a gradient, with its time stopped
      let (window, layer) = makeLayer(background: .color(.red))
      layer.speed = 0
      layer.animateBackground(to: first, timing: .easeInEaseOut(duration: 0.1))
      let gradientLayer = try layer.backgroundGradientLayer.unwrap()
      wait(timeout: 0.05)

      // when: animating to another gradient
      layer.animateBackground(to: second, timing: .easeInEaseOut(duration: 0.1))

      // then: the same gradient layer animates from the color on screen
      expect(layer.backgroundGradientLayer) === gradientLayer
      expect(gradientLayer.type) == type
      let animation = try colorsAnimation(of: gradientLayer)
      expect(animation.from) == [Color.red, .red].map(\.cgColor)
      expect(animation.to) == [Color.purple, .orange].map(\.cgColor)

      // then: the first animation's end doesn't affect the second one
      wait(timeout: 0.05)
      expect(gradientLayer.animation(forKey: "colors")) != nil

      // when: the layer's time goes on
      layer.speed = 1

      // then: the gradient stays after the animation
      expect(self.runningAnimationKeys(of: gradientLayer)).toEventually(beNil())
      expect(layer.backgroundGradientLayer) === gradientLayer
      withExtendedLifetime(window) {}
    }
  }

  func test_inProgressAnimation_gradientToSolid_thenGradient() throws {
    // given: a layer whose background is about to animate from a gradient to a solid color, with its time stopped
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .blue])))
    layer.speed = 0
    layer.animateBackground(to: .color(.green), timing: .easeInEaseOut(duration: 0.1))
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    wait(timeout: 0.05)

    // when: animating to a gradient
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.purple, .orange])), timing: .easeInEaseOut(duration: 0.1))

    // then: the same gradient layer animates from the colors on screen
    expect(layer.backgroundGradientLayer) === gradientLayer
    expect(try self.colorsAnimation(of: gradientLayer).from) == [Color.red, .blue].map(\.cgColor)
    expect(layer.backgroundColor) == nil
    expect(layer.animation(forKey: "backgroundColor")) == nil

    // then: the end of the first animation doesn't remove it
    layer.speed = 1
    expect(self.runningAnimationKeys(of: gradientLayer)).toEventually(beNil())
    wait(timeout: 0.05)
    expect(layer.backgroundGradientLayer) === gradientLayer
    withExtendedLifetime(window) {}
  }

  func test_inProgressAnimation_gradientToSolid_thenSolid() throws {
    // given: a layer whose background is about to animate from a gradient to a solid color, with its time stopped
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .blue])))
    layer.speed = 0
    layer.animateBackground(to: .color(.green), timing: .easeInEaseOut(duration: 0.1))
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    wait(timeout: 0.05)

    // when: animating to another solid color
    layer.animateBackground(to: .color(.yellow), timing: .easeInEaseOut(duration: 0.1))

    // then: the same gradient layer animates from the colors on screen
    let animation = try colorsAnimation(of: gradientLayer)
    expect(animation.from) == [Color.red, .blue].map(\.cgColor)
    expect(animation.to) == [Color.yellow, .yellow].map(\.cgColor)

    // then: it's removed after the animation
    layer.speed = 1
    expect(layer.backgroundGradientLayer).toEventually(beNil())
    expect(layer.backgroundColor) == Color.yellow.cgColor
    withExtendedLifetime(window) {}
  }

  func test_inProgressAnimation_toGradient_notShownYet() throws {
    let backgrounds: [(background: UnifiedColor?, color: Color)] = [(.color(.red), .red), (nil, .clear)]
    for (background, color) in backgrounds {
      // given: a layer whose background is about to animate to a gradient
      let (window, layer) = makeLayer(background: background)
      layer.animateBackground(to: .linearGradient(LinearGradientColor([.green, .yellow])), timing: .linear(duration: 5))

      // when: animating to another gradient before the first one shows
      layer.animateBackground(to: .linearGradient(LinearGradientColor([.purple, .orange])), timing: .linear(duration: 5))

      // then: it animates from the color on screen
      let animation = try colorsAnimation(of: layer.backgroundGradientLayer.unwrap())
      let expected = color == .clear ? [Color.purple, .orange].map { $0.withAlphaComponent(0).cgColor } : [color.cgColor, color.cgColor]
      expect(animation.from) == expected
      withExtendedLifetime(window) {}
    }
  }

  func test_inProgressAnimation_paddedLocations() throws {
    // given: a layer that shows a 2-color gradient, during the delay of an animation to a 3-color gradient
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .blue])))
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.green, .yellow, .purple])), timing: .linear(duration: 1, delay: 5))
    CATransaction.flush()

    // when: animating back to a 2-color gradient
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.black, .white])), timing: .linear(duration: 5))
    CATransaction.flush()

    // then: there are as many locations as colors
    let shownLayer = try layer.backgroundGradientLayer.unwrap().presentation().unwrap()
    expect(self.colors(of: shownLayer).count) == 3
    expect(shownLayer.locations) == [0, 1, 1]
    withExtendedLifetime(window) {}
  }

  func test_gradientSet_duringAnimation() throws {
    let backgrounds: [UnifiedColor] = [.linearGradient(LinearGradientColor([.red, .blue])), .color(.red)]
    for background in backgrounds {
      // given: a layer whose background animates to a solid color
      let (window, layer) = makeLayer(background: background)
      layer.animateBackground(to: .color(.green), timing: .linear(duration: 5))
      wait(timeout: 0.05)

      // when: a gradient is set
      layer.background = .linearGradient(LinearGradientColor([.purple, .orange]))

      // then: only the gradient shows
      expect(layer.animationKeys()) == nil
      expect(try layer.backgroundGradientLayer.unwrap().animationKeys()) == nil

      // then: the next animation starts from it
      layer.animateBackground(to: .color(.black), timing: .linear(duration: 5))
      expect(try self.colorsAnimation(of: layer.backgroundGradientLayer.unwrap()).from) == [Color.purple, .orange].map(\.cgColor)
      withExtendedLifetime(window) {}
    }
  }

  func test_backgroundSet_duringAnimation() throws {
    // given: a layer whose background animates from a gradient to a solid color
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .blue])))
    layer.animateBackground(to: .color(.green), timing: .easeInEaseOut(duration: 5))
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()

    // when: the same color is set
    layer.background = .color(.green)

    // then: the animation goes on
    expect(layer.backgroundGradientLayer) === gradientLayer
    expect(gradientLayer.animation(forKey: "colors")) != nil

    // when: another color is set
    CATransaction.disableAnimations {
      layer.background = .color(.yellow)
    }

    // then: it shows right away
    expect(layer.backgroundGradientLayer) == nil
    expect(layer.sublayers) == nil
    expect(layer.backgroundColor) == Color.yellow.cgColor
    expect(layer.animationKeys()) == nil
    withExtendedLifetime(window) {}
  }

  func test_backgroundSet_nil_duringAnimationToNil() throws {
    // given: a layer whose gradient background fades out
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .blue])))
    layer.animateBackground(to: nil, timing: .linear(duration: 5))
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()

    // when: the background is removed
    layer.background = nil

    // then: the animation goes on
    expect(layer.backgroundGradientLayer) === gradientLayer
    expect(gradientLayer.animation(forKey: "colors")) != nil
    withExtendedLifetime(window) {}
  }

  func test_animation_withResize() throws {
    // given: a layer whose background animates to a gradient
    let (window, layer) = makeLayer(background: nil)
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.red, .blue])), timing: .easeInEaseOut(duration: 0.3))
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()

    // when: the layer resizes
    layer.animateFrame(to: CGRect(x: 0, y: 0, width: 200, height: 150), timing: .spring())

    // then: the gradient layer follows, and its colors still animate
    expect(gradientLayer.animationKeys()) == ["colors", "position", "bounds.size"]
    expect(gradientLayer.frame) == CGRect(x: 0, y: 0, width: 200, height: 150)
    withExtendedLifetime(window) {}
  }

  func test_animation_mismatchedGradient() throws {
    // given: a layer whose background animates to a linear gradient
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .blue])))
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.green, .yellow])), timing: .easeInEaseOut(duration: 5))

    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      expect(message) == "mismatch gradient layer type"
    }

    // when: animating to another type of gradient
    let radialGradient = RadialGradientColor(colors: [.purple, .orange], centerPoint: .center, endPoint: .bottom)
    layer.animateBackground(to: .radialGradient(radialGradient), timing: .easeInEaseOut(duration: 5))

    Assert.resetTestAssertionFailureHandler()

    // then: the new gradient shows right away
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()
    expect(layer.background) == .radialGradient(radialGradient)
    expect(layer.sublayers) == [gradientLayer]
    expect(gradientLayer.type) == .radial
    expect(gradientLayer.animationKeys()) == nil
    withExtendedLifetime(window) {}
  }

  func test_animation_gradientToGradient_differentColorCounts() throws {
    // given: a layer with a 2-color gradient background
    let (window, layer) = makeLayer(background: .linearGradient(LinearGradientColor([.red, .blue])))
    let gradientLayer = try layer.backgroundGradientLayer.unwrap()

    // when: animating to a 3-color gradient
    let toGradient = LinearGradientColor([.green, .yellow, .purple], [0, 0.4, 1])
    layer.animateBackground(to: .linearGradient(toGradient), timing: .easeInEaseOut(duration: 0.05))

    // then: the from colors/locations are padded to 3 stops (repeating the last one) so that Core Animation
    // interpolates instead of jumping discretely
    var animation = try colorsAnimation(of: gradientLayer)
    expect(animation.from) == [Color.red, .blue, .blue].map(\.cgColor)
    expect(animation.to) == [Color.green, .yellow, .purple].map(\.cgColor)
    var locationsAnimation = try (gradientLayer.animation(forKey: "locations") as? CABasicAnimation).unwrap()
    expect(locationsAnimation.fromValue as? [NSNumber]) == [0, 1, 1]
    expect(locationsAnimation.toValue as? [NSNumber]) == [0, 0.4, 1]
    expect(self.runningAnimationKeys(of: gradientLayer)).toEventually(beNil())

    // when: animating back to a 2-color gradient
    layer.animateBackground(to: .linearGradient(LinearGradientColor([.red, .blue])), timing: .easeInEaseOut(duration: 0.05))

    // then: the to colors/locations are padded to 3 stops, and the gradient itself has 2
    animation = try colorsAnimation(of: gradientLayer)
    expect(animation.from) == [Color.green, .yellow, .purple].map(\.cgColor)
    expect(animation.to) == [Color.red, .blue, .blue].map(\.cgColor)
    locationsAnimation = try (gradientLayer.animation(forKey: "locations") as? CABasicAnimation).unwrap()
    expect(locationsAnimation.fromValue as? [NSNumber]) == [0, 0.4, 1]
    expect(locationsAnimation.toValue as? [NSNumber]) == [0, 1, 1]
    expect(self.colors(of: gradientLayer)) == [Color.red, .blue].map(\.cgColor)
    expect(gradientLayer.locations) == [0, 1]
    withExtendedLifetime(window) {}
  }

  // MARK: - Helpers

  /// Returns a layer in a window, which has to be kept.
  private func makeLayer(background: UnifiedColor?) -> (window: TestWindow, layer: CALayer) {
    let window = TestWindow()
    let layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    layer.background = background
    window.layer.addSublayer(layer)
    CATransaction.flush()
    return (window, layer)
  }

  /// Returns the keys of the animations that haven't finished. Finished ones are only removed at a commit.
  private func runningAnimationKeys(of layer: CALayer) -> [String]? {
    layer.setNeedsLayout()
    CATransaction.flush()
    return layer.animationKeys()
  }

  private func colors(of layer: CAGradientLayer) -> [CGColor] {
    layer.colors as! [CGColor] // swiftlint:disable:this force_cast
  }

  private func colorsAnimation(of layer: CAGradientLayer) throws -> (from: [CGColor], to: [CGColor]) {
    let animation = try (layer.animation(forKey: "colors") as? CABasicAnimation).unwrap()
    return (animation.fromValue as! [CGColor], animation.toValue as! [CGColor]) // swiftlint:disable:this force_cast
  }
}
