//
//  ViewSlidesTests.swift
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
class ViewSlidesTests: XCTestCase {

  func test_init() {
    // given: the slides of a view
    let slides = ViewSlides(view: BaseView())

    // then: nothing slides
    expect(slides.isSliding) == false
  }

  // MARK: - Begin

  func test_begin() {
    // given: the slides of a view
    let slides = ViewSlides(view: BaseView())
    var endCount = 0

    // when: begin two slides
    let first = slides.begin(end: { endCount += 1 })
    let second = slides.begin(end: { endCount += 1 })

    // then: they are different slides, and neither ended
    expect(first) != second
    expect(slides.isSliding) == true
    expect(endCount) == 0
  }

  // MARK: - Move

  func test_move_notAnimated() {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    var isEnded = false
    let slide = slides.begin(end: { isEnded = true })

    // when: move it without animation
    let isAnimated = slides.move(slide, to: CGRect(x: 10, y: 20, width: 50, height: 60), animated: false)

    // then: it is in place with no animation, and the slide waits to be ended
    expect(isAnimated) == false
    expect(view.frame) == CGRect(x: 10, y: 20, width: 50, height: 60)
    expect(view.unsafeLayer.animationKeys()) == nil
    expect(slides.isSliding) == true
    expect(isEnded) == false
  }

  func test_move_animated_notInWindow() {
    // given: a view that isn't in a window
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    let slides = ViewSlides(view: view)
    let slide = slides.begin(end: {})

    // when: move it with animation
    let isAnimated = slides.move(slide, to: CGRect(x: 0, y: 200, width: 100, height: 100), animated: true)

    // then: it is in place with no animation
    expect(isAnimated) == false
    expect(view.frame) == CGRect(x: 0, y: 200, width: 100, height: 100)
    expect(view.unsafeLayer.animationKeys()) == nil
  }

  func test_move_animated() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    var isEnded = false
    let slide = slides.begin(end: { isEnded = true })

    // when: move it with animation
    let isAnimated = slides.move(slide, to: CGRect(x: 30, y: 200, width: 100, height: 100), animated: true)

    // then: the view has its new frame, and a spring slides it there from its old one
    expect(isAnimated) == true
    expect(view.frame) == CGRect(x: 30, y: 200, width: 100, height: 100)
    expect(view.unsafeLayer.animationKeys()) == [slide]
    let animation = try (view.unsafeLayer.animation(forKey: slide) as? CASpringAnimation).unwrap()
    expect(animation.keyPath) == "position"
    expect(animation.fromValue as? CGPoint) == CGPoint(x: -30, y: -200)
    expect(animation.toValue as? CGPoint) == .zero
    expect(animation.isAdditive) == true
    expect(animation.mass) == 3
    expect(animation.stiffness) == 1000
    expect(animation.damping) == 500
    expect(animation.duration) == PageTransition.slideDuration(distance: (30 * 30 + 200 * 200 as CGFloat).squareRoot())
    expect(slides.isSliding) == true
    expect(isEnded) == false

    // then: the slide ends by itself
    expect(isEnded).toEventually(beEqual(to: true))
    expect(slides.isSliding) == false
    expect(view.unsafeLayer.animationKeys()) == nil
  }

  func test_move_animated_differentSize() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    let slide = slides.begin(end: {})

    // when: move it with animation to a frame of another size
    _ = slides.move(slide, to: CGRect(x: 0, y: 200, width: 60, height: 300), animated: true)

    // then: its top left corner slides from where it was
    let animation = try (view.unsafeLayer.animation(forKey: slide) as? CABasicAnimation).unwrap()
    expect(animation.fromValue as? CGPoint) == CGPoint(x: 0, y: -200)
  }

  func test_move_animated_beginsOnScreen() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    let slide = slides.begin(end: {})

    // when: move it with animation, and keep the main thread busy before it gets on screen
    let moveTime = view.unsafeLayer.convertTime(CACurrentMediaTime(), from: nil)
    _ = slides.move(slide, to: CGRect(x: 0, y: 200, width: 100, height: 100), animated: true)
    Thread.sleep(forTimeInterval: 0.1)
    CATransaction.flush()

    // then: the slide begins after that
    let animation = try view.unsafeLayer.animation(forKey: slide).unwrap()
    expect(animation.beginTime - moveTime) >= 0.1
  }

  func test_move_animated_turnsAround() throws {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    var ended: [String] = []
    let first = slides.begin(end: { ended.append("first") })
    _ = slides.move(first, to: CGRect(x: 0, y: 200, width: 100, height: 100), animated: true)

    // when: move it back before the slide ends
    let second = slides.begin(end: { ended.append("second") })
    _ = slides.move(second, to: CGRect(x: 0, y: 0, width: 100, height: 100), animated: true)

    // then: both slides run, so the view continues from where it is
    expect(view.unsafeLayer.animationKeys()?.sorted()) == [first, second]
    let offsets = [first, second].map { (view.unsafeLayer.animation(forKey: $0) as? CABasicAnimation)?.fromValue as? CGPoint }
    expect(offsets) == [CGPoint(x: 0, y: -200), CGPoint(x: 0, y: 200)]

    // then: both end
    expect(ended.sorted()).toEventually(beEqual(to: ["first", "second"]))
    expect(slides.isSliding) == false
  }

  func test_move_animated_leavesWindow() {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    var endCount = 0
    let slide = slides.begin(end: { endCount += 1 })
    _ = slides.move(slide, to: CGRect(x: 0, y: 200, width: 100, height: 100), animated: true)

    // when: the view leaves the window
    view.removeFromSuperview()

    // then: the slide ends once
    expect(endCount).toEventually(beEqual(to: 1))
    expect(slides.isSliding) == false
  }

  func test_move_animated_released() {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    weak var weakSlides: ViewSlides?
    var endCount = 0
    autoreleasepool {
      let slides = ViewSlides(view: view)
      weakSlides = slides
      let slide = slides.begin(end: { endCount += 1 })
      _ = slides.move(slide, to: CGRect(x: 0, y: 200, width: 100, height: 100), animated: true)
    }

    // then: the slides stay until the slide ends, and are released after that
    expect(weakSlides) != nil
    expect(endCount).toEventually(beEqual(to: 1))
    expect(weakSlides).toEventually(beNil())
  }

  // MARK: - Move Along

  func test_moveAlong_animated() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)

    // when: move it along with animation
    slides.moveAlong(to: CGRect(x: 30, y: 0, width: 100, height: 100), animated: true)

    // then: it is animated, but doesn't count as a slide
    expect(view.frame) == CGRect(x: 30, y: 0, width: 100, height: 100)
    let key = try view.unsafeLayer.animationKeys().unwrap().first.unwrap()
    let animation = try (view.unsafeLayer.animation(forKey: key) as? CABasicAnimation).unwrap()
    expect(animation.fromValue as? CGPoint) == CGPoint(x: -30, y: 0)
    expect(slides.isSliding) == false

    // then: the animation goes away by itself
    expect(view.unsafeLayer.animationKeys()).toEventually(beNil())
  }

  func test_moveAlong_notAnimated() {
    // given: a view in a window that moves along with animation
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    slides.moveAlong(to: CGRect(x: 30, y: 0, width: 100, height: 100), animated: true)

    // when: move it along without animation
    slides.moveAlong(to: CGRect(x: 0, y: 0, width: 100, height: 100), animated: false)

    // then: it is in place, and the earlier animation is gone
    expect(view.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(view.unsafeLayer.animationKeys()) == nil
  }

  func test_moveAlong_notAnimated_otherAnimations() {
    // given: a view in a window that has its own animation
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    let animation = CABasicAnimation(keyPath: "opacity")
    animation.fromValue = 0
    animation.duration = 10
    view.unsafeLayer.add(animation, forKey: "own")

    // when: move it along without animation
    slides.moveAlong(to: CGRect(x: 30, y: 0, width: 100, height: 100), animated: false)

    // then: its own animation stays
    expect(view.unsafeLayer.animationKeys()) == ["own"]
  }

  // MARK: - End All

  func test_endAll_noSlides() {
    // given: the slides of a view, with no slide
    let slides = ViewSlides(view: BaseView())

    // when: end all
    slides.endAll()

    // then: nothing slides
    expect(slides.isSliding) == false
  }

  func test_endAll_notAnimated() {
    // given: a view that moved without animation
    let slides = ViewSlides(view: BaseView())
    var isEnded = false
    let slide = slides.begin(end: { isEnded = true })
    _ = slides.move(slide, to: CGRect(x: 0, y: 0, width: 50, height: 50), animated: false)

    // when: end all
    slides.endAll()

    // then: the slide ended
    expect(isEnded) == true
    expect(slides.isSliding) == false
  }

  func test_endAll_animated() {
    // given: a view in a window that slides, and that moved without animation after that
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    var ended: [String] = []
    var isSlidingInEnd: [Bool] = []
    let first = slides.begin(end: {
      ended.append("first")
      isSlidingInEnd.append(slides.isSliding)
    })
    _ = slides.move(first, to: CGRect(x: 0, y: 200, width: 100, height: 100), animated: true)
    let second = slides.begin(end: {
      ended.append("second")
      isSlidingInEnd.append(slides.isSliding)
    })
    _ = slides.move(second, to: .zero, animated: false)

    // when: end all
    slides.endAll()

    // then: the animation is gone, and the slides ended in the order that they began
    expect(view.unsafeLayer.animationKeys()) == nil
    expect(ended) == ["first", "second"]
    expect(isSlidingInEnd) == [false, false]

    // then: the removed animation doesn't end its slide again
    wait(timeout: 0.1)
    expect(ended) == ["first", "second"]
  }

  func test_endAll_movedAlong() {
    // given: a view in a window that moves along with animation
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    slides.moveAlong(to: CGRect(x: 30, y: 0, width: 100, height: 100), animated: true)
    var isEnded = false
    _ = slides.begin(end: { isEnded = true })

    // when: end all
    slides.endAll()

    // then: no animation is left
    expect(view.unsafeLayer.animationKeys()) == nil
    expect(isEnded) == true
  }

  func test_endAll_begin() {
    // given: a slide whose end begins another one
    let slides = ViewSlides(view: BaseView())
    var ended: [String] = []
    _ = slides.begin(end: {
      ended.append("first")
      _ = slides.begin(end: { ended.append("second") })
    })

    // when: end all
    slides.endAll()

    // then: the new slide hasn't ended
    expect(ended) == ["first"]
    expect(slides.isSliding) == true

    // when: end all again
    slides.endAll()

    // then: it ended
    expect(ended) == ["first", "second"]
    expect(slides.isSliding) == false
  }

  // MARK: - Catch

  func test_catch_release() throws {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    var isEnded = false
    let slide = slides.begin(end: { isEnded = true })
    _ = slides.move(slide, to: CGRect(x: 30, y: 0, width: 100, height: 100), animated: true)
    let home = view.unsafeLayer.position

    // when: catch it
    let position = slides.catchForSwipe()

    // then: it shows where the slide begins, without animations, and the slide hasn't ended
    expect(position) == CGPoint(x: home.x - 30, y: home.y)
    expect(view.unsafeLayer.position) == position
    expect(view.unsafeLayer.animationKeys()) == nil
    expect(slides.isSliding) == true

    // when: let go of it, and release it
    PageTransition.letGo(view.unsafeLayer, at: home, velocity: .zero)
    slides.release()

    // then: it slides on with a slide of its own, and the slide ends with it
    let key = try view.unsafeLayer.animationKeys().unwrap().first.unwrap()
    expect(key) != slide
    expect(key.hasPrefix("io.chouti.ViewSlides.slide-")) == true
    expect((view.unsafeLayer.animation(forKey: key) as? CABasicAnimation)?.fromValue as? CGPoint) == CGPoint(x: -30, y: 0)
    expect(isEnded).toEventually(beEqual(to: true))
    expect(slides.isSliding) == false
  }

  func test_catch_endAll() {
    // given: a view in a window that slides, and is caught and let go
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    var endCount = 0
    let slide = slides.begin(end: { endCount += 1 })
    _ = slides.move(slide, to: CGRect(x: 30, y: 0, width: 100, height: 100), animated: true)
    let home = view.unsafeLayer.position
    _ = slides.catchForSwipe()
    PageTransition.letGo(view.unsafeLayer, at: home, velocity: .zero)

    // when: end all
    slides.endAll()

    // then: the catch ended where the slide goes, and the slide ended once
    expect(view.frame) == CGRect(x: 30, y: 0, width: 100, height: 100)
    expect(view.unsafeLayer.animationKeys()) == nil
    expect(endCount) == 1
    slides.release()
    expect(view.unsafeLayer.animationKeys()) == nil
    wait(timeout: 0.1)
    expect(endCount) == 1
  }

  func test_catch_moveAlongWithoutAnimation() {
    // given: a view in a window that slides, and is caught
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    var endCount = 0
    let slide = slides.begin(end: { endCount += 1 })
    _ = slides.move(slide, to: CGRect(x: 30, y: 0, width: 100, height: 100), animated: true)
    _ = slides.catchForSwipe()

    // when: move it along without animation
    slides.moveAlong(to: CGRect(x: 60, y: 0, width: 100, height: 100), animated: false)

    // then: the catch ended where the view moved to, and the slide that the catch stopped ends
    expect(view.frame) == CGRect(x: 60, y: 0, width: 100, height: 100)
    expect(view.unsafeLayer.animationKeys()) == nil
    expect(endCount) == 1
    expect(slides.isSliding) == false
  }

  func test_catch_moveWithoutAnimation_toCaughtFrame() throws {
    // given: a view in a window that slides, and is caught where the slide begins, and let go
    let (view, window) = makeView()
    defer { window.close() }
    let slides = ViewSlides(view: view)
    let slide = slides.begin(end: {})
    _ = slides.move(slide, to: CGRect(x: 30, y: 0, width: 100, height: 100), animated: true)
    let home = view.unsafeLayer.position
    _ = slides.catchForSwipe()
    PageTransition.letGo(view.unsafeLayer, at: home, velocity: .zero)

    // when: move it without animation to where it was caught
    let otherSlide = slides.begin(end: {})
    let isAnimated = slides.move(otherSlide, to: CGRect(x: 0, y: 0, width: 100, height: 100), animated: false)
    slides.endAll()

    // then: it stays where it was moved to
    expect(isAnimated) == false
    expect(view.frame) == CGRect(x: 0, y: 0, width: 100, height: 100)
    expect(view.unsafeLayer.animationKeys()) == nil
  }

  // MARK: - Helpers

  /// Makes a view that is in a window.
  ///
  /// - Returns: The view, and its window, which must be closed.
  private func makeView() -> (view: BaseView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    container.addSubview(view)
    return (view, window)
  }
}
