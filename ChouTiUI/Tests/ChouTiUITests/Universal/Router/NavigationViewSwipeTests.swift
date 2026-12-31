//
//  NavigationViewSwipeTests.swift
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

#if os(iOS)

import UIKit

@_spi(Private) import ComposeUI
@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

@MainActor
class NavigationViewSwipeTests: XCTestCase {

  // MARK: - Begin

  func test_canSwipe() {
    // given: a navigation view with a bar
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }

    // then: a swipe starts on the pages, near the left edge
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 0, y: 300), on: navigationView)) == true
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 20, y: 300), on: navigationView)) == true
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 21, y: 300), on: navigationView)) == false
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 10, y: 10), on: navigationView)) == false
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: -1, y: 300), on: navigationView)) == false
    expect(navigationView.swipeGesture.recognizer.isEnabled) == true
    expect(navigationView.gestureRecognizers?.contains(navigationView.swipeGesture.recognizer)) == true
    expect(navigationView.swipeGesture.recognizer.maximumNumberOfTouches) == 1

    // when: turn the swipe off
    navigationView.swipeBack = .off

    // then: no swipe starts
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 0, y: 300), on: navigationView)) == false
    expect(navigationView.swipeGesture.recognizer.isEnabled) == false

    // when: turn it on again
    navigationView.swipeBack = .edge

    // then: it starts again
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 0, y: 300), on: navigationView)) == true
    expect(navigationView.swipeGesture.recognizer.isEnabled) == true
  }

  func test_init_swipeOff() {
    // given: a navigation view whose swipe is off
    let navigationView = NavigationView(rootPage: PlainPage(), swipeBack: .off)

    // then: its recognizer is off
    expect(navigationView.swipeBack) == .off
    expect(navigationView.swipeGesture.recognizer.isEnabled) == false
  }

  func test_canSwipe_full() {
    // given: a navigation view with a bar, whose swipe starts anywhere
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full

    // then: a swipe starts anywhere on the pages, but not on the bar or outside
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 0, y: 300), on: navigationView)) == true
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 250, y: 300), on: navigationView)) == true
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 250, y: 10), on: navigationView)) == false
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 301, y: 300), on: navigationView)) == false
    expect(navigationView.swipeGesture.recognizer.isEnabled) == true
  }

  func test_shouldBeginSwipe_velocity() {
    // given: a navigation view with a pushed page
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)

    // when: a finger lands at the left edge, and moves to the left, or more down than to the right
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    let left = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: -100, y: 0))
    let down = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 100))

    // then: no swipe starts
    expect(left) == false
    expect(down) == false
    expect(backCount) == 0

    // when: the finger moves to the right
    let right = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 99))

    // then: the recognizer can begin, and nothing goes back until it begins
    expect(right) == true
    expect(backCount) == 0
    expect(navigationView.swipe) == nil
  }

  func test_beginSwipe_rootPage() {
    // given: a navigation view that shows its root page
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = {
      backCount += 1
      return true
    }

    // when: a finger lands at the left edge, and moves to the right, and a swipe begins
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    let shouldBegin = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))
    let isBegun = beginSwipe(navigationView)

    // then: neither the recognizer nor the swipe begins, and nothing goes back
    expect(shouldBegin) == false
    expect(isBegun) == false
    expect(backCount) == 0
    expect(navigationView.swipe) == nil
  }

  func test_beginSwipe_optedOut() {
    // given: a navigation view with a pushed page that opts out of the swipe
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = {
      backCount += 1
      return true
    }
    let page = PlainPage()
    page.navigationCanSwipeBack = false
    navigationView.push(page, animated: false, completion: nil)

    // when: a finger lands at the left edge, and moves to the right, and a swipe begins
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    let shouldBegin = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))
    let isBegun = beginSwipe(navigationView)

    // then: neither the recognizer nor the swipe begins, and nothing goes back
    expect(shouldBegin) == false
    expect(isBegun) == false
    expect(backCount) == 0
  }

  func test_beginSwipe_refused() throws {
    // given: a navigation view with a pushed page, whose router refuses to go back
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { false }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let pageRecorder = AppearanceRecorder(page)

    // when: begin a swipe
    let isBegun = beginSwipe(navigationView)

    // then: it doesn't begin, and nothing moves
    expect(isBegun) == false
    expect(navigationView.swipe) == nil
    expect(try hostView(of: page).unsafeLayer.animationKeys()) == nil
    expect(pageRecorder.events) == []
  }

  func test_beginSwipe_withoutOnBack() {
    // given: a navigation view with a pushed page, and no block to go back
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.push(PlainPage(), animated: false, completion: nil)

    // then: a swipe doesn't begin
    expect(beginSwipe(navigationView)) == false
  }

  func test_beginSwipe_onBackDoesNotPop() {
    // given: a navigation view with a pushed page, whose block to go back says it pops but doesn't
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { true }
    navigationView.push(PlainPage(), animated: false, completion: nil)
    var message: String?
    Assert.setTestAssertionFailureHandler { failureMessage, _, _, _, _ in
      message = failureMessage
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: begin a swipe
    let isBegun = beginSwipe(navigationView)

    // then: it asserts, and doesn't begin
    expect(message) == "onBack returned true without popping"
    expect(isBegun) == false
  }

  func test_beginSwipe_popWithoutAnimation() {
    // given: a navigation view with a pushed page, whose block to go back pops without animation
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: false, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)

    // when: begin a swipe
    let isBegun = beginSwipe(navigationView)

    // then: it doesn't begin, and the page is popped
    expect(isBegun) == false
    expect(page.superview) == nil
  }

  // MARK: - Target

  func test_swipeTarget() throws {
    // given: a navigation view with a bar, and a pushed page
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)

    // then: a touch on the page at rest acts on the top page, and one on the bar or outside on none
    expect(navigationView.swipeTarget(at: CGPoint(x: 150, y: 300))?.kind) == .top
    expect(navigationView.swipeTarget(at: CGPoint(x: 150, y: 300))?.slot?.page) === page
    expect(navigationView.swipeTarget(at: CGPoint(x: 150, y: 20))) == nil
    expect(navigationView.swipeTarget(at: CGPoint(x: 150, y: 600))) == nil

    // when: another page slides in
    let other = PlainPage()
    var isPushed = false
    navigationView.push(other, animated: true, completion: { isPushed = true })

    // then: a touch anywhere on the pages acts on the page that slides in
    expect(navigationView.swipeTarget(at: CGPoint(x: 5, y: 300))?.kind) == .pushing
    expect(navigationView.swipeTarget(at: CGPoint(x: 5, y: 300))?.slot?.page) === other

    // when: it's popped once it's in place, and slides out
    expect(isPushed).toEventually(beTrue())
    navigationView.pop(animated: true, completion: nil)
    try freeze(navigationView, at: 0.05, into: hostView(of: other).unsafeLayer)

    // then: a touch where it shows acts on it, and one on the page under it acts on the top page
    expect(navigationView.swipeTarget(at: CGPoint(x: 290, y: 300))?.kind) == .popping
    expect(navigationView.swipeTarget(at: CGPoint(x: 290, y: 300))?.slot?.page) === other
    expect(navigationView.swipeTarget(at: CGPoint(x: 5, y: 300))?.kind) == .top
    expect(navigationView.swipeTarget(at: CGPoint(x: 5, y: 300))?.slot?.page) === page
    unfreeze(navigationView)
  }

  func test_swipe_poppingPage_restsBeforeDrag() throws {
    // given: a finger on a page that slides out after a pop
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(PlainPage(), animated: false, completion: nil)
    navigationView.push(page, animated: false, completion: nil)
    var isPopEnded = false
    navigationView.pop(animated: true, completion: { isPopEnded = true })
    CATransaction.flush()
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 299, y: 240), on: navigationView)) == true

    // when: the page is gone before the finger drags
    expect(isPopEnded).toEventually(beTrue())
    let shouldBegin = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: nothing is grabbed, and the page under it doesn't go back
    expect(shouldBegin) == false
    expect(navigationView.swipe) == nil
    expect(backCount) == 0
    expect(navigationView.pages.count) == 2
  }

  func test_swipe_poppingPage_anotherPopBeforeDrag() throws {
    // given: a finger on a page that slides out after a pop
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let pageBelow = PlainPage()
    let page = PlainPage()
    navigationView.push(pageBelow, animated: false, completion: nil)
    navigationView.push(page, animated: false, completion: nil)
    var popCount = 0
    navigationView.pop(animated: true, completion: { popCount += 1 })
    try freeze(navigationView, at: 0.05, into: hostView(of: page).unsafeLayer)
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 290, y: 240), on: navigationView)) == true

    // when: the page under it is popped from code before the finger drags
    navigationView.pop(animated: true, completion: { popCount += 1 })
    let shouldBegin = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: neither page is grabbed, and nothing more goes back
    expect(shouldBegin) == false
    expect(navigationView.swipe) == nil
    expect(backCount) == 0
    unfreeze(navigationView)
    expect(popCount).toEventually(beEqual(to: 2))
    expect(navigationView.pages.count) == 1
    expect(page.superview) == nil
    expect(pageBelow.superview) == nil
  }

  func test_swipe_pushingPage_restsBeforeDrag() throws {
    // given: a finger in the middle of a page that slides in, which an edge swipe takes only while the page moves
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    var isPushed = false
    navigationView.push(PlainPage(), animated: true, completion: { isPushed = true })
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: navigationView)) == true

    // when: the page is in place before the finger drags
    expect(isPushed).toEventually(beTrue())
    let shouldBegin = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: the page isn't swiped back from the middle
    expect(shouldBegin) == false
    expect(navigationView.swipe) == nil
    expect(backCount) == 0
    expect(navigationView.pages.count) == 2
  }

  func test_swipe_topPage_pushBeforeShouldBegin() throws {
    // given: a finger near the left edge of a page at rest
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true

    // when: another page is pushed from code before the recognizer asks to begin
    let other = PlainPage()
    navigationView.push(other, animated: true, completion: nil)
    let shouldBegin = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer doesn't begin, so the new page isn't swiped back
    expect(shouldBegin) == false
    expect(navigationView.swipe) == nil
    expect(backCount) == 0
    expect(navigationView.pages.last) === other
  }

  func test_swipe_pushingPage_pushBeforeBegan() throws {
    // given: a finger on a page that slides in, whose recognizer may begin
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: true, completion: nil)
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 150, y: 300), on: navigationView)) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == true

    // when: another page is pushed from code before the recognizer begins, and slides in
    let other = PlainPage()
    navigationView.push(other, animated: true, completion: nil)
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: the swipe doesn't start on the new page, although it slides in too
    expect(navigationView.swipe) == nil
    expect(backCount) == 0
    expect(navigationView.pages.last) === other
    expect(navigationView.swipeTarget(at: CGPoint(x: 150, y: 300))?.kind) == .pushing
  }

  // MARK: - Finish and Cancel

  func test_swipe_finish() throws {
    // given: a navigation view with a pushed page
    let root = PlainPage()
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(rootPage: root, bar: bar)
    defer { window.close() }
    var completions: [String] = []
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: { completions.append("pop") })
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let pageHost = try hostView(of: page)
    let rootRecorder = AppearanceRecorder(root)
    let pageRecorder = AppearanceRecorder(page)

    // when: begin a swipe
    expect(beginSwipe(navigationView)) == true

    // then: the pages show where they are, without animations, and the page under it appears
    let parts = try barParts(of: bar)
    expect(navigationView.swipe?.progress) == 0
    expect(pageHost.frame.minX) == 0
    expect(pageHost.unsafeLayer.animationKeys()) == nil
    expect(try hostView(of: root).unsafeLayer.animationKeys()) == nil
    expect(parts.allSatisfy { $0.unsafeLayer.animationKeys() == nil }) == true
    expect(pageRecorder.events) == [.viewWillDisappear]
    expect(rootRecorder.events) == [.viewWillAppear]

    // when: drag it past the middle
    navigationView.dragSwipe(by: 200, velocity: 0)

    // then: the pages and the bar follow the finger, without animations
    expect(pageHost.frame.minX) == 200
    expect(try hostView(of: root).frame.minX).to(beApproximatelyEqual(to: -100 / 3, within: 1e-9))
    expect(pageHost.unsafeLayer.animationKeys()) == nil
    expect(try hostView(of: root).unsafeLayer.animationKeys()) == nil
    expect(parts.allSatisfy { $0.unsafeLayer.animationKeys() == nil }) == true

    // when: let go
    navigationView.endSwipe(by: 200, velocity: 0)

    // then: the parts slide on from where they are to where the pop ends, and the pop finishes
    expect(navigationView.swipe) == nil
    expect(pageHost.frame.minX) == 300
    expect(try slideOffsets(of: pageHost)) == [CGPoint(x: -100, y: 0)]
    expect(parts.allSatisfy { $0.unsafeLayer.animationKeys()?.isEmpty == false }) == true
    expect(completions).toEventually(beEqual(to: ["pop"]))
    expect(page.superview) == nil
    expect(pageRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_swipe_cancel() throws {
    // given: a navigation view with a pushed page, and a swipe that drags it
    let root = PlainPage()
    let (navigationView, window) = makeNavigationView(rootPage: root)
    defer { window.close() }
    var completions: [String] = []
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: { completions.append("pop") })
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let rootRecorder = AppearanceRecorder(root)
    let pageRecorder = AppearanceRecorder(page)
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 60, velocity: 0)

    // when: let go before the middle
    navigationView.endSwipe(by: 90, velocity: 0)

    // then: the page comes back from where it is, and the pop still completes, with the page on top
    let pageHost = try hostView(of: page)
    expect(try slideOffsets(of: pageHost)) == [CGPoint(x: 90, y: 0)]
    expect(navigationView.swipe) == nil
    expect(completions).toEventually(beEqual(to: ["pop"]))
    expect(page.superview) != nil
    expect(navigationView.subviews.filter { $0 is PageHostView }) == [pageHost]
    expect(pageRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
    expect(rootRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_cancelSwipe() throws {
    // given: a navigation view with a pushed page, and a swipe that drags it
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let pageRecorder = AppearanceRecorder(page)
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 250, velocity: 0)

    // when: the system cancels the swipe past the middle
    navigationView.cancelSwipe()

    // then: the page comes back
    expect(navigationView.swipe) == nil
    expect(pageRecorder.events).toEventually(beEqual(to: [.viewWillDisappear, .viewWillAppear, .viewDidAppear]))
    expect(page.superview) != nil
  }

  func test_swipe_leavesWindow_atStart() throws {
    // given: a navigation view whose swipe drags a pushed page back to where the pop starts
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: -100, velocity: 0)
    let pageHostView = try hostView(of: page)

    // when: the navigation view leaves the window
    navigationView.removeFromSuperview()

    // then: the swipe is cancelled, and the page that came back is where it belongs
    expect(navigationView.swipe) == nil
    expect(pageHostView.frame.minX) == 0
    expect(pageHostView.unsafeLayer.animationKeys()) == nil
  }

  func test_swipe_flick() throws {
    for (translation, velocity, isFinishing) in [(CGFloat(30), CGFloat(600), true), (250, -600, false), (90, 400, true), (210, -400, false)] {
      // given: a navigation view with a pushed page, and a swipe that drags it
      let (navigationView, window) = makeNavigationView()
      defer { window.close() }
      navigationView.onBack = { [weak navigationView] in
        navigationView?.pop(animated: true, completion: nil)
        return true
      }
      let page = PlainPage()
      navigationView.push(page, animated: false, completion: nil)
      let pageHost = try hostView(of: page)
      expect(beginSwipe(navigationView)) == true

      // when: let go while it moves
      navigationView.endSwipe(by: translation, velocity: velocity)

      // then: how fast it moves decides where it goes, and it goes on as fast
      let slide = try (pageHost.unsafeLayer.animationKeys().unwrap().compactMap { pageHost.unsafeLayer.animation(forKey: $0) as? CASpringAnimation }.last).unwrap()
      let offset = try (slide.fromValue as? CGPoint).unwrap().x
      expect(offset) == (isFinishing ? translation - 300 : translation)
      expect(slide.initialVelocity).to(beApproximatelyEqual(to: -velocity / offset, within: 1e-9))
      expect(page.superview == nil).toEventually(beEqual(to: isFinishing))
    }
  }

  // MARK: - Catch

  func test_swipe_catchesPush() throws {
    // given: a navigation view that pushes a page
    let root = PlainPage()
    let (navigationView, window) = makeNavigationView(rootPage: root)
    defer { window.close() }
    var completions: [String] = []
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: { completions.append("pop") })
      return true
    }
    let page = PlainPage()
    let rootRecorder = AppearanceRecorder(root)
    let pageRecorder = AppearanceRecorder(page)
    navigationView.push(page, animated: true, completion: { completions.append("push") })
    let pageHost = try hostView(of: page)

    // when: begin a swipe before the page moves
    expect(beginSwipe(navigationView)) == true

    // then: the page shows where the push starts it, all the way out
    expect(pageHost.frame.minX) == 300
    expect(pageHost.unsafeLayer.animationKeys()) == nil
    expect(navigationView.swipe?.progress) == 1

    // when: drag it in, and let go before the middle
    navigationView.dragSwipe(by: -240, velocity: 0)
    navigationView.endSwipe(by: -240, velocity: 0)

    // then: the page comes in from where it was dragged, and stays
    expect(try slideOffsets(of: pageHost).last) == CGPoint(x: 60, y: 0)
    expect(completions.sorted()).toEventually(beEqual(to: ["pop", "push"]))
    expect(page.superview) != nil
    expect(navigationView.subviews.filter { $0 is PageHostView }) == [pageHost]
    expect(pageRecorder.events.last) == .viewDidAppear
    expect(rootRecorder.events.last) == .viewDidDisappear
  }

  // MARK: - Touch

  func test_hitTest_atRest() throws {
    // given: a navigation view with a bar, and a pushed page with a button
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(bar: bar)
    defer { window.close() }
    let page = PlainPage()
    let button = BaseView(frame: CGRect(x: 100, y: 200, width: 50, height: 50))
    page.addSubview(button)
    navigationView.push(page, animated: false, completion: nil)
    navigationView.layoutIfNeeded()

    // then: a touch goes to the page's button, and to the bar
    expect(navigationView.hitTest(CGPoint(x: 120, y: 220), with: nil)) === button
    expect(isInBar(navigationView.hitTest(CGPoint(x: 150, y: 20), with: nil), bar)) == true
  }

  func test_hitTest_whileMoving() throws {
    for swipeBack in [NavigationView.SwipeBack.edge, .full, .off] {
      // given: a navigation view with a bar, and a page with a button that slides in
      let bar = NavigationBar()
      let (navigationView, window) = makeNavigationView(bar: bar)
      defer { window.close() }
      navigationView.swipeBack = swipeBack
      let page = PlainPage()
      let button = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
      page.addSubview(button)
      var isPushed = false
      navigationView.push(page, animated: true, completion: { isPushed = true })
      navigationView.layoutIfNeeded()

      // then: the navigation view takes a touch on the page, which is still far from its place, the bar takes one on it,
      // and none outside it is taken
      expect(navigationView.hitTest(CGPoint(x: 120, y: 220), with: nil), "\(swipeBack)") === navigationView
      expect(isInBar(navigationView.hitTest(CGPoint(x: 150, y: 20), with: nil), bar), "\(swipeBack)") == true
      expect(navigationView.hitTest(CGPoint(x: 150, y: 600), with: nil), "\(swipeBack)") == nil

      // when: the push ends
      expect(isPushed).toEventually(beEqual(to: true))

      // then: the touches go to the page and the bar again
      expect(navigationView.hitTest(CGPoint(x: 120, y: 220), with: nil), "\(swipeBack)") === button
      expect(isInBar(navigationView.hitTest(CGPoint(x: 150, y: 20), with: nil), bar), "\(swipeBack)") == true
    }
  }

  func test_hitTest_popping() throws {
    for swipeBack in [NavigationView.SwipeBack.edge, .full, .off] {
      // given: a root page with a narrow button, which comes back as the page over it is popped
      let root = PlainPage()
      let button = BaseView(frame: CGRect(x: 100, y: 200, width: 44, height: 44))
      root.addSubview(button)
      let (navigationView, window) = makeNavigationView(rootPage: root)
      defer { window.close() }
      navigationView.swipeBack = swipeBack
      let page = PlainPage()
      navigationView.push(page, animated: false, completion: nil)
      var isPopped = false
      navigationView.pop(animated: true, completion: { isPopped = true })
      let rootHost = try hostView(of: root)
      let pageHost = try hostView(of: page)

      // when: the root page is still far from its place
      try freeze(navigationView, at: 0.05, into: pageHost.unsafeLayer)
      let farOffset = try shownX(of: rootHost) - rootHost.unsafeLayer.position.x
      expect(farOffset < -30, "\(swipeBack)") == true

      // then: the navigation view takes a touch on it
      expect(navigationView.hitTest(CGPoint(x: 122 + farOffset, y: 222), with: nil), "\(swipeBack)") === navigationView

      // when: the root page is nearly in place, and the popped page still slides out
      navigationView.unsafeLayer.timeOffset += 0.15
      CATransaction.flush()
      let offset = try shownX(of: rootHost) - rootHost.unsafeLayer.position.x
      expect(offset < -5 && offset > -30, "\(swipeBack)") == true
      expect(navigationView.isMoving, "\(swipeBack)") == true

      // then: the button takes a touch where it shows, and not where it will be
      expect(navigationView.hitTest(CGPoint(x: 101 + offset, y: 222), with: nil), "\(swipeBack)") === button
      expect(navigationView.hitTest(CGPoint(x: 143, y: 222), with: nil), "\(swipeBack)") === root

      // then: the navigation view takes a touch on the popped page, also where the root page is under it, and none outside
      // is taken
      let poppedX = try shownX(of: pageHost) - pageHost.bounds.width / 2
      expect(poppedX + 1 - offset < 300, "\(swipeBack)") == true
      expect(navigationView.hitTest(CGPoint(x: poppedX + 1, y: 222), with: nil), "\(swipeBack)") === navigationView
      expect(navigationView.hitTest(CGPoint(x: 150, y: 600), with: nil), "\(swipeBack)") == nil

      // when: the pop ends
      unfreeze(navigationView)
      expect(isPopped).toEventually(beEqual(to: true))

      // then: the button takes a touch in its place
      expect(navigationView.hitTest(CGPoint(x: 143, y: 222), with: nil), "\(swipeBack)") === button
    }
  }

  func test_hitTest_pushing() throws {
    // given: a page with a row that slides in
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    let row = BaseView(frame: CGRect(x: 0, y: 200, width: 300, height: 44))
    page.addSubview(row)
    navigationView.push(page, animated: true, completion: nil)
    let pageHost = try hostView(of: page)
    try freeze(navigationView, at: 0.25, into: pageHost.unsafeLayer)
    let offset = try shownX(of: pageHost) - pageHost.unsafeLayer.position.x
    expect(offset > 5 && offset < 30) == true

    // then: the row takes a touch once the page is nearly in place, and the navigation view one on the page below
    let point = CGPoint(x: 150, y: 222)
    expect(navigationView.hitTest(point, with: nil)) === row
    expect(navigationView.hitTest(CGPoint(x: 1, y: 222), with: nil)) === navigationView

    // when: the finger on the row drags sideways
    expect(navigationView.swipeGesture.receiveTouch(at: point, on: row)) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: the swipe catches the page, and the navigation view takes the touches
    expect(navigationView.swipe?.slot.page) === page
    expect(navigationView.hitTest(point, with: nil)) === navigationView
    unfreeze(navigationView)
  }

  func test_tapRow_popping() throws {
    // given: a root page that comes back as the page over it is popped
    let root = PlainPage()
    let row = BaseView(frame: CGRect(x: 0, y: 200, width: 300, height: 44))
    root.addSubview(row)
    let (navigationView, window) = makeNavigationView(rootPage: root)
    defer { window.close() }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let rootRecorder = AppearanceRecorder(root)
    var ends: [String] = []
    navigationView.pop(animated: true, completion: { ends.append("pop") })
    let rootHost = try hostView(of: root)
    try freeze(navigationView, at: 0.2, into: hostView(of: page).unsafeLayer)
    expect(navigationView.hitTest(CGPoint(x: 150, y: 222), with: nil)) === row
    let shownX = try shownX(of: rootHost)

    // when: a tap on the row pushes another page before the pop ends
    let nextPage = PlainPage()
    navigationView.push(nextPage, animated: true, completion: { ends.append("push") })

    // then: the root page goes back from where it shows, and both transitions end
    expect(try self.shownX(of: rootHost)).to(beApproximatelyEqual(to: shownX, within: 0.5))
    expect(ends) == []
    unfreeze(navigationView)
    expect(ends).toEventually(beEqual(to: ["pop", "push"]))
    expect(navigationView.pages.last) === nextPage
    expect(page.superview) == nil
    expect(rootRecorder.events.last) == .viewDidDisappear
  }

  func test_hitTest_whileSwiping() throws {
    // given: a navigation view whose swipe drags a pushed page
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(bar: bar)
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)
    expect(beginSwipe(navigationView)) == true

    // then: the navigation view takes a touch on the page and on the bar
    expect(navigationView.hitTest(CGPoint(x: 120, y: 220), with: nil)) === navigationView
    expect(navigationView.hitTest(CGPoint(x: 150, y: 20), with: nil)) === navigationView

    // when: the finger drags the page away, so the page under it shows
    navigationView.dragSwipe(by: 250, velocity: 0)

    // then: the navigation view takes a touch on the page under it too
    expect(navigationView.hitTest(CGPoint(x: 120, y: 220), with: nil)) === navigationView
  }

  func test_push_endsAtRest() throws {
    // given: a navigation view
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }

    // when: push a page
    let page = PlainPage()
    var pushTime: TimeInterval?
    navigationView.push(page, animated: true, completion: { pushTime = CACurrentMediaTime() })
    let pageHost = try hostView(of: page)
    let home = pageHost.unsafeLayer.position.x
    let startTime = CACurrentMediaTime()

    // then: the push takes about as long as a settled spring, and ends once the page shows in
    expect(pushTime).toEventuallyNot(beNil(), timeout: 2)
    let duration = try pushTime.unwrap() - startTime
    expect(duration > 0.3) == true
    expect(duration < 0.8) == true
    expect(try abs(shownX(of: pageHost) - home) < 0.5) == true
  }

  func test_doubleTap_push() throws {
    // given: a root page with a row, and a page that slides in after the row's first tap
    let root = PlainPage()
    let row = BaseView(frame: CGRect(x: 0, y: 200, width: 300, height: 44))
    root.addSubview(row)
    let (navigationView, window) = makeNavigationView(rootPage: root)
    defer { window.close() }
    expect(navigationView.hitTest(CGPoint(x: 120, y: 220), with: nil)) === row
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    var isPushed = false
    navigationView.push(page, animated: true, completion: { isPushed = true })
    let pageHost = try hostView(of: page)
    let home = pageHost.unsafeLayer.position.x
    CATransaction.flush()
    wait(timeout: 0.05)
    let shownX = try shownX(of: pageHost)

    // when: the row's second tap lands
    let view = navigationView.hitTest(CGPoint(x: 120, y: 220), with: nil)

    // then: the navigation view takes it, so the row doesn't push again, and the page goes on in
    expect(view) === navigationView
    expect(navigationView.swipe) == nil
    expect(try self.shownX(of: pageHost) < shownX).toEventually(beEqual(to: true))
    expect(isPushed).toEventually(beEqual(to: true))
    expect(try abs(self.shownX(of: pageHost) - home) < 0.5) == true
    expect(navigationView.pages.count) == 2
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_receiveSwipeTouch_whileMoving() throws {
    let touches: [(String, CGPoint, NavigationView.SwipeBack, Bool)] = [
      ("page", CGPoint(x: 200, y: 240), .edge, true),
      ("bar", CGPoint(x: 150, y: 20), .edge, false),
      ("off", CGPoint(x: 200, y: 240), .off, false),
      ("outside", CGPoint(x: 200, y: 600), .full, false),
    ]
    for (name, point, swipeBack, isReceived) in touches {
      // given: a page that slides in
      let (navigationView, window) = makeNavigationView()
      defer { window.close() }
      navigationView.swipeBack = swipeBack
      navigationView.push(PlainPage(), animated: true, completion: nil)

      // then: a touch can start a swipe anywhere on the page, but not on the bar, in `.off` or outside
      expect(navigationView.swipeGesture.receiveTouch(at: point, on: navigationView), name) == isReceived
    }
  }

  func test_swipe_pushingPage() throws {
    let pagePoint = CGPoint(x: 280, y: 240)
    let ends: [(String, CGPoint, CGFloat, CGFloat)] = [
      ("back", pagePoint, 100, 1000),
      ("page below", CGPoint(x: 20, y: 240), 100, 1000),
      ("cancel", pagePoint, 100, -1000),
      ("left", pagePoint, -100, -1000),
    ]
    for (name, point, startVelocity, endVelocity) in ends {
      // given: a page that slides in under a bar
      let root = PlainPage()
      root.navigationBarContent.value.title = "Root"
      let bar = NavigationBar()
      let (navigationView, window) = makeNavigationView(rootPage: root, bar: bar)
      defer { window.close() }
      var backCount = 0
      navigationView.onBack = { [weak navigationView] in
        backCount += 1
        navigationView?.pop(animated: true, completion: nil)
        return true
      }
      let rootHost = try hostView(of: root)
      let rootHome = rootHost.unsafeLayer.position
      let rootTitleHome = try title(of: root, in: bar).unsafeLayer.position
      let page = PlainPage()
      page.navigationBarContent.value.title = "Page"
      var isPushed = false
      navigationView.push(page, animated: true, completion: { isPushed = true })
      let pageHost = try hostView(of: page)
      let pageHome = pageHost.unsafeLayer.position
      navigationView.layoutIfNeeded()
      let pageTitle = try title(of: page, in: bar)
      let pageTitleHome = pageTitle.unsafeLayer.position
      try freeze(navigationView, at: 0.05, into: pageHost.unsafeLayer)

      // then: a finger on the page, or on the page below it, can drag it either way, but not down
      expect(navigationView.swipeGesture.receiveTouch(at: point, on: navigationView), name) == true
      expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 0, y: 100)), name) == false
      expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: -startVelocity, y: 0)), name) == true

      // when: the finger drags it
      expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: startVelocity, y: 0)), name) == true
      let shownX = try shownX(of: pageHost)
      navigationView.swipeGesture.follow(.began, translation: 0, velocity: startVelocity, time: 10)

      // then: the swipe asks to go back, and the pop starts where the page shows, a moment after it showed on its way in
      expect(backCount, name) == 1
      expect(navigationView.swipe?.slot.page, name) === page
      let caughtX = pageHost.unsafeLayer.position.x
      expect(pageHost.unsafeLayer.animationKeys(), name) == nil
      expect(caughtX <= shownX, name) == true
      expect(caughtX > shownX - 20, name) == true
      let translation = startVelocity > 0 ? 30.0 : -30.0
      navigationView.swipeGesture.follow(.changed, translation: translation, velocity: startVelocity, time: 10)
      expect(pageHost.unsafeLayer.position.x).to(beApproximatelyEqual(to: caughtX + translation, within: 1))

      // when: the finger lets go
      navigationView.swipeGesture.follow(.ended, translation: translation, velocity: endVelocity, time: 10)
      unfreeze(navigationView)

      // then: the page goes, or comes back, and the pages and their titles end where they belong
      expect(isPushed, name).toEventually(beEqual(to: true))
      if endVelocity > 0 {
        expect(page.superview, name).toEventually(beNil())
        let rootTitle = try title(of: root, in: bar)
        expect(rootHost.unsafeLayer.animationKeys(), name).toEventually(beNil())
        expect(rootTitle.unsafeLayer.animationKeys(), name).toEventually(beNil())
        expect(rootHost.unsafeLayer.position, name) == rootHome
        expect(rootTitle.unsafeLayer.position, name) == rootTitleHome
      } else {
        expect(pageHost.unsafeLayer.animationKeys(), name).toEventually(beNil())
        expect(pageTitle.unsafeLayer.animationKeys(), name).toEventually(beNil())
        expect(pageHost.unsafeLayer.position, name) == pageHome
        expect(pageTitle.unsafeLayer.position, name) == pageTitleHome
        expect(navigationView.pages.last, name) === page
      }
    }
  }

  func test_swipe_pushingPage_barFades() throws {
    // given: a page that slides in under a bar, whose items fade on screen
    let root = PlainPage()
    root.navigationBarContent.value.title = "Root"
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(rootPage: root, bar: bar)
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    page.navigationBarContent.value.title = "Page"
    navigationView.push(page, animated: true, completion: nil)
    navigationView.layoutIfNeeded()
    let rootTitle = try title(of: root, in: bar).unsafeLayer
    let pageTitle = try title(of: page, in: bar).unsafeLayer
    CATransaction.flush()

    // given: the root's title has its time stopped on the way
    rootTitle.timeOffset = try rootTitle.animation(forKey: "opacity").unwrap().beginTime + 0.05
    rootTitle.speed = 0
    let shownRootOpacity = try rootTitle.presentation().unwrap().opacity
    expect(shownRootOpacity > 0 && shownRootOpacity < 1) == true

    // when: a finger catches it
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: the titles are caught at what they show
    let swipe = try navigationView.swipe.unwrap()
    let caughtProgress = swipe.progress
    let caughtRootOpacity = rootTitle.opacity
    expect(caughtRootOpacity).to(beApproximatelyEqual(to: shownRootOpacity, within: 1e-3))

    // when: the finger drags the page halfway to where it's shown
    let distance = navigationView.bounds.width * caughtProgress
    navigationView.swipeGesture.follow(.changed, translation: -distance / 2, velocity: -100, time: 10)

    // then: the root's title fades out on the way, along with the page's title fading in
    expect(swipe.progress).to(beApproximatelyEqual(to: caughtProgress / 2, within: 0.01))
    expect(rootTitle.opacity).to(beApproximatelyEqual(to: caughtRootOpacity / 2, within: 0.01))
    expect(pageTitle.opacity > 0) == true

    // when: the finger drags the page past where it's shown, which stops it there exactly, where the distance could
    // round to a hair short of it
    navigationView.swipeGesture.follow(.changed, translation: -distance - 10, velocity: -100, time: 10)

    // then: only the page's title shows
    expect(rootTitle.opacity) == 0
    expect(pageTitle.opacity) == 1
  }

  func test_swipe_pushingPage_refused() throws {
    // given: a page that slides in, and a router that refuses to go back
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { false }
    let page = PlainPage()
    let pageRecorder = AppearanceRecorder(page)
    var isPushed = false
    navigationView.push(page, animated: true, completion: { isPushed = true })
    let pageHost = try hostView(of: page)
    let pageHome = pageHost.unsafeLayer.position
    CATransaction.flush()
    wait(timeout: 0.05)

    // when: a finger drags it to the right, and the navigation view lays out
    let shownX = try shownX(of: pageHost)
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)
    navigationView.setNeedsLayout()
    navigationView.layoutIfNeeded()

    // then: the push goes on in from where the page shows, and ends where the page belongs
    expect(navigationView.swipe) == nil
    expect(try self.shownX(of: pageHost) <= shownX) == true
    expect(try self.shownX(of: pageHost) > shownX - 20) == true
    expect(isPushed).toEventually(beEqual(to: true))
    expect(pageHost.unsafeLayer.animationKeys()).toEventually(beNil())
    expect(pageHost.unsafeLayer.position) == pageHome
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_swipe_poppingPage() throws {
    let ends: [(String, (NavigationView) -> Void, Bool)] = [
      ("drag right", { navigationView in
        navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)
        navigationView.swipeGesture.follow(.ended, translation: 100, velocity: 1000, time: 10)
      }, true),
      ("pull back", { navigationView in
        navigationView.swipeGesture.follow(.began, translation: 0, velocity: -100, time: 10)
        navigationView.swipeGesture.follow(.changed, translation: -400, velocity: -100, time: 10)
        navigationView.swipeGesture.follow(.ended, translation: -400, velocity: 0, time: 10)
      }, false),
    ]
    for (name, end, isPopped) in ends {
      // given: a page that slides out after a pop
      let root = PlainPage()
      let (navigationView, window) = makeNavigationView(rootPage: root)
      defer { window.close() }
      var backCount = 0
      navigationView.onBack = { [weak navigationView] in
        backCount += 1
        navigationView?.pop(animated: true, completion: nil)
        return true
      }
      let page = PlainPage()
      navigationView.push(page, animated: false, completion: nil)
      let pageRecorder = AppearanceRecorder(page)
      var isPopEnded = false
      navigationView.pop(animated: true, completion: { isPopEnded = true })
      try freeze(navigationView, at: 0.05, into: hostView(of: page).unsafeLayer)

      // then: a finger on it can drag it either way, but not down
      expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 280, y: 240), on: navigationView), name) == true
      expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: -100, y: 0)), name) == true
      expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0)), name) == true
      expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 0, y: 100)), name) == false

      // when: the finger drags it, and lets go
      end(navigationView)
      unfreeze(navigationView)

      // then: the page goes away or comes back, without asking to go back
      expect(isPopEnded, name).toEventually(beEqual(to: true))
      expect(backCount, name) == 0
      expect(navigationView.swipe, name) == nil
      if isPopped {
        expect(page.superview, name).toEventually(beNil())
        expect(navigationView.pages.count, name) == 1
        expect(pageRecorder.events, name) == [.viewWillDisappear, .viewDidDisappear]
      } else {
        expect(navigationView.pages.last, name) === page
        expect(page.superview, name) != nil
        expect(pageRecorder.events, name).toEventually(beEqual(to: [.viewWillDisappear, .viewWillAppear, .viewDidAppear]))
      }
    }
  }

  func test_swipe_afterMove() throws {
    for (mode, isPush) in [(NavigationView.SwipeBack.edge, true), (.edge, false), (.full, true), (.full, false)] {
      let name = "\(mode) \(isPush ? "push" : "pop")"

      // given: a finger that lands in the middle of a page that slides in or out
      let (navigationView, window) = makeNavigationView()
      defer { window.close() }
      navigationView.swipeBack = mode
      var backCount = 0
      navigationView.onBack = { [weak navigationView] in
        backCount += 1
        navigationView?.pop(animated: true, completion: nil)
        return true
      }
      navigationView.push(PlainPage(), animated: false, completion: nil)
      navigationView.push(PlainPage(), animated: false, completion: nil)
      var isMoveEnded = false
      if isPush {
        navigationView.push(PlainPage(), animated: true, completion: { isMoveEnded = true })
      } else {
        navigationView.pop(animated: true, completion: { isMoveEnded = true })
      }
      CATransaction.flush()
      let point = CGPoint(x: 150, y: 300)
      expect(navigationView.swipeGesture.receiveTouch(at: point, on: navigationView.hitTest(point, with: nil)), name) == true

      // when: it drags to the right once the page is at rest
      expect(isMoveEnded, name).toEventually(beTrue())

      // then: the swipe doesn't start
      expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0)), name) == false
      expect(backCount, name) == 0

      // when: a finger lands at rest near the left edge
      let edgePoint = CGPoint(x: 5, y: 300)
      expect(navigationView.swipeGesture.receiveTouch(at: edgePoint, on: navigationView.hitTest(edgePoint, with: nil)), name) == true

      // then: it can swipe back
      expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0)), name) == true
    }
  }

  func test_popThenPush_coveredPop() throws {
    // given: a page that slides out under a page that replaces it without animation
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)
    navigationView.push(PlainPage(), animated: false, completion: nil)
    var isPopEnded = false
    navigationView.pop(animated: true, completion: { isPopEnded = true })
    let page = PlainPage()
    let row = BaseView(frame: CGRect(x: 0, y: 200, width: 300, height: 200))
    page.addSubview(row)
    navigationView.push(page, animated: false, completion: nil)
    CATransaction.flush()
    expect(isPopEnded) == false

    // then: the page on top is at rest, so a tap goes to its row, and a touch in its middle doesn't swipe back
    let point = CGPoint(x: 150, y: 300)
    expect(navigationView.isMoving) == false
    expect(navigationView.hitTest(point, with: nil)) === row
    expect(navigationView.swipeGesture.receiveTouch(at: point, on: row)) == false
    expect(backCount) == 0
    expect(isPopEnded).toEventually(beTrue())
    expect(navigationView.pages.last) === page
  }

  func test_swipe_poppingPage_pageBelow() throws {
    // given: a page that slides out after a pop, over a page that can swipe back
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let pageBelow = PlainPage()
    navigationView.push(pageBelow, animated: false, completion: nil)
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    navigationView.pop(animated: true, completion: nil)
    try freeze(navigationView, at: 0.1, into: hostView(of: page).unsafeLayer)

    // then: a finger on the page below swipes it back, to the right only
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 20, y: 240), on: navigationView)) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: -100, y: 0))) == false
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == true

    // when: the finger drags it, and lets go
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)
    expect(backCount) == 1
    expect(navigationView.swipe?.slot.page) === pageBelow
    navigationView.swipeGesture.follow(.ended, translation: 30, velocity: 1000, time: 10)
    unfreeze(navigationView)

    // then: both pages go away
    expect(navigationView.pages.count) == 1
    expect(page.superview).toEventually(beNil())
    expect(pageBelow.superview).toEventually(beNil())
  }

  func test_swipe_poppingPage_pageBelowOnItsWay() throws {
    // given: a page that slides out after a pop, over a page that slides in from the left, under a bar
    let root = PlainPage()
    root.navigationBarContent.value.title = "Root"
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(rootPage: root, bar: bar)
    defer { window.close() }
    navigationView.swipeBack = .full
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let pageBelow = PlainPage()
    pageBelow.navigationBarContent.value.title = "Below"
    navigationView.push(pageBelow, animated: false, completion: nil)
    let page = PlainPage()
    page.navigationBarContent.value.title = "Page"
    navigationView.push(page, animated: false, completion: nil)
    navigationView.pop(animated: true, completion: nil)
    navigationView.layoutIfNeeded()
    let pageBelowHost = try hostView(of: pageBelow)
    let pageHost = try hostView(of: page)
    let pageBelowTitle = try title(of: pageBelow, in: bar).unsafeLayer
    let home = pageBelowHost.unsafeLayer.position.x

    // when: the pages' time is frozen once the page over the page below is out of the way at the left edge
    try freeze(navigationView, at: 0.1, into: pageHost.unsafeLayer)
    let pageX = PageTransition.shownPosition(of: pageHost.unsafeLayer).x - pageHost.bounds.width / 2
    expect(pageX > 60) == true
    let arrival = PageTransition.slidingPosition(of: pageBelowHost.unsafeLayer)

    // when: a finger lands on the page below, and drags it to the right and back to the left
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 20, y: 240), on: navigationView)) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)
    let caughtX = pageBelowHost.unsafeLayer.position.x
    navigationView.swipeGesture.follow(.changed, translation: 30, velocity: 100, time: 10)
    navigationView.swipeGesture.follow(.changed, translation: -60, velocity: -100, time: 10)

    // then: the page below is caught on its way in, and is dragged back to where it was caught, where it would be now
    expect(navigationView.swipe?.slot.page) === pageBelow
    expect(caughtX < home) == true
    expect(pageBelowHost.unsafeLayer.position.x).to(beApproximatelyEqual(to: caughtX, within: 0.5))

    // when: the catch goes to the screen, and the swipe steps on, while the time stands still
    CATransaction.flush()
    navigationView.swipe?.step()

    // then: the page stays there
    expect(pageBelowHost.unsafeLayer.position.x).to(beApproximatelyEqual(to: caughtX, within: 0.5))

    // when: the time moves on a little, and the swipe steps on
    navigationView.unsafeLayer.timeOffset += 0.03
    navigationView.swipe?.step()

    // then: the page moves on in as it would have without the swipe
    expect(pageBelowHost.unsafeLayer.position.x).to(beApproximatelyEqual(to: arrival().x, within: 0.5))
    expect(pageBelowHost.unsafeLayer.position.x > caughtX + 1) == true
    expect(pageBelowHost.unsafeLayer.position.x < home - 1) == true

    // when: the time goes on
    unfreeze(navigationView)

    // then: it goes on in under the finger to where it's shown, and so does its title
    expect(pageBelowHost.unsafeLayer.position.x).toEventually(beEqual(to: home))
    expect(pageBelowTitle.opacity).toEventually(beEqual(to: 1))
    expect(navigationView.swipe) != nil

    // when: the finger lets go
    navigationView.swipeGesture.follow(.ended, translation: -60, velocity: -1000, time: 10)

    // then: the page stays
    expect(navigationView.pages.last) === pageBelow
    expect(page.superview).toEventually(beNil())
    expect(pageBelowHost.unsafeLayer.animationKeys()).toEventually(beNil())
    expect(pageBelowHost.unsafeLayer.position.x) == home
  }

  func test_swipe_poppingPage_leftOfPlace() throws {
    // given: a page popped while it slid in from the left, still left of its place
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let pageBelow = PlainPage()
    navigationView.push(pageBelow, animated: false, completion: nil)
    navigationView.push(PlainPage(), animated: false, completion: nil)
    navigationView.pop(animated: true, completion: nil)
    let pageBelowHost = try hostView(of: pageBelow)
    try freeze(navigationView, at: 0.03, into: pageBelowHost.unsafeLayer)
    navigationView.pop(animated: true, completion: nil)
    CATransaction.flush()
    let home = navigationView.bounds.midX
    expect(PageTransition.shownPosition(of: pageBelowHost.unsafeLayer).x < home) == true

    // when: a finger grabs it, and drags it to the left
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 240), on: navigationView)) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: -100, y: 0))) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: -100, time: 10)
    expect(navigationView.swipe?.slot.page) === pageBelow
    let caughtX = pageBelowHost.unsafeLayer.position.x
    navigationView.swipeGesture.follow(.changed, translation: -40, velocity: -100, time: 10)

    // then: it stays where it was caught, also as the time moves on, since it doesn't slide in anymore
    navigationView.unsafeLayer.timeOffset += 0.05
    navigationView.swipe?.step()
    expect(pageBelowHost.unsafeLayer.position.x) == caughtX

    // when: the finger flicks it to the left, and lets go
    navigationView.swipeGesture.follow(.ended, translation: -40, velocity: -1000, time: 10)
    unfreeze(navigationView)

    // then: it comes back, without going back
    expect(backCount) == 0
    expect(navigationView.pages.last) === pageBelow
    expect(pageBelowHost.unsafeLayer.animationKeys()).toEventually(beNil())
    expect(pageBelowHost.unsafeLayer.position.x) == home
  }

  func test_swipe_twoPops() throws {
    // given: two pages that slide out after two pops from code, the one popped last under the other one
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let pageBelow = PlainPage()
    navigationView.push(pageBelow, animated: false, completion: nil)
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    var popCount = 0
    navigationView.pop(animated: true, completion: { popCount += 1 })
    navigationView.pop(animated: true, completion: { popCount += 1 })
    let pageBelowHost = try hostView(of: pageBelow)
    let pageHost = try hostView(of: page)

    // when: the pages' time is frozen once the page popped last shows in the view, left of the other page
    try freeze(navigationView, at: 0.1, into: pageHost.unsafeLayer)
    let pageBelowX = PageTransition.shownPosition(of: pageBelowHost.unsafeLayer).x - pageBelowHost.bounds.width / 2
    let pageX = PageTransition.shownPosition(of: pageHost.unsafeLayer).x - pageHost.bounds.width / 2
    expect(pageBelowX > 10) == true
    expect(pageBelowX + 10 < pageX) == true
    expect(pageX < 290) == true

    // then: the page popped first can't be dragged, and the root page under it can't swipe back
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 290, y: 240), on: navigationView)) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == false
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: -100, y: 0))) == false

    // then: the page popped last can be dragged either way
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: (pageBelowX + pageX) / 2, y: 240), on: navigationView)) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: -100, y: 0))) == true

    // when: the finger pulls it back
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: -100, time: 10)
    expect(navigationView.swipe?.slot.page) === pageBelow
    navigationView.swipeGesture.follow(.changed, translation: -300, velocity: -100, time: 10)
    navigationView.swipeGesture.follow(.ended, translation: -300, velocity: -1000, time: 10)
    unfreeze(navigationView)

    // then: it comes back without going back, under the other page that goes on out
    expect(backCount) == 0
    expect(navigationView.pages.last) === pageBelow
    expect(try navigationView.subviews.firstIndex(of: pageBelowHost).unwrap() < navigationView.subviews.firstIndex(of: pageHost).unwrap()) == true
    expect(popCount).toEventually(beEqual(to: 2))
    expect(page.superview).toEventually(beNil())
    expect(pageBelowHost.unsafeLayer.animationKeys()).toEventually(beNil())
    expect(pageBelowHost.frame) == navigationView.bounds
  }

  func test_swipe_keepsContentAnimations() throws {
    // given: a page that slides in, with a spinning view in it and a move of its host of its own
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    let spinner = BaseView(frame: CGRect(x: 100, y: 100, width: 40, height: 40))
    page.addSubview(spinner)
    var isEnded = false
    navigationView.push(page, animated: true, completion: { isEnded = true })
    let pageHost = try hostView(of: page)
    let spin = CABasicAnimation(keyPath: "transform.rotation.z")
    spin.toValue = CGFloat.pi * 2
    spin.duration = 100
    spinner.unsafeLayer.add(spin, forKey: "spin")
    let move = CABasicAnimation(keyPath: "position")
    move.fromValue = CGPoint(x: 0, y: 10)
    move.toValue = CGPoint.zero
    move.isAdditive = true
    move.duration = 100
    pageHost.unsafeLayer.add(move, forKey: "move")
    CATransaction.flush()
    let spinBeginTime = try spinner.unsafeLayer.animation(forKey: "spin").unwrap().beginTime
    let moveBeginTime = try pageHost.unsafeLayer.animation(forKey: "move").unwrap().beginTime
    wait(timeout: 0.05)

    // when: a finger drags the page
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)
    navigationView.swipeGesture.follow(.changed, translation: 20, velocity: 100, time: 10)

    // then: the page's own animations go on as they were
    expect(navigationView.swipe) != nil
    expect(try spinner.unsafeLayer.animation(forKey: "spin").unwrap().beginTime) == spinBeginTime
    expect(try pageHost.unsafeLayer.animation(forKey: "move").unwrap().beginTime) == moveBeginTime

    // when: the finger lets go, and the page comes back
    navigationView.swipeGesture.follow(.ended, translation: 20, velocity: -1000, time: 10)
    expect(isEnded).toEventually(beEqual(to: true))

    // then: the page's own animations still go on as they were
    expect(try spinner.unsafeLayer.animation(forKey: "spin").unwrap().beginTime) == spinBeginTime
    expect(try pageHost.unsafeLayer.animation(forKey: "move").unwrap().beginTime) == moveBeginTime
  }

  // MARK: - Code

  func test_swipe_pushFromCode() throws {
    // given: a navigation view with a swipe that drags a pushed page
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 30, velocity: 0)

    // when: push another page from code
    let other = PlainPage()
    var isPushed = false
    navigationView.push(other, animated: true, completion: { isPushed = true })

    // then: the swipe ends, and the swiped page goes on out
    expect(navigationView.swipe) == nil
    expect(isPushed).toEventually(beEqual(to: true))
    expect(page.superview) == nil
    expect(other.superview) != nil
  }

  func test_swipe_popFromCode() throws {
    // given: a navigation view with two pushed pages, and a swipe that drags the top one
    let root = PlainPage()
    let (navigationView, window) = makeNavigationView(rootPage: root)
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let first = PlainPage()
    let second = PlainPage()
    navigationView.push(first, animated: false, completion: nil)
    navigationView.push(second, animated: false, completion: nil)
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 30, velocity: 0)

    // when: pop from code
    var isPopped = false
    navigationView.pop(animated: true, completion: { isPopped = true })

    // then: the swiped pop finishes, and so does the new one
    expect(navigationView.swipe) == nil
    expect(isPopped).toEventually(beEqual(to: true))
    expect(second.superview).toEventually(beNil())
    expect(first.superview) == nil
    expect(root.superview) != nil
  }

  func test_swipe_withoutSwipe() {
    // given: a navigation view without a swipe
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }

    // when: drag, end and cancel
    navigationView.dragSwipe(by: 10, velocity: 0)
    navigationView.endSwipe(by: 10, velocity: 0)
    navigationView.cancelSwipe()

    // then: nothing happens
    expect(navigationView.swipe) == nil
    expect(navigationView.subviews.count) == 2
  }

  func test_beginSwipe_whileSwiping() {
    // given: a navigation view with two pushed pages, and a swipe that drags the top one
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)
    navigationView.push(PlainPage(), animated: false, completion: nil)
    expect(beginSwipe(navigationView)) == true

    // when: a finger lands at the left edge again, moves to the right, and another swipe begins
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    let shouldBegin = navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))
    let isBegun = beginSwipe(navigationView)

    // then: neither begins
    expect(shouldBegin) == false
    expect(isBegun) == false
    expect(backCount) == 1
  }

  func test_swipe_catchPopFromCode_cancel_thenNavigate() throws {
    for next in ["push", "pop"] {
      // given: a navigation view with a bar and a pushed page, which a pop from code slides out
      let container = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
      let window = RouterTestWindow(view: container)
      defer { window.close() }
      weak var weakNavigationView: NavigationView?
      try autoreleasepool {
        let root = PlainPage()
        root.navigationBarContent.value.title = "Root"
        let bar = NavigationBar()
        let navigationView = NavigationView(rootPage: root, bar: bar)
        weakNavigationView = navigationView
        navigationView.frame = container.bounds
        container.addSubview(navigationView)
        navigationView.layoutIfNeeded()
        navigationView.updateViewAppearance(to: .viewDidAppear)
        var backCount = 0
        navigationView.onBack = { [weak navigationView] in
          backCount += 1
          navigationView?.pop(animated: true, completion: nil)
          return true
        }
        let page = PlainPage()
        page.navigationBarContent.value.title = "Page"
        navigationView.push(page, animated: false, completion: nil)
        let other = PlainPage()
        other.navigationBarContent.value.title = "Other"
        let rootRecorder = AppearanceRecorder(root)
        let pageRecorder = AppearanceRecorder(page)
        let otherRecorder = AppearanceRecorder(other)
        var completions: [String] = []
        navigationView.pop(animated: true, completion: { completions.append("pop") })
        let pageHost = try self.hostView(of: page)
        try self.freeze(navigationView, at: 0.05, into: pageHost.unsafeLayer)

        // when: a finger catches the page where it shows, and drags it
        expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 290, y: 240), on: navigationView), next) == true
        expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: -100, y: 0)), next) == true
        navigationView.swipeGesture.follow(.began, translation: 0, velocity: -100, time: 10)
        navigationView.swipeGesture.follow(.changed, translation: -30, velocity: -100, time: 10)

        // then: the swipe grabs the popped page, without asking to go back
        expect(navigationView.swipe?.slot.page, next) === page
        expect(navigationView.swipeDisplayLink, next) != nil
        expect(backCount, next) == 0

        // when: the system cancels the touch
        navigationView.swipeGesture.follow(.cancelled, translation: -30, velocity: 0, time: 10)

        // then: the same page comes back on top, and the swipe stops following
        expect(navigationView.swipe, next) == nil
        expect(navigationView.swipeDisplayLink, next) == nil
        expect(navigationView.pages.last, next) === page
        expect(pageRecorder.events, next) == [.viewWillDisappear, .viewWillAppear]

        // when: another push or pop from code starts before the page is back
        if next == "push" {
          navigationView.push(other, animated: true, completion: { completions.append("push") })
        } else {
          navigationView.pop(animated: true, completion: { completions.append("pop again") })
        }
        self.unfreeze(navigationView)

        // then: each operation completes once, and the stack, the pages in the view, the bar and the appearance agree
        let topPage = next == "push" ? other : root
        let expectedCompletions = next == "push" ? ["pop", "push"] : ["pop", "pop again"]
        expect(completions.sorted(), next).toEventually(beEqual(to: expectedCompletions))
        expect(try self.hostView(of: topPage).unsafeLayer.animationKeys(), next).toEventually(beNil())
        let pages = next == "push" ? [root, page, other] : [root]
        expect(navigationView.pages.map { ObjectIdentifier($0) }, next) == pages.map { ObjectIdentifier($0) }
        expect(navigationView.subviews.filter { $0 is PageHostView }, next) == [try self.hostView(of: topPage)]
        let itemsViews = bar.subviews.compactMap { $0 as? NavigationBarItemsView }
        expect(itemsViews.map(\.pageView), next) == [topPage]
        expect(itemsViews.allSatisfy { $0.onSwipeLayout == nil }, next) == true
        expect(navigationView.swipeDisplayLink, next) == nil
        expect(backCount, next) == 0
        if next == "push" {
          expect(rootRecorder.events, next) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
          expect(pageRecorder.events, next) == [.viewWillDisappear, .viewWillAppear, .viewWillDisappear, .viewDidDisappear]
          expect(otherRecorder.events, next) == [.viewWillAppear, .viewDidAppear]
        } else {
          expect(rootRecorder.events, next) == [.viewWillAppear, .viewWillDisappear, .viewWillAppear, .viewDidAppear]
          expect(pageRecorder.events, next) == [.viewWillDisappear, .viewWillAppear, .viewWillDisappear, .viewDidDisappear]
          expect(otherRecorder.events, next) == []
        }

        // then: no operation completes again
        self.wait(timeout: 0.3)
        expect(completions.sorted(), next) == expectedCompletions

        navigationView.removeFromSuperview()
      }

      // then: the navigation view goes away
      expect(weakNavigationView, next).toEventually(beNil())
    }
  }

  // MARK: - Sequences

  func test_sequence_swipeCancelTwice_thenFinish() {
    // given: a navigation view with a bar, with pages A and B
    let (navigationView, window) = makeNavigationView(rootPage: makePage("A"))
    defer { window.close() }
    let completions = CompletionLog()
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: completions.completion("pop \(backCount)"))
      return true
    }
    let a = navigationView.pages[0]
    let b = makePage("B")
    navigationView.push(b, animated: false, completion: nil)

    for count in 1 ... 2 {
      // when: swipe B back a little, and let go
      expect(beginSwipe(navigationView), "\(count)") == true
      navigationView.dragSwipe(by: 60, velocity: 0)
      navigationView.endSwipe(by: 60, velocity: 0)

      // then: the same B comes back on top right away, and returns to its place
      expect(navigationView.pages.last, "\(count)") === b
      expect(navigationView.swipe, "\(count)") == nil
      expectSettled(navigationView, pages: [a, b], completions: completions, expectedCompletions: (1 ... count).map { "pop \($0)" })
    }

    // when: swipe B back past the middle, and let go
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 250, velocity: 0)
    navigationView.endSwipe(by: 250, velocity: 0)

    // then: it settles at A, each swipe asked to go back once
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [ObjectIdentifier(a)]
    expectSettled(navigationView, pages: [a], completions: completions, expectedCompletions: ["pop 1", "pop 2", "pop 3"])
    expect(backCount) == 3
  }

  func test_sequence_catchPush_cancel_catchReturn_finish() throws {
    // given: a navigation view with a bar, at page A, which pushes B
    let (navigationView, window) = makeNavigationView(rootPage: makePage("A"))
    defer { window.close() }
    let completions = CompletionLog()
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: completions.completion("pop \(backCount)"))
      return true
    }
    let a = navigationView.pages[0]
    let b = makePage("B")
    navigationView.push(b, animated: true, completion: completions.completion("push B"))
    let bHost = try hostView(of: b)

    // when: a swipe catches the push, drags B in, and lets go
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: -240, velocity: 0)
    navigationView.endSwipe(by: -240, velocity: 0)

    // then: the same B is back on top, and returns to its place
    expect(navigationView.pages.last) === b
    expect(backCount) == 1
    try freeze(navigationView, at: 0.05, into: bHost.unsafeLayer)

    // when: another swipe catches B on its way back, and drags it out past the middle
    expect(navigationView.swipeTarget(at: CGPoint(x: 150, y: 300))?.kind) == .pushing
    expect(beginSwipe(navigationView)) == true

    // then: it asks to go back once more, and drags the same B
    expect(backCount) == 2
    expect(navigationView.swipe?.slot.page) === b
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [ObjectIdentifier(a)]
    navigationView.dragSwipe(by: 250, velocity: 0)
    navigationView.endSwipe(by: 250, velocity: 0)
    unfreeze(navigationView)

    // then: it settles at A
    expectSettled(navigationView, pages: [a], completions: completions, expectedCompletions: ["push B", "pop 1", "pop 2"])
    expect(b.superview) == nil
  }

  func test_sequence_swipe_resized_thenPush() throws {
    // given: a navigation view with a bar, at page A, which pushes B
    let (navigationView, window) = makeNavigationView(rootPage: makePage("A"))
    defer { window.close() }
    let completions = CompletionLog()
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: completions.completion("pop B"))
      return true
    }
    let a = navigationView.pages[0]
    let (b, c) = (makePage("B"), makePage("C"))
    navigationView.push(b, animated: true, completion: completions.completion("push B"))

    // when: a swipe catches the push and drags B, and the navigation view gets a new size and lays out
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: -100, velocity: 0)
    navigationView.frame.size = CGSize(width: 400, height: 600)
    navigationView.layoutIfNeeded()

    // then: the swipe finishes the pop, which hasn't ended yet
    expect(navigationView.swipe) == nil
    expect(navigationView.swipeDisplayLink) == nil
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [ObjectIdentifier(a)]
    expect(completions.names) == []

    // when: push C before the pop ends
    navigationView.push(c, animated: true, completion: completions.completion("push C"))

    // then: it settles at A, C, with C at the new size
    expectSettled(navigationView, pages: [a, c], completions: completions, expectedCompletions: ["push B", "pop B", "push C"])
    expect(try hostView(of: c).frame) == CGRect(x: 0, y: 0, width: 400, height: 600)
    expect(b.superview) == nil
  }

  func test_sequence_titlesChange_swipeCancel() {
    // given: a navigation view with a bar, with pages A and B, which pushes C
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(rootPage: makePage("A"), bar: bar)
    defer { window.close() }
    let completions = CompletionLog()
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: completions.completion("pop C"))
      return true
    }
    let a = navigationView.pages[0]
    let (b, c) = (makePage("B"), makePage("C"))
    navigationView.push(b, animated: false, completion: nil)
    navigationView.push(c, animated: true, completion: completions.completion("push C"))

    // when: B and C get new titles, and a swipe catches the push
    b.navigationTitle = "B2"
    c.navigationTitle = "C2"
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: -200, velocity: 0)

    // then: the bar shows both pages' latest titles as the swipe drags them
    expect(bar.itemsViews.map(\.pageView)) == [b, c]
    expect(bar.itemsViews.map(\.shownTexts)).toEventually(beEqual(to: [["A", "B2"], ["B2", "C2"]]))

    // when: let go before the middle, and B and C get new titles again
    navigationView.endSwipe(by: -200, velocity: 0)
    b.navigationTitle = "B3"
    c.navigationTitle = "C3"

    // then: it settles at A, B, C, with C's latest title, and B's in the back button
    expectSettled(navigationView, pages: [a, b, c], completions: completions, expectedCompletions: ["push C", "pop C"])
  }

  func test_sequence_router_swipeCancel_present_dismiss_push() throws {
    // given: a router in a window, whose navigation view has pages A and B
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(hostingView: hostingView, viewFactory: DefaultRouterViewFactory(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    let (a, b, c) = (makePage("A"), makePage("B"), makePage("C"))
    router.start(navigationView: a)
    let navigationView = try (router.navigationView as? NavigationView).unwrap()
    let completions = CompletionLog()
    expect(router.push(b, animated: false, completion: completions.completion("push B"))) == true
    hostingView.layoutIfNeeded()

    // when: a finger swipes B back a little from the edge
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 100, time: 10)
    navigationView.swipeGesture.follow(.changed, translation: 60, velocity: 0, time: 10)

    // then: the router pops B, and the swipe drags it
    expect(navigationView.swipe?.slot.page) === b
    expect(navigationView.pages.map { ObjectIdentifier($0) }) == [ObjectIdentifier(a)]

    // when: let go
    navigationView.swipeGesture.follow(.ended, translation: 60, velocity: 0, time: 10)

    // then: the router's pop is cancelled, and B comes back
    expect(navigationView.swipe) == nil
    expect(navigationView.pages.last) === b
    expectSettled(navigationView, pages: [a, b], completions: completions, expectedCompletions: ["push B"])

    // when: present a page, and dismiss it
    let presented = TestView()
    expect(router.present(presented)) == true
    expect(presented.viewAppearance.value).toEventually(beEqual(to: .viewDidAppear))
    expect(router.dismiss()) == true
    expect(presented.viewAppearance.value).toEventually(beEqual(to: .viewDidDisappear))
    expect(b.viewAppearance.value).toEventually(beEqual(to: .viewDidAppear))

    // when: push C
    expect(router.push(c, completion: completions.completion("push C"))) == true

    // then: it settles at A, B, C
    expectSettled(navigationView, pages: [a, b, c], completions: completions, expectedCompletions: ["push B", "push C"])
    expect(hostingView.routerSubviews) == [navigationView]
  }

  func test_sequence_repeated_thenReleased() {
    // given: a navigation view with a bar in a window
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    weak var weakNavigationView: NavigationView?
    weak var weakBar: NavigationBar?
    var weakPages: [WeakBox<View>] = []
    autoreleasepool {
      let a = self.makePage("A")
      let bar = NavigationBar()
      let navigationView = NavigationView(rootPage: a, bar: bar)
      weakNavigationView = navigationView
      weakBar = bar
      weakPages.append(WeakBox(a))
      navigationView.frame = container.bounds
      container.addSubview(navigationView)
      navigationView.layoutIfNeeded()
      navigationView.updateViewAppearance(to: .viewDidAppear)
      let completions = CompletionLog()
      var backCount = 0
      navigationView.onBack = { [weak navigationView] in
        backCount += 1
        navigationView?.pop(animated: true, completion: completions.completion("pop \(backCount)"))
        return true
      }

      var expectedCompletions: [String] = []
      for count in 1 ... 3 {
        // when: push a page, swipe it back and let go before the middle, then swipe it back past the middle
        let page = self.makePage("B\(count)")
        weakPages.append(WeakBox(page))
        navigationView.push(page, animated: true, completion: completions.completion("push \(count)"))
        expect(self.beginSwipe(navigationView), "\(count)") == true
        navigationView.dragSwipe(by: -240, velocity: 0)
        navigationView.endSwipe(by: -240, velocity: 0)
        expect(navigationView.pages.last, "\(count)") === page
        expect(self.beginSwipe(navigationView), "\(count)") == true
        navigationView.dragSwipe(by: 250, velocity: 0)
        navigationView.endSwipe(by: 250, velocity: 0)

        // then: it settles at A
        expectedCompletions += ["push \(count)", "pop \(2 * count - 1)", "pop \(2 * count)"]
        expectSettled(navigationView, pages: [a], completions: completions, expectedCompletions: expectedCompletions)
      }

      // when: the navigation view is taken away
      navigationView.removeFromSuperview()
    }

    // then: it goes away with its bar and all the pages
    expect(weakNavigationView).toEventually(beNil())
    expect(weakBar) == nil
    expect(weakPages.map { $0.object == nil }) == [true, true, true, true]
  }

  // MARK: - Recognizer

  func test_followSwipe() throws {
    // given: a navigation view with a swipe that drags a pushed page
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let pageHost = try hostView(of: page)

    // when: a finger lands at the left edge, and the recognizer begins
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 0, time: 10)

    // then: the swipe starts
    expect(navigationView.swipe) != nil

    // when: the finger moves
    navigationView.swipeGesture.follow(.changed, translation: 60, velocity: 100, time: 10)

    // then: the page follows the finger
    expect(pageHost.frame.minX) == 60

    // when: the finger lifts right away, flicking to the right
    navigationView.swipeGesture.follow(.ended, translation: 60, velocity: 600, time: 10.05)

    // then: the pop finishes
    expect(navigationView.swipe) == nil
    expect(try slideOffsets(of: pageHost).last?.x) == -240
  }

  func test_followSwipe_flickWithoutMove() throws {
    // given: a navigation view with a pushed page, and a swipe that ended a while ago
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 0, time: 10)

    // when: a fast flick that lifts right after the recognizer begins, without a move in between
    navigationView.swipeGesture.follow(.ended, translation: 20, velocity: 1500, time: 10.016)

    // then: the flick finishes the pop
    expect(navigationView.swipe) == nil
    expect(try slideOffsets(of: hostView(of: page)).last?.x) == -280
  }

  func test_beginSwipe_pushedWhilePopping() throws {
    // given: a navigation view with a pushed page, whose root page pushes another page as it starts to appear
    let root = PlainPage()
    let (navigationView, window) = makeNavigationView(rootPage: root)
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)
    let redirectPage = PlainPage()
    var didRedirect = false
    let observation = root.viewAppearance.observe { [weak navigationView] appearance in
      if appearance == .viewWillAppear, !didRedirect {
        didRedirect = true
        navigationView?.push(redirectPage, animated: false, completion: nil)
      }
    }
    defer { observation.cancel() }

    // when: begin a swipe
    let didBegin = beginSwipe(navigationView)

    // then: the swipe doesn't start, and the page that the root page pushed stays where it is
    expect(didBegin) == false
    expect(navigationView.swipe) == nil
    expect(try hostView(of: redirectPage).frame.minX) == 0
  }

  func test_swipe_resized() throws {
    // given: a navigation view with a swipe that drags a pushed page
    let root = PlainPage()
    let (navigationView, window) = makeNavigationView(rootPage: root)
    defer { window.close() }
    var completions: [String] = []
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: { completions.append("pop") })
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 50, velocity: 0)
    let width = navigationView.bounds.width

    // when: the navigation view gets wider and taller
    navigationView.frame.size = CGSize(width: width + 100, height: navigationView.bounds.height + 200)
    navigationView.layoutIfNeeded()

    // then: the swipe finishes the pop from where the parts were on the old size, and they move with the new layout
    expect(navigationView.swipe) == nil
    expect(try slideOffsets(of: hostView(of: page)).last) == CGPoint(x: 50 - width, y: 0)
    expect(try slideOffsets(of: hostView(of: root)).last?.y) == 0
    expect(completions).toEventually(beEqual(to: ["pop"]))

    // when: lay out again at the same size
    navigationView.layoutIfNeeded()

    // then: nothing changes
    expect(navigationView.swipe) == nil
  }

  func test_swipeDisplayLink() {
    for letGo in ["end", "cancel", "push"] {
      // given: a navigation view with a pushed page
      let (navigationView, window) = makeNavigationView()
      defer { window.close() }
      navigationView.onBack = { [weak navigationView] in
        navigationView?.pop(animated: true, completion: nil)
        return true
      }
      navigationView.push(PlainPage(), animated: false, completion: nil)
      expect(navigationView.swipeDisplayLink) == nil

      // when: begin a swipe, and drag it
      expect(beginSwipe(navigationView)) == true
      navigationView.dragSwipe(by: 60, velocity: 0)

      // then: a display link runs, and asks for the frame rate of ComposeUI's animations
      let displayLink = navigationView.swipeDisplayLink
      expect(displayLink?.isPaused) == false
      if #available(iOS 15.0, *) {
        expect(displayLink?.preferredFrameRateRange) == Animations.preferredFrameRateRange
      }

      // when: the finger lets go, the system cancels the swipe, or a push from code finishes it
      switch letGo {
      case "end":
        navigationView.endSwipe(by: 60, velocity: 0)
      case "cancel":
        navigationView.cancelSwipe()
      default:
        navigationView.push(PlainPage(), animated: true, completion: nil)
      }

      // then: the display link stops
      expect(navigationView.swipe) == nil
      expect(navigationView.swipeDisplayLink) == nil
      let stoppedTime = displayLink?.timestamp
      wait(timeout: 0.1)
      expect(displayLink?.timestamp) == stoppedTime
    }
  }

  func test_swipe_layout() throws {
    // given: a navigation view with a swipe that drags a pushed page
    let root = PlainPage()
    let (navigationView, window) = makeNavigationView(rootPage: root)
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 120, velocity: 0)

    // when: the navigation view lays out again at the same size
    navigationView.setNeedsLayout()
    navigationView.layoutIfNeeded()

    // then: the swipe goes on, and the pages stay where the finger has them
    expect(navigationView.swipe) != nil
    expect(try hostView(of: page).frame.minX) == 120
    expect(try hostView(of: root).frame.minX) == -60
  }

  func test_swipeDisplayLink_navigationViewGone() {
    // given: a navigation view whose swipe drags a pushed page
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    weak var weakNavigationView: NavigationView?
    weak var weakPageHostView: View?
    var displayLink: CADisplayLink?
    autoreleasepool {
      let navigationView = NavigationView(rootPage: PlainPage(), bar: NavigationBar())
      navigationView.frame = container.bounds
      container.addSubview(navigationView)
      navigationView.layoutIfNeeded()
      navigationView.updateViewAppearance(to: .viewDidAppear)
      navigationView.onBack = { [weak navigationView] in
        navigationView?.pop(animated: true, completion: nil)
        return true
      }
      let page = PlainPage()
      navigationView.push(page, animated: false, completion: nil)
      expect(beginSwipe(navigationView)) == true
      navigationView.dragSwipe(by: 60, velocity: 0)
      displayLink = navigationView.swipeDisplayLink
      weakPageHostView = page.superview?.superview

      // when: the navigation view goes away while the swipe holds the page
      navigationView.removeFromSuperview()
      weakNavigationView = navigationView
    }

    // then: the navigation view and the page go away, and the display link stops
    expect(weakNavigationView).toEventually(beNil())
    expect(weakPageHostView).toEventually(beNil())
    wait(timeout: 0.05)
    let stoppedTime = displayLink?.timestamp
    wait(timeout: 0.1)
    expect(displayLink?.timestamp) == stoppedTime
  }

  func test_swipe_barLayout() throws {
    // given: a navigation view whose swipe drags a pushed page halfway out
    let root = PlainPage()
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(rootPage: root, bar: bar)
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 150, velocity: 0)
    let rootTitle = try title(of: root, in: bar)

    // when: the root page changes its title while the finger is down, and the bar lays out
    root.navigationTitle = "A long title for the root page"
    bar.layoutIfNeeded()

    // then: the title stays where the swipe has it, in the new layout
    let draggedX = rootTitle.unsafeLayer.position.x
    navigationView.dragSwipe(by: 150, velocity: 0)
    expect(rootTitle.unsafeLayer.position.x) == draggedX

    // when: the finger lets go, and the pop finishes
    navigationView.endSwipe(by: 300, velocity: 0)

    // then: the title slides to where the bar lays it out with the new title
    let homeX = rootTitle.unsafeLayer.position.x
    try rootTitle.superview.unwrap().setNeedsLayout()
    bar.layoutIfNeeded()
    expect(rootTitle.unsafeLayer.position.x) == homeX
  }

  func test_swipe_end_barLayout() {
    let ends: [(String, (NavigationView) -> Void)] = [
      ("finish", { $0.endSwipe(by: 300, velocity: 0) }),
      ("cancel", { $0.cancelSwipe() }),
      ("push from code", { $0.push(PlainPage(), animated: true, completion: nil) }),
      ("resize", { navigationView in
        navigationView.frame.size.width = 320
        navigationView.layoutIfNeeded()
      }),
    ]
    for (name, end) in ends {
      // given: a navigation view whose swipe drags a pushed page, with the bar's items caught
      let bar = NavigationBar()
      let (navigationView, window) = makeNavigationView(bar: bar)
      defer { window.close() }
      navigationView.onBack = { [weak navigationView] in
        navigationView?.pop(animated: true, completion: nil)
        return true
      }
      navigationView.push(PlainPage(), animated: false, completion: nil)
      expect(beginSwipe(navigationView)) == true
      navigationView.dragSwipe(by: 60, velocity: 0)
      let itemsViews = bar.subviews.compactMap { $0 as? NavigationBarItemsView }
      expect(itemsViews.count) == 2
      expect(itemsViews.allSatisfy { $0.onSwipeLayout != nil }) == true

      // when: the swipe ends
      end(navigationView)

      // then: the bar's items no longer tell the swipe where they are
      expect(navigationView.swipe, name) == nil
      expect(itemsViews.allSatisfy { $0.onSwipeLayout == nil }, name) == true
    }
  }

  func test_beginSwipe_titleSetAsPageAppears() throws {
    // given: a navigation view with a pushed page, whose root page sets its title as it starts to appear
    let root = PlainPage()
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(rootPage: root, bar: bar)
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)
    let observation = root.viewAppearance.observe { appearance in
      if appearance == .viewWillAppear {
        root.navigationTitle = "A long title for the root page"
      }
    }
    defer { observation.cancel() }

    // when: swipe the page all the way out
    expect(beginSwipe(navigationView)) == true
    navigationView.dragSwipe(by: 300, velocity: 0)
    let rootTitle = try title(of: root, in: bar)
    let draggedFrame = rootTitle.frame

    // then: the root page's title is where the bar lays it out with the new title
    navigationView.endSwipe(by: 300, velocity: 0)
    bar.layoutIfNeeded()
    expect(draggedFrame) == rootTitle.frame
  }

  func test_followSwipe_began_refused() {
    // given: a navigation view with a pushed page, whose router refuses to go back
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = {
      backCount += 1
      return false
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)

    // when: a finger lands at the left edge, and the recognizer begins
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 0, time: 10)

    // then: it asked to go back once, no swipe starts, and the recognizer stays on for the next touch
    expect(backCount) == 1
    expect(navigationView.swipe) == nil
    expect(navigationView.swipeGesture.recognizer.isEnabled) == true
  }

  func test_shouldBeginSwipe_withoutOnBack() {
    // given: a navigation view with a pushed page, without a router or another block to go back
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.push(PlainPage(), animated: false, completion: nil)

    // when: a finger lands at the left edge
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true

    // then: a swipe doesn't begin, so the recognizers that wait for it get the drag
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == false

    // when: set a block to go back
    navigationView.onBack = { true }

    // then: a swipe begins
    expect(navigationView.swipeGesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == true
  }

  func test_followSwipe_began_rightAfterRouterPush() throws {
    // given: a router on a navigation view that just pushed a page, which still slides in
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let router = Router(hostingView: container, viewFactory: DefaultRouterViewFactory(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    router.start(navigationView: PlainPage())
    container.layoutIfNeeded()
    let navigationView = try (router.navigationView as? NavigationView).unwrap()
    let page = PlainPage()
    router.push(page, animated: true)

    // when: a finger lands, and the recognizer begins right away
    expect(navigationView.swipeGesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: navigationView)) == true
    navigationView.swipeGesture.follow(.began, translation: 0, velocity: 0, time: 10)

    // then: the router goes back, and the swipe catches the page where it shows
    expect(navigationView.swipe?.slot.page === page) == true
  }

  func test_followSwipe_cancelled() throws {
    for state in [UIGestureRecognizer.State.cancelled, .failed] {
      // given: a navigation view with a swipe that drags a pushed page past the middle
      let (navigationView, window) = makeNavigationView()
      defer { window.close() }
      navigationView.onBack = { [weak navigationView] in
        navigationView?.pop(animated: true, completion: nil)
        return true
      }
      let page = PlainPage()
      navigationView.push(page, animated: false, completion: nil)
      expect(beginSwipe(navigationView)) == true
      navigationView.swipeGesture.follow(.changed, translation: 250, velocity: 0, time: 10)

      // when: the recognizer is cancelled
      navigationView.swipeGesture.follow(state, translation: 250, velocity: 0, time: 10)

      // then: the page comes back
      expect(navigationView.swipe) == nil
      expect(try slideOffsets(of: hostView(of: page))) == [CGPoint(x: 250, y: 0)]
    }
  }

  // MARK: - Helpers

  /// Makes a visible navigation view with a bar, in a window.
  ///
  /// - Parameters:
  ///   - rootPage: The first page, or `nil` to use a new `PlainPage`.
  ///   - bar: The bar, or `nil` to use a new `NavigationBar`.
  /// - Returns: The navigation view, and its window, which must be closed.
  private func makeNavigationView(rootPage: PlainPage? = nil, bar: NavigationBar? = nil) -> (navigationView: NavigationView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    let window = RouterTestWindow(view: container)
    let navigationView = NavigationView(rootPage: rootPage ?? PlainPage(), bar: bar ?? NavigationBar())
    navigationView.frame = CGRect(x: 0, y: 0, width: 300, height: 480)
    container.addSubview(navigationView)
    navigationView.layoutIfNeeded()
    navigationView.updateViewAppearance(to: .viewDidAppear)
    return (navigationView, window)
  }

  /// Makes a page with a title.
  ///
  /// - Parameter title: The title.
  /// - Returns: The page.
  private func makePage(_ title: String) -> PlainPage {
    let page = PlainPage()
    page.navigationTitle = title
    return page
  }

  /// Freezes a navigation view's time at a moment into a layer's transition, so the pages show there however busy the
  /// run loop is.
  ///
  /// - Parameters:
  ///   - navigationView: The navigation view.
  ///   - time: The time into the transition.
  ///   - layer: The layer that the transition moves.
  private func freeze(_ navigationView: NavigationView, at time: CFTimeInterval, into layer: CALayer) throws {
    CATransaction.flush()
    let slide = try layer.animation(forKey: layer.animationKeys().unwrap().first.unwrap()).unwrap()
    navigationView.unsafeLayer.speed = 0
    navigationView.unsafeLayer.timeOffset = slide.beginTime + time
    CATransaction.flush()
  }

  /// Lets a navigation view's time go on again from where it was frozen.
  ///
  /// - Parameter navigationView: The navigation view.
  private func unfreeze(_ navigationView: NavigationView) {
    let layer = navigationView.unsafeLayer
    let frozenTime = layer.convertTime(CACurrentMediaTime(), from: nil)
    layer.speed = 1
    layer.timeOffset = 0
    layer.beginTime = 0
    layer.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - frozenTime
  }

  /// Begins a swipe with a touch near the left edge, which acts on the top page, or the page that slides in.
  ///
  /// - Parameter navigationView: The navigation view.
  /// - Returns: Whether the swipe begins.
  private func beginSwipe(_ navigationView: NavigationView) -> Bool {
    guard let target = navigationView.swipeTarget(at: CGPoint(x: 5, y: 300)) else {
      return false
    }
    return navigationView.beginSwipe(target)
  }

  /// The host view of a page.
  ///
  /// - Parameter page: The page.
  /// - Returns: The host view.
  private func hostView(of page: View) throws -> View {
    try page.superview.unwrap().superview.unwrap()
  }

  /// The title of a page's items in a bar.
  ///
  /// - Parameters:
  ///   - page: The page.
  ///   - bar: The bar.
  /// - Returns: The title.
  private func title(of page: View, in bar: NavigationBar) throws -> View {
    let itemsView = try bar.subviews.lazy.compactMap { $0 as? NavigationBarItemsView }.first { $0.pageView === page }.unwrap()
    // the items add the leading buttons, the trailing buttons, and then the title
    return itemsView.subviews[2]
  }

  /// The titles and the buttons of a bar's items, which move on their own in a transition.
  ///
  /// - Parameter bar: The bar.
  /// - Returns: The parts.
  private func barParts(of bar: NavigationBar) throws -> [View] {
    let itemsViews = bar.subviews.compactMap { $0 as? NavigationBarItemsView }
    expect(itemsViews.count) == 2
    return itemsViews.flatMap(\.subviews)
  }

  /// Returns whether a view is the bar or in it.
  ///
  /// - Parameters:
  ///   - view: The view.
  ///   - bar: The bar.
  /// - Returns: Whether the view is in the bar.
  private func isInBar(_ view: View?, _ bar: NavigationBar) -> Bool {
    view.map { $0 === bar || $0.isDescendant(of: bar) } ?? false
  }

  /// The horizontal position that a view's layer shows now, with its animations.
  ///
  /// - Parameter view: The view.
  /// - Returns: The position.
  private func shownX(of view: View) throws -> CGFloat {
    let layer = view.unsafeLayer
    return try (layer.shownValue(forKeyPath: "position", at: layer.convertTime(CACurrentMediaTime(), from: nil)) as? CGPoint).unwrap().x
  }

  /// The offsets that a view's slides start from, in the order that they began.
  ///
  /// - Parameter view: The view.
  /// - Returns: The offsets.
  private func slideOffsets(of view: View) throws -> [CGPoint] {
    try view.unsafeLayer.animationKeys().unwrap().compactMap { view.unsafeLayer.animation(forKey: $0) as? CASpringAnimation }.map { try ($0.fromValue as? CGPoint).unwrap() }
  }
}

#endif
