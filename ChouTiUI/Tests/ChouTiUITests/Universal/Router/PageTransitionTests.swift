//
//  PageTransitionTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/3/26.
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

import ComposeUI
@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

@MainActor
class PageTransitionTests: XCTestCase {

  // MARK: - Slide

  func test_slide() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let position = layer.position

    // when: slide it from the left
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))

    // then: a spring brings it to where it is
    expect(layer.position) == position
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.keyPath) == "position"
    expect(slide.fromValue as? CGPoint) == CGPoint(x: -30, y: 0)
    expect(slide.toValue as? CGPoint) == .zero
    expect(slide.isAdditive) == true
    expect(slide.duration) == PageTransition.slideDuration
    expect(slide.delegate) == nil
  }

  func test_slide_addsUp() throws {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: -30, y: 0))

    // when: slide it again
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: 10, y: 0))

    // then: both slides run
    let offsets = try view.unsafeLayer.animationKeys().unwrap().map { (view.unsafeLayer.animation(forKey: $0) as? CABasicAnimation)?.fromValue as? CGPoint }
    expect(offsets) == [CGPoint(x: -30, y: 0), CGPoint(x: 10, y: 0)]
  }

  func test_slide_end() {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    var endCount = 0

    // when: slide it
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: -30, y: 0), key: "key", end: { endCount += 1 })

    // then: the block is called once the slide ends
    expect(view.unsafeLayer.animationKeys()) == ["key"]
    expect(endCount) == 0
    expect(endCount).toEventually(beEqual(to: 1))
    expect(view.unsafeLayer.animationKeys()) == nil
  }

  func test_slideAway() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let position = layer.position

    // when: slide it away to the right
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0))

    // then: it stays where it is itself, and animations keep it away, starting from where it is
    expect(layer.position) == position
    let away = try (layer.animation(forKey: "page-transition-away") as? CABasicAnimation).unwrap()
    expect(away.fromValue as? CGPoint) == CGPoint(x: 30, y: 0)
    expect(away.toValue as? CGPoint) == CGPoint(x: 30, y: 0)
    expect(away.isAdditive) == true
    expect(away.duration) == .infinity
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.fromValue as? CGPoint) == CGPoint(x: -30, y: 0)
    expect(slide.toValue as? CGPoint) == .zero
  }

  func test_slideAway_comesBack() throws {
    // given: a view in a window that slides away
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0))

    // when: slide it to where it is
    PageTransition.slide(layer, from: CGPoint(x: 50, y: 0))

    // then: nothing keeps it away, and the slides add up
    expect(layer.animation(forKey: "page-transition-away")) == nil
    expect(try slideOffsets(of: layer)) == [-30, 50]

    // when: slide it away again
    PageTransition.slideAway(layer, to: CGPoint(x: 40, y: 0))

    // then: it's kept away there, and the slides add up
    expect((layer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint) == CGPoint(x: 40, y: 0)
    expect(try slideOffsets(of: layer)) == [-30, 50, -40]
  }

  func test_slideAway_end() {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    var endCount = 0

    // when: slide it away
    PageTransition.slideAway(view.unsafeLayer, to: CGPoint(x: 30, y: 0), end: { endCount += 1 })

    // then: the block is called once the slide ends, and the view is still away
    expect(endCount) == 0
    expect(endCount).toEventually(beEqual(to: 1))
    expect(view.unsafeLayer.animationKeys()) == ["page-transition-away"]
  }

  // MARK: - Fade

  func test_fade() throws {
    // given: a layer
    let layer = CALayer()

    // when: fade it in after a delay
    PageTransition.fade(layer, from: 0.25, to: 0.75, delay: 1, duration: 3, curve: .easeOut)

    // then: it waits, and then fades
    expect(layer.opacity) == 0.75
    let fade = try (layer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
    expect(fade.keyPath) == "opacity"
    expect(fade.values as? [Float]) == [0.25, 0.25, 0.75]
    expect(fade.keyTimes) == [0, 0.25, 1]
    expect(fade.timingFunctions) == [CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(name: .easeOut)]
    expect(fade.duration) == 4
  }

  func test_fade_withoutWait() throws {
    // given: a partly visible layer
    let layer = CALayer()
    layer.opacity = 0.5

    // when: fade it out
    PageTransition.fade(layer, to: 0, duration: 1, curve: .linear)

    // then: it fades from how visible it is, without a wait
    expect(layer.opacity) == 0
    let fade = try (layer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
    expect(fade.values as? [Float]) == [0.5, 0.5, 0]
    expect(fade.keyTimes) == [0, 0, 1]
    expect(fade.duration) == 1

    // when: stop the fade
    PageTransition.stopFade(layer)

    // then: it's gone
    expect(layer.animationKeys()) == nil
  }

  func test_fade_turnsAround() throws {
    // given: a view in a window that is partly faded in
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.fade(layer, from: 0.25, to: 1, delay: 60, duration: 1, curve: .easeOut)
    CATransaction.flush()

    // when: fade it out
    PageTransition.fade(layer, to: 0, duration: 1, curve: .easeOut)

    // then: it fades from what it shows
    expect(layer.animationKeys()) == ["opacity"]
    expect((layer.animation(forKey: "opacity") as? CAKeyframeAnimation)?.values as? [Float]) == [0.25, 0.25, 0]
  }

  // MARK: - Hold

  func test_catchPosition_atRest() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer

    // when: catch it
    let position = PageTransition.catchPosition(layer)

    // then: it's held where it is
    expect(position) == layer.position
    expect(layer.animationKeys()) == ["page-transition-hold-position"]
    expect(try holdOffset(of: layer)) == .zero
  }

  func test_catchPosition_newSlide() throws {
    // given: a view in a window with a slide that isn't on screen yet
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    var endCount = 0
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0), key: "key", end: { endCount += 1 })

    // when: catch it
    let position = PageTransition.catchPosition(layer)

    // then: it's held where the slide begins, and the slide stops without ending
    expect(position) == CGPoint(x: layer.position.x - 30, y: layer.position.y)
    expect(layer.animationKeys()) == ["page-transition-hold-position"]
    expect(try holdOffset(of: layer)) == CGPoint(x: -30, y: 0)
    wait(timeout: 0.1)
    expect(endCount) == 0
  }

  func test_catchPosition_slideOnScreen() throws {
    // given: a view in a window with a slide on screen
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))
    CATransaction.flush()

    // freeze the layer's time 0.1 s into the slide, so the slide shows mid-way however busy the run loop is
    let slide = try layer.animation(forKey: layer.animationKeys().unwrap().first.unwrap()).unwrap()
    layer.speed = 0
    layer.timeOffset = slide.beginTime + 0.1
    CATransaction.flush()

    // when: catch it
    let position = PageTransition.catchPosition(layer)

    // then: it's held where it shows, past where the slide began
    expect(position.x > layer.position.x - 30) == true
    expect(position.x < layer.position.x) == true
    expect(try holdOffset(of: layer).x) == position.x - layer.position.x
  }

  func test_catchPosition_atCurrentTime() throws {
    // given: a layer 50 ms into a push that slides it 300 points
    let layer = CALayer()
    PageTransition.slide(layer, from: CGPoint(x: 300, y: 0))
    let push = try (layer.animation(forKey: "position")?.copy() as? CASpringAnimation).unwrap()
    layer.removeAllAnimations()
    wait(timeout: 0.01)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    push.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - 0.05
    layer.add(push, forKey: "push")

    // when: a pop adds its slide, which reads the animation clock, and the layer is caught 100 ms later in this turn
    layer.position.x = 300
    PageTransition.slide(layer, from: CGPoint(x: -300, y: 0))
    Thread.sleep(forTimeInterval: 0.1)
    let position = PageTransition.catchPosition(layer)

    // then: it's caught where the push is at least 150 ms in, with less than 100 points of it left, instead of where
    // it was when the clock was read, with about 230 points left
    expect(position.x < 100) == true
  }

  func test_catchPosition_away() throws {
    // given: a view in a window that slides away
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    var endCount = 0
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0), end: { endCount += 1 })

    // when: catch it, and let it go after a move
    let position = PageTransition.catchPosition(layer)
    PageTransition.holdPosition(layer, at: CGPoint(x: position.x + 10, y: position.y), velocity: .zero)
    PageTransition.release(layer)

    // then: it slides on from where it's held to where it's away, and stays away
    expect(position) == layer.position
    expect(try slideOffsets(of: layer)) == [-20]
    expect((layer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint) == CGPoint(x: 30, y: 0)
    expect(layer.animation(forKey: "page-transition-hold-position")) == nil

    // then: the slide that the catch stopped ends with the new slide
    expect(endCount) == 0
    expect(endCount).toEventually(beEqual(to: 1))
    expect(layer.animationKeys()) == ["page-transition-away"]
  }

  func test_catchPosition_twice() throws {
    // given: a view in a window that slides away, and is caught
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    var endCount = 0
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0), end: { endCount += 1 })
    let position = PageTransition.catchPosition(layer)
    PageTransition.holdPosition(layer, at: CGPoint(x: position.x + 10, y: position.y), velocity: .zero)

    // when: catch it again
    let caughtPosition = PageTransition.catchPosition(layer)

    // then: it stays where it's held, and keeps where it rests and the slide that the first catch stopped
    expect(caughtPosition) == CGPoint(x: position.x + 10, y: position.y)
    PageTransition.release(layer)
    expect((layer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint) == CGPoint(x: 30, y: 0)
    expect(endCount).toEventually(beEqual(to: 1))
  }

  func test_slide_held() throws {
    // given: a view in a window that is held left of where it is, and moves right
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    var ends: [String] = []
    PageTransition.slide(layer, from: CGPoint(x: -50, y: 0), key: "first", end: { ends.append("first") })
    _ = PageTransition.catchPosition(layer)
    PageTransition.holdPosition(layer, at: CGPoint(x: layer.position.x - 20, y: layer.position.y), velocity: CGPoint(x: 100, y: 0))

    // when: slide it
    PageTransition.slide(layer, from: CGPoint(x: 300, y: 0), key: "second", end: { ends.append("second") })

    // then: it slides from where it's held, as fast as it moved, in distances per second
    expect(layer.animation(forKey: "page-transition-hold-position")) == nil
    let slide = try (layer.animation(forKey: "second") as? CASpringAnimation).unwrap()
    expect(slide.fromValue as? CGPoint) == CGPoint(x: -20, y: 0)
    expect(slide.initialVelocity) == 5
    expect(slide.duration) == SpringDescriptor(initialVelocity: 5, mass: 3, stiffness: 1000, damping: 500).settlingDuration()

    // then: the stopped slide ends first, with the new one
    expect(ends).toEventually(beEqual(to: ["first", "second"]))
  }

  func test_slide_held_fast() throws {
    // given: a view in a window that is held, and moves fast toward where it is
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchPosition(layer)
    PageTransition.holdPosition(layer, at: CGPoint(x: layer.position.x - 20, y: layer.position.y), velocity: CGPoint(x: 100000, y: 0))

    // when: slide it
    PageTransition.slide(layer, from: .zero)

    // then: it starts no faster than the critically damped spring can without going past where it is
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.initialVelocity).to(beApproximatelyEqual(to: (slide.stiffness / slide.mass).squareRoot(), within: 1e-9))
  }

  func test_slide_held_inPlace() throws {
    // given: a view in a window that is held where it is, and moves
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchPosition(layer)
    PageTransition.holdPosition(layer, at: CGPoint(x: layer.position.x + 0.1, y: layer.position.y), velocity: CGPoint(x: 100, y: 0))

    // when: slide it
    PageTransition.slide(layer, from: .zero)

    // then: it starts at rest
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.initialVelocity) == 0
    expect(slide.duration) == PageTransition.slideDuration
  }

  func test_slideAway_held() throws {
    // given: a view in a window that is held
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchPosition(layer)
    PageTransition.holdPosition(layer, at: CGPoint(x: layer.position.x + 10, y: layer.position.y), velocity: .zero)

    // when: slide it away
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0))

    // then: it slides from where it's held to where it goes
    expect(try slideOffsets(of: layer)) == [-20]
    expect((layer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint) == CGPoint(x: 30, y: 0)
  }

  func test_holdPosition_notHeld() {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    var message: String?
    Assert.setTestAssertionFailureHandler { failureMessage, _, _, _, _ in
      message = failureMessage
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: move it as if it were held
    PageTransition.holdPosition(view.unsafeLayer, at: .zero, velocity: .zero)

    // then: it asserts, and nothing moves
    expect(message) == "the layer isn't held"
    expect(view.unsafeLayer.animationKeys()) == nil
  }

  func test_release_notHeld() {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))

    // when: let it go
    PageTransition.release(layer)

    // then: nothing changes
    expect(layer.animationKeys()) == ["position"]

    // when: let go of a layer that never moved
    let otherLayer = CALayer()
    PageTransition.release(otherLayer)

    // then: nothing changes
    expect(otherLayer.animationKeys()) == nil
  }

  func test_release_rest() throws {
    // given: a view in a window that is held
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchPosition(layer)
    PageTransition.holdPosition(layer, at: CGPoint(x: layer.position.x + 10, y: layer.position.y), velocity: .zero)

    // when: let it go
    PageTransition.release(layer, key: "key")

    // then: it slides back to where it is
    expect(layer.animationKeys()) == ["key"]
    expect((layer.animation(forKey: "key") as? CABasicAnimation)?.fromValue as? CGPoint) == CGPoint(x: 10, y: 0)

    // when: let it go again
    PageTransition.release(layer, key: "other")

    // then: nothing changes
    expect(layer.animationKeys()) == ["key"]
  }

  func test_stopHolding() {
    // given: a view in a window that is held
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    var endCount = 0
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0), end: { endCount += 1 })
    _ = PageTransition.catchPosition(layer)

    // when: stop holding it
    PageTransition.stopHolding(layer)

    // then: it's where it is, and the stopped slide ends
    expect(layer.animationKeys()) == nil
    expect(endCount) == 1
    PageTransition.release(layer)
    expect(layer.animationKeys()) == nil

    // when: stop holding it again
    PageTransition.stopHolding(layer)

    // then: nothing changes
    expect(layer.animationKeys()) == nil
    expect(endCount) == 1
  }

  func test_catchOpacity() throws {
    // given: a view in a window that fades in
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.fade(layer, from: 0.25, to: 1, duration: 1, curve: .linear)

    // when: catch its opacity
    let opacity = PageTransition.catchOpacity(layer)

    // then: it's held where the fade begins
    expect(opacity) == 0.25
    expect(layer.animationKeys()) == ["page-transition-hold-opacity"]
    let hold = try (layer.animation(forKey: "page-transition-hold-opacity") as? CABasicAnimation).unwrap()
    expect(hold.fromValue as? Float) == 0.25
    expect(hold.toValue as? Float) == 0.25
    expect(hold.isAdditive) == false
  }

  func test_catchOpacity_onScreen() {
    // given: a view in a window with a fade on screen
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.fade(layer, from: 0.25, to: 1, duration: 60, curve: .linear)
    CATransaction.flush()
    wait(timeout: 0.1)

    // when: catch its opacity
    let opacity = PageTransition.catchOpacity(layer)

    // then: it's held where it shows, past where the fade began
    expect(opacity > 0.25) == true
    expect(opacity < 0.5) == true
  }

  func test_catchOpacity_atRest() {
    // given: a partly visible view in a window
    let (view, window) = makeView()
    defer { window.close() }
    view.unsafeLayer.opacity = 0.5

    // when: catch its opacity
    let opacity = PageTransition.catchOpacity(view.unsafeLayer)

    // then: it's held at its opacity
    expect(opacity) == 0.5
  }

  func test_fade_held() throws {
    // given: a view in a window whose opacity is held, and goes up
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchOpacity(layer)
    PageTransition.holdOpacity(layer, at: 0.4, velocity: 2)

    // when: fade it in
    PageTransition.fade(layer, from: 0, to: 1, delay: 1, duration: 1, curve: .linear)

    // then: it springs from where it's held, as fast as it changed, without a wait
    expect(layer.opacity) == 1
    expect(layer.animationKeys()) == ["opacity"]
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.fromValue as? Float) == 0.4
    expect(fade.toValue as? Float) == 1
    expect(fade.initialVelocity).to(beApproximatelyEqual(to: 2 / 0.6, within: 1e-6))

    // when: fade it out
    PageTransition.fade(layer, to: 0, duration: 1, curve: .linear)

    // then: it fades as usual
    expect(layer.animation(forKey: "opacity") is CAKeyframeAnimation) == true
  }

  func test_catchOpacity_released() {
    // given: a view in a window whose opacity was let go, and springs back
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchOpacity(layer)
    PageTransition.holdOpacity(layer, at: 0.4, velocity: 0)
    PageTransition.release(layer)

    // when: catch its opacity again
    let opacity = PageTransition.catchOpacity(layer)

    // then: it's held where the spring begins
    expect(opacity) == 0.4
  }

  func test_fade_held_inPlace() throws {
    // given: a view in a window whose opacity is held at its end
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchOpacity(layer)
    PageTransition.holdOpacity(layer, at: 1, velocity: 2)

    // when: fade it in
    PageTransition.fade(layer, to: 1, duration: 1, curve: .linear)

    // then: it starts at rest
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.initialVelocity) == 0
  }

  func test_holdOpacity_notHeld() {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    var message: String?
    Assert.setTestAssertionFailureHandler { failureMessage, _, _, _, _ in
      message = failureMessage
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: change its opacity as if it were held
    PageTransition.holdOpacity(view.unsafeLayer, at: 0, velocity: 0)

    // then: it asserts, and nothing changes
    expect(message) == "the layer's opacity isn't held"
    expect(view.unsafeLayer.animationKeys()) == nil
  }

  func test_release_opacity() throws {
    // given: a view in a window whose opacity is held while it fades out
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.fade(layer, to: 0, duration: 1, curve: .linear)
    _ = PageTransition.catchOpacity(layer)
    PageTransition.holdOpacity(layer, at: 0.5, velocity: 0)

    // when: let it go
    PageTransition.release(layer)

    // then: it fades on to its opacity
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.fromValue as? Float) == 0.5
    expect(fade.toValue as? Float) == 0
    expect(layer.animation(forKey: "page-transition-hold-opacity")) == nil
  }

  func test_stopFade_held() {
    // given: a view in a window whose opacity is held
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchOpacity(layer)

    // when: stop its fade
    PageTransition.stopFade(layer)

    // then: nothing holds it
    expect(layer.animationKeys()) == nil
    PageTransition.release(layer)
    expect(layer.animationKeys()) == nil
  }

  // MARK: - Begin

  func test_beginTogether() throws {
    // given: two views in a window
    let (view, window) = makeView()
    defer { window.close() }
    let otherView = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    try view.superview.unwrap().addSubview(otherView)

    // when: one fades after a delay, and the other slides after the main thread was busy
    let startTime = CACurrentMediaTime()
    PageTransition.fade(view.unsafeLayer, from: 0, to: 1, delay: 1, duration: 1, curve: .easeOut)
    Thread.sleep(forTimeInterval: 0.1)
    PageTransition.slide(otherView.unsafeLayer, from: CGPoint(x: -30, y: 0))
    CATransaction.flush()

    // then: they begin together, once they are on screen
    let fade = try view.unsafeLayer.animation(forKey: "opacity").unwrap()
    let slide = try otherView.unsafeLayer.animation(forKey: "position").unwrap()
    expect(view.unsafeLayer.convertTime(fade.beginTime, to: nil)) == otherView.unsafeLayer.convertTime(slide.beginTime, to: nil)
    expect(view.unsafeLayer.convertTime(fade.beginTime, to: nil) - startTime) >= 0.1
  }

  // MARK: - Helpers

  private func makeView() -> (view: BaseView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    container.addSubview(view)
    return (view, window)
  }

  /// The offset that holds a layer's position.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The offset.
  private func holdOffset(of layer: CALayer) throws -> CGPoint {
    try ((layer.animation(forKey: "page-transition-hold-position") as? CABasicAnimation)?.toValue as? CGPoint).unwrap()
  }

  /// The horizontal offsets that the slides of a layer begin from, in the order that they began.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The offsets.
  private func slideOffsets(of layer: CALayer) throws -> [CGFloat] {
    try layer.animationKeys().unwrap().compactMap { layer.animation(forKey: $0) as? CASpringAnimation }.map { try ($0.fromValue as? CGPoint).unwrap().x }
  }
}
