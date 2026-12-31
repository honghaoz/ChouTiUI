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
    expect(slide.duration) == PageTransition.slideDuration(distance: 30)
    expect(slide.delegate) == nil
  }

  func test_slideDuration() {
    // then: a slide across a page takes about as long as a spring that settles, and a shorter one ends sooner
    let pageSlide = PageTransition.slideDuration(distance: 300)
    expect(pageSlide > 0.4) == true
    expect(pageSlide < 0.6) == true
    expect(PageTransition.slideDuration(distance: 3) < 0.3) == true
    expect(PageTransition.slideDuration(distance: 300, velocity: 10) < pageSlide) == true

    // then: a slide that shows at rest ends right away
    expect(PageTransition.slideDuration(distance: 0.4) < 0.01) == true
  }

  func test_slide_endsAtRest() throws {
    for distance: CGFloat in [300, 3] {
      // given: a view in a window that slides
      let (view, window) = makeView()
      defer { window.close() }
      let layer = view.unsafeLayer
      let home = layer.position
      PageTransition.slide(layer, from: CGPoint(x: distance, y: 0))
      CATransaction.flush()

      // when: the layer's time is a moment before the slide ends
      let slide = try layer.animation(forKey: "position").unwrap()
      layer.speed = 0
      layer.timeOffset = slide.beginTime + slide.duration - 0.0005
      CATransaction.flush()

      // then: about half a point of it is left on screen
      expect(try layer.presentation().unwrap().position.x - home.x, "\(distance)").to(beApproximatelyEqual(to: 0.5, within: 0.05))

      // when: the layer's time is earlier in the slide
      layer.timeOffset = slide.beginTime + slide.duration * 0.9
      CATransaction.flush()

      // then: more of it is left
      expect(try layer.presentation().unwrap().position.x - home.x > 0.5, "\(distance)") == true
    }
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
    fade(layer, from: 0.25, to: 0.75, delay: 1, duration: 3, curve: .easeOut)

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

  func test_fade_inTransactionWithTimingFunction() throws {
    // given: a transaction that has a timing function
    let layer = CALayer()
    CATransaction.begin()
    defer { CATransaction.commit() }
    CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeIn))

    // when: fade a layer out
    PageTransition.fade(layer, to: 0, duration: 1, curve: .easeOut)

    // then: the fade only has its own curve
    let fade = try (layer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
    expect(fade.timingFunction) == nil
    expect(fade.timingFunctions) == [CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(name: .easeOut)]
  }

  func test_fade_turnsAround() throws {
    // given: a view in a window that is partly faded in
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    fade(layer, from: 0.25, to: 1, delay: 60, duration: 1, curve: .easeOut)
    CATransaction.flush()

    // when: fade it out
    PageTransition.fade(layer, to: 0, duration: 1, curve: .easeOut)

    // then: it fades from what it shows
    expect(layer.animationKeys()) == ["opacity"]
    expect((layer.animation(forKey: "opacity") as? CAKeyframeAnimation)?.values as? [Float]) == [0.25, 0.25, 0]
  }

  func test_fade_turnsAround_beforeShown() throws {
    // given: a layer that starts to fade in from partly visible
    let layer = CALayer()
    fade(layer, from: 0.25, to: 1, duration: 1, curve: .linear)

    // when: fade it out before the fade in shows
    PageTransition.fade(layer, to: 0, duration: 1, curve: .linear)

    // then: it fades from where the fade in begins, which is what it shows
    expect((layer.animation(forKey: "opacity") as? CAKeyframeAnimation)?.values as? [Float]) == [0.25, 0.25, 0]
  }

  // MARK: - Catch

  func test_catchPosition_atRest() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position

    // when: catch it
    let position = PageTransition.catchPosition(layer)

    // then: it shows where it is, without animations
    expect(position) == home
    expect(layer.position) == home
    expect(layer.animationKeys()) == nil
  }

  func test_catchPosition_newSlide() throws {
    // given: a view in a window with a slide that isn't on screen yet
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position
    var endCount = 0
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0), key: "key", end: { endCount += 1 })

    // when: catch it
    let position = PageTransition.catchPosition(layer)

    // then: it shows where the slide begins, without animations, and the slide stops without ending
    expect(position) == CGPoint(x: home.x - 30, y: home.y)
    expect(layer.position) == position
    expect(layer.animationKeys()) == nil
    wait(timeout: 0.1)
    expect(endCount) == 0
  }

  func test_catchPosition_slideOnScreen() throws {
    // given: a view in a window with a slide on screen
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))
    CATransaction.flush()

    // freeze the layer's time 0.1 s into the slide, so the slide shows mid-way however busy the run loop is
    let slide = try layer.animation(forKey: layer.animationKeys().unwrap().first.unwrap()).unwrap()
    layer.speed = 0
    layer.timeOffset = slide.beginTime + 0.1
    CATransaction.flush()

    // when: catch it
    let position = PageTransition.catchPosition(layer)

    // then: it shows where the slide is, past where it began, without animations
    expect(position.x > home.x - 30) == true
    expect(position.x < home.x) == true
    expect(layer.position) == position
    expect(layer.animationKeys()) == nil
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
    let home = layer.position
    var endCount = 0
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0), end: { endCount += 1 })

    // when: catch it, move it, let it go, and release it to rest away
    let position = PageTransition.catchPosition(layer)
    move(layer, to: CGPoint(x: position.x + 10, y: position.y), home: home, velocity: .zero)
    PageTransition.release(layer, restingAt: CGPoint(x: 30, y: 0))

    // then: it's back where it is, and slides on from where it was let go to where it's away, and stays away
    expect(position) == home
    expect(layer.position) == home
    expect(try slideOffsets(of: layer)) == [-20]
    expect((layer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint) == CGPoint(x: 30, y: 0)

    // then: the slide that the catch stopped ends with the new slide
    expect(endCount) == 0
    expect(endCount).toEventually(beEqual(to: 1))
    expect(layer.animationKeys()) == ["page-transition-away"]
  }

  #if canImport(UIKit)
  func test_touchPoint() throws {
    // given: a touch, and layers that slide in from offsets
    let point = CGPoint(x: 100, y: 50)
    let slides: [(CGPoint, CGPoint?)] = [
      (.zero, point),
      (CGPoint(x: -30, y: 0), CGPoint(x: 130, y: 50)),
      (CGPoint(x: 30, y: 0), CGPoint(x: 70, y: 50)),
      (CGPoint(x: 10, y: 5), CGPoint(x: 90, y: 45)),
      (CGPoint(x: -31, y: 0), nil),
      (CGPoint(x: 31, y: 0), nil),
    ]
    for (offset, touchPoint) in slides {
      let layer = CALayer()
      if offset != .zero {
        PageTransition.slide(layer, from: offset)
      }

      // then: the touch is on the point that shows there, unless the layer is still far from its place
      expect(PageTransition.touchPoint(point, on: layer), "\(offset)") == touchPoint
    }
  }
  #endif

  func test_catchPosition_twice() throws {
    // given: a view in a window that slides away, and is caught and moved
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position
    var endCount = 0
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0), end: { endCount += 1 })
    let position = PageTransition.catchPosition(layer)
    layer.position = CGPoint(x: position.x + 10, y: position.y)

    // when: catch it again
    let caughtPosition = PageTransition.catchPosition(layer)

    // then: it stays where it was moved, and keeps the slide that the first catch stopped
    expect(caughtPosition) == CGPoint(x: position.x + 10, y: position.y)
    move(layer, to: caughtPosition, home: home, velocity: .zero)
    PageTransition.release(layer, restingAt: CGPoint(x: 30, y: 0))
    expect(endCount) == 0
    expect(endCount).toEventually(beEqual(to: 1))
  }

  func test_catchPosition_keepsOtherAnimations() throws {
    // given: a layer that slides, and has a move and a rotation of its own
    let layer = CALayer()
    let home = layer.position
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))
    let move = CABasicAnimation(keyPath: "position")
    move.fromValue = CGPoint(x: 50, y: 0)
    move.toValue = CGPoint.zero
    move.isAdditive = true
    move.duration = 10
    layer.add(move, forKey: "move")
    let rotation = CABasicAnimation(keyPath: "transform.rotation.z")
    rotation.toValue = CGFloat.pi
    rotation.duration = 10
    layer.add(rotation, forKey: "rotation")

    // when: catch it
    let position = PageTransition.catchPosition(layer)

    // then: it's caught where the slide shows it, and only the slide stops
    expect(position) == CGPoint(x: home.x - 30, y: home.y)
    expect(layer.animationKeys()?.sorted()) == ["move", "rotation"]
  }

  func test_catchOpacity_keepsOtherAnimations() throws {
    // given: a layer that fades in, and pulses on its own
    let layer = CALayer()
    fade(layer, from: 0, to: 1, duration: 0.3, curve: .linear)
    let pulse = CABasicAnimation(keyPath: "opacity")
    pulse.fromValue = 0.5
    pulse.toValue = 1
    pulse.duration = 10
    layer.add(pulse, forKey: "pulse")

    // when: catch it
    let opacity = PageTransition.catchOpacity(layer)

    // then: it's caught where the fade starts, and only the fade stops
    expect(opacity) == 0
    expect(layer.animationKeys()) == ["pulse"]
  }

  func test_catchOpacity_withoutFade_keepsOtherAnimations() throws {
    // given: a view in a window that pulses on its own, without a fade
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let pulse = CABasicAnimation(keyPath: "opacity")
    pulse.fromValue = 0.5
    pulse.toValue = 0.5
    pulse.duration = 10
    layer.add(pulse, forKey: "pulse")
    CATransaction.flush()
    expect(layer.presentation()?.opacity).toEventually(beEqual(to: 0.5))

    // when: catch it
    let opacity = PageTransition.catchOpacity(layer)

    // then: it's caught at its opacity, without the pulse, which goes on
    expect(opacity) == 1
    expect(layer.animationKeys()) == ["pulse"]
  }

  func test_letGo_notCaught() {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))

    // when: let go of it
    PageTransition.letGo(layer, at: CGPoint(x: home.x + 50, y: home.y), velocity: CGPoint(x: 100, y: 0))
    PageTransition.letGo(layer, opacity: 0, velocity: 1)

    // then: nothing changes
    expect(layer.position) == home
    expect(layer.opacity) == 1
    expect(layer.animationKeys()) == ["position"]
  }

  func test_slide_caught() throws {
    // given: a view in a window that was let go left of where it is, and moves right
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    var ends: [String] = []
    PageTransition.slide(layer, from: CGPoint(x: -50, y: 0), key: "first", end: { ends.append("first") })
    let home = layer.position
    _ = PageTransition.catchPosition(layer)
    move(layer, to: CGPoint(x: home.x - 20, y: home.y), home: home, velocity: CGPoint(x: 100, y: 0))

    // when: slide it
    PageTransition.slide(layer, from: CGPoint(x: 300, y: 0), key: "second", end: { ends.append("second") })

    // then: it slides from where it was let go, as fast as it moved, in distances per second
    let slide = try (layer.animation(forKey: "second") as? CASpringAnimation).unwrap()
    expect(layer.animationKeys()) == ["second"]
    expect(slide.fromValue as? CGPoint) == CGPoint(x: -20, y: 0)
    expect(slide.initialVelocity) == 5
    expect(slide.duration) == PageTransition.slideDuration(distance: 20, velocity: 5)

    // then: the stopped slide ends first, with the new one
    expect(ends).toEventually(beEqual(to: ["first", "second"]))
  }

  func test_slide_caught_fast() throws {
    // given: a view in a window that was let go, and moves fast toward where it is
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position
    _ = PageTransition.catchPosition(layer)
    move(layer, to: CGPoint(x: home.x - 20, y: home.y), home: home, velocity: CGPoint(x: 100000, y: 0))

    // when: slide it
    PageTransition.slide(layer, from: .zero)

    // then: it starts no faster than the critically damped spring can without going past where it is
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.initialVelocity).to(beApproximatelyEqual(to: (slide.stiffness / slide.mass).squareRoot(), within: 1e-9))
  }

  func test_slide_caught_inPlace() throws {
    // given: a view in a window that was let go where it is, and moves
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position
    _ = PageTransition.catchPosition(layer)
    move(layer, to: CGPoint(x: home.x + 0.1, y: home.y), home: home, velocity: CGPoint(x: 100, y: 0))

    // when: slide it
    PageTransition.slide(layer, from: .zero)

    // then: it starts at rest, and ends right away
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.initialVelocity) == 0
    expect(slide.duration < 0.01) == true
  }

  func test_slideAway_caught() throws {
    // given: a view in a window that was let go
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position
    _ = PageTransition.catchPosition(layer)
    move(layer, to: CGPoint(x: home.x + 10, y: home.y), home: home, velocity: .zero)

    // when: slide it away
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0))

    // then: it slides from where it was let go to where it goes
    expect(try slideOffsets(of: layer)) == [-20]
    expect((layer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint) == CGPoint(x: 30, y: 0)
  }

  func test_release_notCaught() {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))

    // when: release it
    PageTransition.release(layer)

    // then: nothing changes
    expect(layer.animationKeys()) == ["position"]

    // when: release a layer that never moved
    let otherLayer = CALayer()
    PageTransition.release(otherLayer)

    // then: nothing changes
    expect(otherLayer.animationKeys()) == nil
  }

  func test_release_rest() throws {
    // given: a view in a window that was let go
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let home = layer.position
    _ = PageTransition.catchPosition(layer)
    move(layer, to: CGPoint(x: home.x + 10, y: home.y), home: home, velocity: .zero)

    // when: release it
    PageTransition.release(layer, key: "key")

    // then: it slides back to where it is
    expect(layer.animationKeys()) == ["key"]
    expect((layer.animation(forKey: "key") as? CABasicAnimation)?.fromValue as? CGPoint) == CGPoint(x: 10, y: 0)

    // when: release it again
    PageTransition.release(layer, key: "other")

    // then: nothing changes
    expect(layer.animationKeys()) == ["key"]
  }

  func test_endCatch() {
    // given: a view in a window that is caught, and let go
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    var endCount = 0
    let home = layer.position
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0), end: { endCount += 1 })
    _ = PageTransition.catchPosition(layer)
    move(layer, to: CGPoint(x: home.x - 10, y: home.y), home: home, velocity: .zero)

    // when: end the catch
    PageTransition.endCatch(layer)

    // then: the layer stays where the swipe let go of it, and the stopped slide ends
    expect(layer.position) == home
    expect(layer.animationKeys()) == nil
    expect(endCount) == 1
    PageTransition.release(layer)
    expect(layer.animationKeys()) == nil

    // when: end the catch again
    PageTransition.endCatch(layer)

    // then: nothing changes
    expect(layer.animationKeys()) == nil
    expect(endCount) == 1
  }

  func test_catchOpacity() throws {
    // given: a view in a window that fades in
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    fade(layer, from: 0.25, to: 1, duration: 1, curve: .linear)

    // when: catch its opacity
    let opacity = PageTransition.catchOpacity(layer)

    // then: it shows where the fade begins, without animations
    expect(opacity) == 0.25
    expect(layer.opacity) == 0.25
    expect(layer.animationKeys()) == nil

    // when: let go of it
    PageTransition.letGo(layer, opacity: 1, velocity: 0)

    // then: it's at the opacity that the fade ends with
    expect(layer.opacity) == 1
  }

  func test_catchOpacity_onScreen() {
    // given: a view in a window with a fade on screen
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    fade(layer, from: 0.25, to: 1, duration: 60, curve: .linear)
    CATransaction.flush()
    wait(timeout: 0.1)

    // when: catch its opacity
    let opacity = PageTransition.catchOpacity(layer)

    // then: it shows where the fade is, past where it began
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

    // then: it shows its opacity
    expect(opacity) == 0.5
  }

  func test_fade_caught() throws {
    // given: a view in a window whose opacity was let go, and goes up
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchOpacity(layer)
    changeOpacity(of: layer, to: 0.4, end: 1, velocity: 2)

    // when: fade it in
    PageTransition.fade(layer, to: 1, delay: 1, duration: 1, curve: .linear)

    // then: it springs from where it was let go, as fast as it changed, without a wait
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
    // given: a view in a window whose opacity was released, and springs back
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchOpacity(layer)
    changeOpacity(of: layer, to: 0.4, end: 1, velocity: 0)
    PageTransition.release(layer)

    // when: catch its opacity again
    let opacity = PageTransition.catchOpacity(layer)

    // then: it shows where the spring begins
    expect(opacity) == 0.4
  }

  func test_fade_caught_inPlace() throws {
    // given: a view in a window whose opacity was let go at its end
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    _ = PageTransition.catchOpacity(layer)
    changeOpacity(of: layer, to: 1, end: 1, velocity: 2)

    // when: fade it in
    PageTransition.fade(layer, to: 1, duration: 1, curve: .linear)

    // then: it starts at rest
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.initialVelocity) == 0
  }

  func test_release_opacity() throws {
    // given: a view in a window whose opacity was let go while it fades out
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.fade(layer, to: 0, duration: 1, curve: .linear)
    _ = PageTransition.catchOpacity(layer)
    changeOpacity(of: layer, to: 0.5, end: 0, velocity: 0)

    // when: release it
    PageTransition.release(layer)

    // then: it fades on to its opacity
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.fromValue as? Float) == 0.5
    expect(fade.toValue as? Float) == 0
    expect(layer.animationKeys()) == ["opacity"]
  }

  func test_endCatch_movedSince() {
    // given: a view in a window that is caught, and then moved
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))
    _ = PageTransition.catchPosition(layer)
    layer.position = CGPoint(x: 80, y: 20)

    // when: end the catch
    PageTransition.endCatch(layer)

    // then: the layer stays where it was moved to
    expect(layer.position) == CGPoint(x: 80, y: 20)
  }

  func test_stopFade_caught_changedSince() {
    // given: a view in a window whose fade is caught, and whose opacity is then set
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    fade(layer, from: 0.25, to: 1, duration: 1, curve: .linear)
    _ = PageTransition.catchOpacity(layer)
    layer.opacity = 0

    // when: stop its fade
    PageTransition.stopFade(layer)

    // then: the layer keeps the opacity that was set
    expect(layer.opacity) == 0
  }

  func test_stopFade_caught() {
    // given: a view in a window whose fade in is caught, and let go
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    fade(layer, from: 0.25, to: 1, duration: 1, curve: .linear)
    _ = PageTransition.catchOpacity(layer)
    changeOpacity(of: layer, to: 0.5, end: 1, velocity: 0)

    // when: stop its fade
    PageTransition.stopFade(layer)

    // then: the layer shows the opacity that the fade ends with, and the catch ends
    expect(layer.opacity) == 1
    expect(layer.animationKeys()) == nil
    PageTransition.release(layer)
    expect(layer.animationKeys()) == nil
  }

  // MARK: - Sliding Position

  func test_slidingPosition_caughtBeforeCommit() {
    // given: a layer whose time is set by hand, with a slide that waits for its commit
    let layer = CALayer()
    layer.speed = 0
    layer.timeOffset = 10
    PageTransition.slide(layer, from: CGPoint(x: 100, y: 0))

    // when: the slide is taken away before it's committed
    let slidingPosition = PageTransition.slidingPosition(of: layer)
    layer.removeAllAnimations()

    // then: the position slides on
    expect(slidingPosition().x) == 100
    layer.timeOffset = 10.1
    expect(slidingPosition().x) < 95
    layer.timeOffset = 20
    expect(slidingPosition()) == .zero
  }

  // MARK: - Shown Opacity

  func test_shownOpacity_withoutFade() {
    // given: a partly visible layer
    let layer = CALayer()
    layer.opacity = 0.5

    // then: it shows its opacity
    expect(PageTransition.shownOpacity(of: layer)) == 0.5
  }

  func test_shownOpacity_newFade() {
    for delay in [0, 1] as [TimeInterval] {
      // given: a layer with a fade that isn't on screen yet
      let layer = CALayer()
      fade(layer, from: 0.25, to: 1, delay: delay, duration: 1, curve: .linear)

      // then: it shows where the fade begins
      expect(PageTransition.shownOpacity(of: layer)) == 0.25
    }
  }

  func test_shownOpacity_fade() throws {
    // given: a layer that waits, and then fades in
    let layer = CALayer()
    fade(layer, from: 0.25, to: 0.75, delay: 1, duration: 2, curve: .linear)

    // when: the fade is on screen for a while
    for (elapsed, opacity) in [(0, 0.25), (0.5, 0.25), (1, 0.25), (1.5, 0.375), (2, 0.5), (2.5, 0.625), (4, 0.75)] as [(TimeInterval, Float)] {
      try freezeFade(of: layer, at: elapsed)

      // then: it shows where the fade is
      expect(PageTransition.shownOpacity(of: layer)).to(beApproximatelyEqual(to: opacity, within: 1e-4))
    }
  }

  func test_shownOpacity_fadeWithoutWait() throws {
    // given: a layer that fades out without a wait
    let layer = CALayer()
    fade(layer, from: 1, to: 0, duration: 2, curve: .linear)

    // when: the fade is on screen for a while
    for (elapsed, opacity) in [(0, 1), (0.5, 0.75), (1, 0.5), (1.5, 0.25), (3, 0)] as [(TimeInterval, Float)] {
      try freezeFade(of: layer, at: elapsed)

      // then: it shows where the fade is
      expect(PageTransition.shownOpacity(of: layer)).to(beApproximatelyEqual(to: opacity, within: 1e-4))
    }
  }

  func test_shownOpacity_released() throws {
    // given: a layer whose opacity a swipe let go of at rest, which springs back
    let layer = CALayer()
    _ = PageTransition.catchOpacity(layer)
    changeOpacity(of: layer, to: 0.4, end: 1, velocity: 0)
    PageTransition.release(layer)
    let spring = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    let frequency = Double((spring.stiffness / spring.mass).squareRoot())

    // when: the spring is on screen for a while
    for elapsed in [0, 0.05, 0.1, 0.2] as [TimeInterval] {
      try freezeFade(of: layer, at: elapsed)

      // then: it shows where the critically damped spring is
      let left = exp(-frequency * elapsed) * (1 + frequency * elapsed)
      expect(PageTransition.shownOpacity(of: layer)).to(beApproximatelyEqual(to: Float(1 - 0.6 * left), within: 1e-3))
    }
  }

  func test_shownOpacity_otherAnimations() throws {
    // given: a layer halfway through a fade, which pulses on its own
    let layer = CALayer()
    fade(layer, from: 0, to: 1, duration: 2, curve: .linear)
    try freezeFade(of: layer, at: 1)
    let pulse = CABasicAnimation(keyPath: "opacity")
    pulse.fromValue = 0.1
    pulse.toValue = 0.1
    pulse.duration = 10
    layer.add(pulse, forKey: "pulse")

    // then: it shows where the fade is, without the pulse
    expect(PageTransition.shownOpacity(of: layer)).to(beApproximatelyEqual(to: 0.5, within: 1e-4))
  }

  func test_shownOpacity_keepsAnimationRunning() {
    // given: a view in a window with an opacity animation on screen that reports its end
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let delegate = EndCountingDelegate()
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0
    animation.toValue = 1
    animation.duration = 60
    animation.delegate = delegate
    layer.add(animation, forKey: "opacity")
    CATransaction.flush()

    // when: read its opacity
    _ = PageTransition.shownOpacity(of: layer)
    CATransaction.flush()
    wait(timeout: 0.05)

    // then: the animation goes on, and doesn't report its end
    expect(layer.animationKeys()) == ["opacity"]
    expect(delegate.endCount) == 0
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
    fade(view.unsafeLayer, from: 0, to: 1, delay: 1, duration: 1, curve: .easeOut)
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

  /// Shows a layer at an opacity without animations, and fades it from there.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - startOpacity: The opacity to start from.
  ///   - endOpacity: The opacity to end with.
  ///   - delay: The time to wait before the fade.
  ///   - duration: The duration of the fade, without the delay.
  ///   - curve: The curve of the fade.
  private func fade(_ layer: CALayer,
                    from startOpacity: Float,
                    to endOpacity: Float,
                    delay: TimeInterval = 0,
                    duration: TimeInterval,
                    curve: CAMediaTimingFunctionName)
  {
    layer.disableActions(for: "opacity") {
      layer.opacity = startOpacity
    }
    PageTransition.fade(layer, to: endOpacity, delay: delay, duration: duration, curve: curve)
  }

  /// Stops a layer's time where its fade has been on screen for a while.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - elapsed: How long the fade has been on screen.
  private func freezeFade(of layer: CALayer, at elapsed: TimeInterval) throws {
    let beginTime: TimeInterval = 1
    let fade = try (layer.animation(forKey: "opacity")?.copy() as? CAPropertyAnimation).unwrap()
    fade.beginTime = beginTime
    layer.add(fade, forKey: "opacity")
    layer.speed = 0
    layer.timeOffset = beginTime + elapsed
  }

  private func makeView() -> (view: BaseView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    container.addSubview(view)
    return (view, window)
  }

  /// Moves a caught layer as a swipe does, and lets go of it.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - position: The position to move to.
  ///   - home: Where the layer's transition has it.
  ///   - velocity: How fast the layer moves, in points per second.
  private func move(_ layer: CALayer, to position: CGPoint, home: CGPoint, velocity: CGPoint) {
    layer.position = position
    PageTransition.letGo(layer, at: home, velocity: velocity)
  }

  /// Changes a caught layer's opacity as a swipe does, and lets go of it.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - opacity: The opacity to show.
  ///   - endOpacity: The opacity that the layer's transition ends with.
  ///   - velocity: How fast the opacity changes, per second.
  private func changeOpacity(of layer: CALayer, to opacity: Float, end endOpacity: Float, velocity: Float) {
    layer.opacity = opacity
    PageTransition.letGo(layer, opacity: endOpacity, velocity: velocity)
  }

  /// The horizontal offsets that the slides of a layer begin from, in the order that they began.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The offsets.
  private func slideOffsets(of layer: CALayer) throws -> [CGFloat] {
    try layer.animationKeys().unwrap().compactMap { layer.animation(forKey: $0) as? CASpringAnimation }.map { try ($0.fromValue as? CGPoint).unwrap().x }
  }
}

/// A delegate that counts how many times its animation ends.
///
/// Unlike `AnimationDelegate`, it doesn't assert when a copy of the animation starts or ends too.
private final class EndCountingDelegate: NSObject, CAAnimationDelegate {

  private(set) var endCount = 0

  func animationDidStop(_ animation: CAAnimation, finished: Bool) {
    endCount += 1
  }
}
