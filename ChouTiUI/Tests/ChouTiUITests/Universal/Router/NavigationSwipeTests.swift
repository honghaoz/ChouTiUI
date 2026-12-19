//
//  NavigationSwipeTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/16/26.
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
class NavigationSwipeTests: XCTestCase {

  func test_init() {
    // given: a page that is caught a quarter of the way out
    let (view, window) = makeView()
    defer { window.close() }
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: 25, y: 0))

    // when: make a swipe for it
    let swipe = makeSwipe(page: .catching(view.unsafeLayer, x: (start: view.unsafeLayer.position.x, end: view.unsafeLayer.position.x + 100)))

    // then: it starts where the page was caught
    expect(swipe.progress) == 0.25
    expect(swipe.velocity) == 0
  }

  func test_drag() throws {
    // given: a swipe of a page at rest, and of a part that fades out with it
    let (view, window) = makeView()
    defer { window.close() }
    let other = BaseView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
    try view.superview.unwrap().addSubview(other)
    let x = view.unsafeLayer.position.x
    let swipe = makeSwipe(
      page: .catching(view.unsafeLayer, x: (start: view.unsafeLayer.position.x, end: view.unsafeLayer.position.x + 100)),
      tracks: [.catching(other.unsafeLayer, opacity: (start: 1, end: 0))]
    )

    // when: drag it to the right
    swipe.drag(by: 25, velocity: 50)

    // then: the progress follows the finger, and so do the parts, without animations
    expect(swipe.progress) == 0.25
    expect(swipe.velocity) == 0.5
    expect(view.unsafeLayer.position.x) == x + 25
    expect(other.unsafeLayer.opacity) == 0.75
    expect(view.unsafeLayer.animationKeys()) == nil
    expect(other.unsafeLayer.animationKeys()) == nil

    // then: the transaction that the parts changed in keeps its actions for the other changes
    expect(CATransaction.disableActions()) == false

    // when: drag it past where the page is shown, and past where it's gone
    swipe.drag(by: -10, velocity: 0)
    let shownProgress = swipe.progress
    swipe.drag(by: 200, velocity: 0)

    // then: the page stops at both ends
    expect(shownProgress) == 0
    expect(swipe.progress) == 1
    expect(view.unsafeLayer.position.x) == x + 100

    // when: a layout moves the page, and the swipe applies again
    view.unsafeLayer.position.x = x
    swipe.apply()

    // then: the page is back where the swipe has it
    expect(view.unsafeLayer.position.x) == x + 100
  }

  func test_relayout() throws {
    // given: a swipe of a page, of a part that moves away with it, and of a part that fades out with it
    let (view, window) = makeView()
    defer { window.close() }
    let superview = try view.superview.unwrap()
    let mover = BaseView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
    let fader = BaseView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
    superview.addSubview(mover)
    superview.addSubview(fader)
    let x = view.unsafeLayer.position.x
    let home = mover.unsafeLayer.position
    let faderPosition = fader.unsafeLayer.position
    let swipe = makeSwipe(
      page: .catching(view.unsafeLayer, x: (start: x, end: x + 100)),
      tracks: [.catching(mover.unsafeLayer, x: (start: home.x, end: home.x + 100), restsAway: true), .catching(fader.unsafeLayer, opacity: (start: 1, end: 0))]
    )
    swipe.drag(by: 50, velocity: 0)
    expect(mover.unsafeLayer.position.x) == home.x + 50

    // when: a layout moves the parts to new places, and the swipe takes them
    mover.frame = CGRect(x: 20, y: 30, width: 10, height: 10)
    swipe.relayout([
      SwipeTrack.Layout(layer: mover.unsafeLayer, x: (start: home.x + 20, end: home.x + 220)),
      SwipeTrack.Layout(layer: fader.unsafeLayer, x: (start: 0, end: 100)),
      SwipeTrack.Layout(layer: superview.unsafeLayer, x: (start: 0, end: 100)),
    ])

    // then: the moved part is where the swipe has it in the new layout, and the others are as they were
    expect(mover.unsafeLayer.position) == CGPoint(x: home.x + 120, y: home.y + 30)
    expect(fader.unsafeLayer.opacity) == 0.5
    expect(fader.unsafeLayer.position) == faderPosition

    // when: let go of it
    swipe.letGo()

    // then: the moved part is back where the new layout has it
    expect(mover.unsafeLayer.position) == CGPoint(x: home.x + 20, y: home.y + 30)
  }

  func test_letGo() throws {
    // given: a swipe of a page that slides out to the right, and was dragged to the right
    let (view, window) = makeView()
    defer { window.close() }
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: -100, y: 0))
    let x = view.unsafeLayer.position.x
    let swipe = makeSwipe(page: .catching(view.unsafeLayer, x: (start: x - 100, end: x)))
    swipe.drag(by: 25, velocity: 50)

    // when: let go of it
    swipe.letGo()

    // then: the page is where the pop has it, and its next slide starts from where it shows, as fast as it moved
    expect(view.unsafeLayer.position.x) == x
    PageTransition.slide(view.unsafeLayer, from: .zero)
    let slide = try (view.unsafeLayer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.fromValue as? CGPoint) == CGPoint(x: -75, y: 0)
    expect(slide.initialVelocity).to(beApproximatelyEqual(to: 50 * 75 / 5625.0, within: 1e-9))
  }

  func test_drag_caughtLeftOfPlace() throws {
    // given: a swipe of a page that is caught left of where it's shown, on its way in
    let (view, window) = makeView()
    defer { window.close() }
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: -20, y: 0))
    CATransaction.flush()

    // freeze the view's time as the slide begins, so the page is caught where it begins however busy the run loop is
    let slide = try view.unsafeLayer.animation(forKey: view.unsafeLayer.animationKeys().unwrap().first.unwrap()).unwrap()
    view.unsafeLayer.speed = 0
    view.unsafeLayer.timeOffset = slide.beginTime
    let pageArrival = PageTransition.slidingPosition(of: view.unsafeLayer)
    let swipe = makeSwipe(
      page: .catching(view.unsafeLayer, x: (start: view.unsafeLayer.position.x, end: view.unsafeLayer.position.x + 100)),
      pageArrival: { pageArrival().x }
    )
    let caughtProgress = swipe.progress
    expect(caughtProgress).to(beApproximatelyEqual(to: -0.2, within: 1e-9))

    // when: drag it to the left
    swipe.drag(by: -10, velocity: 0)

    // then: it stays left of where it's shown, but not left of where it would be by now
    expect(swipe.progress >= caughtProgress) == true
    expect(swipe.progress < 0) == true

    // when: the time goes on, and the swipe steps on, until the page would be shown by now
    // then: the page goes on in to where it's shown, with the finger left of it
    view.unsafeLayer.speed = 1
    view.unsafeLayer.timeOffset = 0
    func steppedProgress() -> CGFloat {
      swipe.step()
      return swipe.progress
    }
    expect(steppedProgress()).toEventually(beEqual(to: 0))
    swipe.drag(by: -10, velocity: 0)
    expect(swipe.progress) == 0
  }

  func test_drag_heldByArrival() {
    // given: a swipe of a page that is caught left of where it's shown, on its way in, held at where it would be now
    let (view, window) = makeView()
    defer { window.close() }
    let home = view.unsafeLayer.position.x
    view.unsafeLayer.position.x = home - 20
    let swipe = makeSwipe(page: .catching(view.unsafeLayer, x: (start: home, end: home + 100)), pageArrival: { home - 10 })

    // when: the finger flicks it to the left
    swipe.drag(by: -30, velocity: -1500)

    // then: the page stays where it would be now, without the finger's speed, and the pop doesn't finish
    expect(swipe.progress) == -0.1
    expect(swipe.velocity) == 0
    expect(swipe.isFinishing) == false

    // when: the finger flicks it to the right, still left of where it's held
    swipe.drag(by: -25, velocity: 1500)

    // then: the page is let go of from rest, and the flick finishes the pop
    expect(swipe.progress) == -0.1
    expect(swipe.velocity) == 0
    expect(swipe.isFinishing) == true

    // when: the finger drags it to the right, past where it's held
    swipe.drag(by: 15, velocity: 500)

    // then: the page moves with the finger, at its speed
    expect(swipe.progress).to(beApproximatelyEqual(to: -0.05, within: 1e-9))
    expect(swipe.velocity) == 5
  }

  func test_isFinishing_atShownEnd() {
    for caughtOffset in [0.0, -20] {
      // given: a swipe of a page at rest, or caught on its way in, whose arrival has it where it's shown
      let (view, window) = makeView()
      defer { window.close() }
      let home = view.unsafeLayer.position.x
      view.unsafeLayer.position.x = home + caughtOffset
      let swipe = makeSwipe(page: .catching(view.unsafeLayer, x: (start: home, end: home + 100)), pageArrival: { home })

      // when: the finger, left of where the page is shown, flicks it to the right
      swipe.drag(by: caughtOffset - 20, velocity: 1000)

      // then: the page is where it's shown, and the flick finishes the pop
      expect(swipe.progress, "\(caughtOffset)") == 0
      expect(swipe.velocity, "\(caughtOffset)") == 10
      expect(swipe.isFinishing, "\(caughtOffset)") == true
    }
  }

  func test_isFinishing() {
    // given: a swipe of a page that goes 100 points
    let (view, window) = makeView()
    defer { window.close() }
    let swipe = makeSwipe(page: .catching(view.unsafeLayer, x: (start: view.unsafeLayer.position.x, end: view.unsafeLayer.position.x + 100)))

    // then: a flick decides by its direction
    swipe.drag(by: 10, velocity: 600)
    expect(swipe.isFinishing) == true
    swipe.drag(by: 90, velocity: -600)
    expect(swipe.isFinishing) == false

    // then: also with the page stopped at either end
    swipe.drag(by: 150, velocity: -600)
    expect(swipe.progress) == 1
    expect(swipe.isFinishing) == false
    swipe.drag(by: -50, velocity: 600)
    expect(swipe.progress) == 0
    expect(swipe.isFinishing) == true

    // then: otherwise, it finishes when the page would coast past the middle
    swipe.drag(by: 60, velocity: 0)
    expect(swipe.isFinishing) == true
    swipe.drag(by: 40, velocity: 0)
    expect(swipe.isFinishing) == false
    swipe.drag(by: 35, velocity: 100)
    expect(swipe.isFinishing) == true
    swipe.drag(by: 65, velocity: -100)
    expect(swipe.isFinishing) == false
  }

  func test_release() {
    // given: a swipe with parts
    var released: [String] = []
    let swipe = makeSwipe(
      page: SwipeTrack(layer: CALayer(), y: 0, x: SwipeTrack.Line(start: 0, caught: 0, end: 100), opacity: nil, release: { _ in released.append("page") }),
      tracks: [SwipeTrack(layer: CALayer(), y: 0, x: nil, opacity: nil, release: { _ in released.append("other") })]
    )

    // when: let it go
    swipe.release()

    // then: every part is let go
    expect(released) == ["page", "other"]
  }

  func test_init_pageDoesNotMove() {
    // given: a page track that doesn't move
    var message: String?
    Assert.setTestAssertionFailureHandler { failureMessage, _, _, _, _ in
      message = failureMessage
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: make a swipe for it
    let swipe = makeSwipe(page: SwipeTrack(layer: CALayer(), y: 0, x: nil, opacity: nil, release: { _ in }))

    // then: it asserts
    expect(message) == "the page must move to the right"
    expect(swipe.progress) == 0
  }

  // MARK: - Helpers

  private func makeSwipe(page: SwipeTrack, pageArrival: (() -> CGFloat)? = nil, tracks: [SwipeTrack] = []) -> NavigationSwipe {
    NavigationSwipe(size: CGSize(width: 300, height: 480), slot: PageSlot(page: PlainPage(), cornerRadius: 0), page: page, pageArrival: pageArrival, tracks: tracks)
  }

  private func makeView() -> (view: BaseView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    container.addSubview(view)
    return (view, window)
  }
}
