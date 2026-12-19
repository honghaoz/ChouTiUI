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
    expect(navigationView.canSwipe(from: CGPoint(x: 0, y: 300))) == true
    expect(navigationView.canSwipe(from: CGPoint(x: 20, y: 300))) == true
    expect(navigationView.canSwipe(from: CGPoint(x: 21, y: 300))) == false
    expect(navigationView.canSwipe(from: CGPoint(x: 10, y: 10))) == false
    expect(navigationView.canSwipe(from: CGPoint(x: -1, y: 300))) == false
    expect(navigationView.swipeRecognizer.isEnabled) == true
    expect(navigationView.gestureRecognizers?.contains(navigationView.swipeRecognizer)) == true
    expect(navigationView.swipeRecognizer.maximumNumberOfTouches) == 1

    // when: turn the swipe off
    navigationView.swipeBack = .off

    // then: no swipe starts
    expect(navigationView.canSwipe(from: CGPoint(x: 0, y: 300))) == false
    expect(navigationView.swipeRecognizer.isEnabled) == false

    // when: turn it on again
    navigationView.swipeBack = .edge

    // then: it starts again
    expect(navigationView.canSwipe(from: CGPoint(x: 0, y: 300))) == true
    expect(navigationView.swipeRecognizer.isEnabled) == true
  }

  func test_init_swipeOff() {
    // given: a navigation view whose swipe is off
    let navigationView = NavigationView(rootPage: PlainPage(), swipeBack: .off)

    // then: its recognizer is off
    expect(navigationView.swipeBack) == .off
    expect(navigationView.swipeRecognizer.isEnabled) == false
  }

  func test_shouldBegin_withoutMove() throws {
    // given: a navigation view with a pushed page
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    var backCount = 0
    navigationView.onBack = {
      backCount += 1
      return true
    }
    navigationView.push(PlainPage(), animated: false, completion: nil)

    // when: the recognizer asks to begin before the finger moves to the right
    let recognizer = navigationView.swipeRecognizer
    let shouldBegin = try recognizer.delegate.unwrap().gestureRecognizerShouldBegin?(recognizer)

    // then: it doesn't begin, and doesn't go back
    expect(shouldBegin) == false
    expect(backCount) == 0
  }

  func test_shouldBeRequiredToFail() throws {
    // given: a navigation view with a page that has a scroll view, and a scroll view outside the navigation view
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    let page = PlainPage()
    let scrollView = UIScrollView()
    page.addSubview(scrollView)
    navigationView.push(page, animated: false, completion: nil)
    let outsideScrollView = UIScrollView()
    let pan = UIPanGestureRecognizer()
    page.addGestureRecognizer(pan)
    let tap = UITapGestureRecognizer()
    scrollView.addGestureRecognizer(tap)
    let recognizer = navigationView.swipeRecognizer
    let delegate = try recognizer.delegate.unwrap()

    // then: only the pan of a scroll view in the pages, or around the navigation view, waits for the swipe
    expect(delegate.gestureRecognizer?(recognizer, shouldBeRequiredToFailBy: scrollView.panGestureRecognizer)) == true
    expect(delegate.gestureRecognizer?(recognizer, shouldBeRequiredToFailBy: outsideScrollView.panGestureRecognizer)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldBeRequiredToFailBy: pan)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldBeRequiredToFailBy: tap)) == false
  }

  func test_shouldBeRequiredToFail_around() throws {
    // given: a navigation view in a scroll view, in a page of another navigation view
    let (outerView, window) = makeNavigationView()
    defer { window.close() }
    let page = PlainPage()
    let scrollView = UIScrollView()
    page.addSubview(scrollView)
    let innerView = NavigationView(rootPage: PlainPage())
    scrollView.addSubview(innerView)
    outerView.push(page, animated: false, completion: nil)
    let innerRecognizer = innerView.swipeRecognizer
    let innerDelegate = try innerRecognizer.delegate.unwrap()
    let outerRecognizer = outerView.swipeRecognizer
    let outerDelegate = try outerRecognizer.delegate.unwrap()

    // then: the scroll view around the inner navigation view and the outer swipe wait for the inner swipe
    expect(innerDelegate.gestureRecognizer?(innerRecognizer, shouldBeRequiredToFailBy: scrollView.panGestureRecognizer)) == true
    expect(innerDelegate.gestureRecognizer?(innerRecognizer, shouldBeRequiredToFailBy: outerRecognizer)) == true

    // then: the inner swipe doesn't wait for the outer one
    expect(outerDelegate.gestureRecognizer?(outerRecognizer, shouldBeRequiredToFailBy: innerRecognizer)) == false
    expect(outerDelegate.gestureRecognizer?(outerRecognizer, shouldBeRequiredToFailBy: outerRecognizer)) == false
  }

  func test_shouldRequireFailure_full() throws {
    // given: a full swipe navigation view, with a page that has a drag, a tap, a scroll view with another drag, and a
    // navigation view of its own, and a drag outside the navigation view
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full
    let page = PlainPage()
    let pan = UIPanGestureRecognizer()
    page.addGestureRecognizer(pan)
    let tap = UITapGestureRecognizer()
    page.addGestureRecognizer(tap)
    let scrollView = UIScrollView()
    let scrollViewPan = UIPanGestureRecognizer()
    scrollView.addGestureRecognizer(scrollViewPan)
    page.addSubview(scrollView)
    let innerNavigationView = NavigationView(rootPage: PlainPage())
    page.addSubview(innerNavigationView)
    navigationView.push(page, animated: false, completion: nil)
    let outsidePan = UIPanGestureRecognizer()
    let outsideView = View()
    outsideView.addGestureRecognizer(outsidePan)
    let recognizer = navigationView.swipeRecognizer
    let delegate = try recognizer.delegate.unwrap()

    // then: the swipe waits for the drags in the pages, but not for the scroll view's own drag, which waits for the
    // swipe instead, nor for a tap or a drag outside
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: pan)) == true
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: scrollViewPan)) == true
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: innerNavigationView.swipeRecognizer)) == true
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: scrollView.panGestureRecognizer)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: tap)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: outsidePan)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: recognizer)) == false

    // when: the navigation view swipes from the edge
    navigationView.swipeBack = .edge

    // then: the swipe doesn't wait for the drags in the pages
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: pan)) == false
  }

  func test_canSwipe_full() {
    // given: a navigation view with a bar, whose swipe starts anywhere
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full

    // then: a swipe starts anywhere on the pages, but not on the bar or outside
    expect(navigationView.canSwipe(from: CGPoint(x: 0, y: 300))) == true
    expect(navigationView.canSwipe(from: CGPoint(x: 250, y: 300))) == true
    expect(navigationView.canSwipe(from: CGPoint(x: 250, y: 10))) == false
    expect(navigationView.canSwipe(from: CGPoint(x: 301, y: 300))) == false
    expect(navigationView.swipeRecognizer.isEnabled) == true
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

    // when: the finger moves to the left, or more down than to the right
    let left = navigationView.shouldBeginSwipe(velocity: CGPoint(x: -100, y: 0))
    let down = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 100))

    // then: no swipe starts
    expect(left) == false
    expect(down) == false
    expect(backCount) == 0

    // when: the finger moves to the right
    let right = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 99))

    // then: the recognizer can begin, and nothing goes back until it begins
    expect(right) == true
    expect(backCount) == 0
    expect(navigationView.swipe) == nil
  }

  func test_shouldBeginSwipe_full_nestedScrollViews() {
    // given: a full swipe navigation view, with a pushed page whose vertical list is scrolled down and holds a
    // sideways row scrolled to the right
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    let list = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    list.contentSize = CGSize(width: 300, height: 2000)
    list.contentOffset = CGPoint(x: 0, y: 500)
    let row = UIScrollView(frame: CGRect(x: 0, y: 700, width: 300, height: 80))
    row.contentSize = CGSize(width: 900, height: 80)
    row.contentOffset = CGPoint(x: 50, y: 0)
    let tile = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 80))
    row.addSubview(tile)
    list.addSubview(row)
    page.addSubview(list)
    navigationView.push(page, animated: false, completion: nil)

    // when: a touch on the row moves to the right
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: tile)) == true
    let whileScrolled = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))

    // then: the row scrolls back, although the list is at its left end
    expect(whileScrolled) == false
    expect(backCount) == 0

    // when: the row is at its left end
    row.contentOffset = .zero
    let atLeftEnd = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer can begin, although the list is scrolled down
    expect(atLeftEnd) == true
  }

  func test_receiveSwipeTouch_full_control() {
    // given: a full swipe navigation view, with a pushed page that has a slider, a switch, a segmented control, a
    // button, and a label in a tappable control
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full
    let page = PlainPage()
    let slider = UISlider()
    let toggle = UISwitch()
    let segmentedControl = UISegmentedControl(items: ["A", "B"])
    let button = UIButton()
    let segment = View()
    segmentedControl.addSubview(segment)
    let card = UIControl()
    let label = UILabel()
    card.addSubview(label)
    let disabledSlider = UISlider()
    disabledSlider.isEnabled = false
    for view in [slider, toggle, segmentedControl, button, card, disabledSlider] {
      page.addSubview(view)
    }
    navigationView.push(page, animated: false, completion: nil)

    // then: a touch on a control that the finger drags stays with it, and a touch on a button or in a tappable
    // control can start a swipe
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: slider)) == false
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: toggle)) == false
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: segmentedControl)) == false
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: segment)) == false
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: button)) == true
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: label)) == true

    // then: a touch on a disabled control can start a swipe, since the control doesn't move
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: disabledSlider)) == true

    // when: the navigation view swipes from the edge
    navigationView.swipeBack = .edge

    // then: a touch on the slider at the edge can start a swipe
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 5, y: 240), on: slider)) == true
  }

  func test_receiveSwipeTouch_full_textBeingEdited() {
    // given: a full swipe navigation view, with a pushed page that has a text field and a text view
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full
    let page = PlainPage()
    let textField = UITextField(frame: CGRect(x: 20, y: 100, width: 200, height: 40))
    let textFieldContent = View()
    textField.addSubview(textFieldContent)
    let textView = UITextView(frame: CGRect(x: 20, y: 200, width: 200, height: 100))
    page.addSubview(textField)
    page.addSubview(textView)
    navigationView.push(page, animated: false, completion: nil)

    // then: a touch on text that isn't being edited can start a swipe
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 120), on: textField)) == true
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 250), on: textView)) == true

    // when: the text field is being edited
    expect(textField.becomeFirstResponder()) == true

    // then: a touch on it stays with it
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 120), on: textField)) == false
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 120), on: textFieldContent)) == false
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 250), on: textView)) == true

    // when: the text view is being edited
    expect(textView.becomeFirstResponder()) == true

    // then: a touch on it stays with it
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 250), on: textView)) == false
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 120), on: textField)) == true
    textView.resignFirstResponder()
  }

  func test_receiveSwipeTouch_refused() {
    // given: a full swipe navigation view, with a pushed page that has a sideways scroll view scrolled to the right,
    // and a touch on the scroll view
    let bar = NavigationBar()
    let (navigationView, window) = makeNavigationView(bar: bar)
    defer { window.close() }
    navigationView.swipeBack = .full
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    let scrollView = UIScrollView(frame: CGRect(x: 0, y: 200, width: 300, height: 80))
    scrollView.contentSize = CGSize(width: 900, height: 80)
    scrollView.contentOffset = CGPoint(x: 50, y: 0)
    let tile = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 80))
    scrollView.addSubview(tile)
    page.addSubview(scrollView)
    navigationView.push(page, animated: false, completion: nil)
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: tile)) == true

    // when: a second touch lands on the bar, then the first one moves to the right
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 20), on: bar)) == false
    let began = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))

    // then: the scroll view under the first touch still scrolls instead
    expect(began) == false
    expect(backCount) == 0
  }

  func test_shouldBeginSwipe_full_scrollView() {
    // given: a full swipe navigation view, with a pushed page that has a sideways scroll view scrolled to the right
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full
    var backCount = 0
    navigationView.onBack = { [weak navigationView] in
      backCount += 1
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    let scrollView = UIScrollView(frame: CGRect(x: 0, y: 200, width: 300, height: 80))
    scrollView.contentSize = CGSize(width: 900, height: 80)
    scrollView.contentOffset = CGPoint(x: 50, y: 0)
    let tile = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 80))
    scrollView.addSubview(tile)
    page.addSubview(scrollView)
    navigationView.push(page, animated: false, completion: nil)

    // when: a touch on the scroll view moves to the right
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: tile)) == true
    let whileScrolled = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))

    // then: the scroll view scrolls instead
    expect(whileScrolled) == false
    expect(backCount) == 0

    // when: the scroll view doesn't scroll
    scrollView.isScrollEnabled = false
    let whileNotScrollable = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer can begin
    expect(whileNotScrollable) == true
  }

  func test_shouldBeginSwipe_full_scrollViewAtLeftEnd() {
    // given: a full swipe navigation view, with a pushed page that has a sideways scroll view with a left inset,
    // scrolled into its inset
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.swipeBack = .full
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    let scrollView = UIScrollView(frame: CGRect(x: 0, y: 200, width: 300, height: 80))
    scrollView.contentSize = CGSize(width: 900, height: 80)
    scrollView.contentInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)
    scrollView.contentOffset = CGPoint(x: -10, y: 0)
    page.addSubview(scrollView)
    navigationView.push(page, animated: false, completion: nil)

    // when: a touch on the scroll view moves to the right
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 150, y: 240), on: scrollView)) == true
    let inInset = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))

    // then: the scroll view scrolls back to the end of its inset instead
    expect(inInset) == false

    // when: the scroll view is at its left end, with its inset
    scrollView.contentOffset = CGPoint(x: -20, y: 0)
    let didBegin = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer can begin
    expect(didBegin) == true
  }

  func test_shouldBeginSwipe_edge_scrollView() {
    // given: an edge swipe navigation view, with a pushed page that has a sideways scroll view scrolled to the right
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    let scrollView = UIScrollView(frame: CGRect(x: 0, y: 200, width: 300, height: 80))
    scrollView.contentSize = CGSize(width: 900, height: 80)
    scrollView.contentOffset = CGPoint(x: 50, y: 0)
    page.addSubview(scrollView)
    navigationView.push(page, animated: false, completion: nil)

    // when: a touch on the scroll view at the left edge moves to the right
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 10, y: 240), on: scrollView)) == true
    let didBegin = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer can begin, since a swipe from the edge goes before the scroll view
    expect(didBegin) == true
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

    // when: the finger moves to the right, and a swipe begins
    let shouldBegin = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))
    let isBegun = navigationView.beginSwipe()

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

    // when: the finger moves to the right, and a swipe begins
    let shouldBegin = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))
    let isBegun = navigationView.beginSwipe()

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
    let isBegun = navigationView.beginSwipe()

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
    expect(navigationView.beginSwipe()) == false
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
    let isBegun = navigationView.beginSwipe()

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
    let isBegun = navigationView.beginSwipe()

    // then: it doesn't begin, and the page is popped
    expect(isBegun) == false
    expect(page.superview) == nil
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
    expect(navigationView.beginSwipe()) == true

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
    expect(navigationView.beginSwipe()) == true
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
    expect(navigationView.beginSwipe()) == true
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
    expect(navigationView.beginSwipe()) == true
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
      expect(navigationView.beginSwipe()) == true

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
    expect(navigationView.beginSwipe()) == true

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

      // then: the navigation view takes a touch on the page, the bar takes one on it, and none outside it is taken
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
    expect(navigationView.beginSwipe()) == true

    // then: the navigation view takes a touch on the page and on the bar
    expect(navigationView.hitTest(CGPoint(x: 120, y: 220), with: nil)) === navigationView
    expect(navigationView.hitTest(CGPoint(x: 150, y: 20), with: nil)) === navigationView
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
      expect(navigationView.receiveSwipeTouch(at: point, on: navigationView), name) == isReceived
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
      expect(navigationView.receiveSwipeTouch(at: point, on: navigationView), name) == true
      expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 0, y: 100)), name) == false
      expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: -startVelocity, y: 0)), name) == true

      // when: the finger drags it
      expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: startVelocity, y: 0)), name) == true
      let shownX = try shownX(of: pageHost)
      navigationView.followSwipe(.began, translation: 0, velocity: startVelocity, time: 10)

      // then: the swipe asks to go back, and the pop starts where the page shows, a moment after it showed on its way in
      expect(backCount, name) == 1
      expect(navigationView.swipe?.slot.page, name) === page
      let caughtX = pageHost.unsafeLayer.position.x
      expect(pageHost.unsafeLayer.animationKeys(), name) == nil
      expect(caughtX <= shownX, name) == true
      expect(caughtX > shownX - 20, name) == true
      let translation = startVelocity > 0 ? 30.0 : -30.0
      navigationView.followSwipe(.changed, translation: translation, velocity: startVelocity, time: 10)
      expect(pageHost.unsafeLayer.position.x).to(beApproximatelyEqual(to: caughtX + translation, within: 1))

      // when: the finger lets go
      navigationView.followSwipe(.ended, translation: translation, velocity: endVelocity, time: 10)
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
    wait(timeout: 0.05)
    let shownRootOpacity = rootTitle.presentation()?.opacity ?? rootTitle.opacity

    // when: a finger catches it
    navigationView.followSwipe(.began, translation: 0, velocity: 100, time: 10)

    // then: the titles are caught at what they show
    let swipe = try navigationView.swipe.unwrap()
    let caughtProgress = swipe.progress
    let caughtRootOpacity = rootTitle.opacity
    expect(caughtRootOpacity).to(beApproximatelyEqual(to: shownRootOpacity, within: 0.05))

    // when: the finger drags the page halfway to where it's shown
    let distance = navigationView.bounds.width * caughtProgress
    navigationView.followSwipe(.changed, translation: -distance / 2, velocity: -100, time: 10)

    // then: the root's title fades out on the way, along with the page's title fading in
    expect(swipe.progress).to(beApproximatelyEqual(to: caughtProgress / 2, within: 0.01))
    expect(rootTitle.opacity).to(beApproximatelyEqual(to: caughtRootOpacity / 2, within: 0.01))
    expect(pageTitle.opacity > 0) == true

    // when: the finger drags the page past where it's shown, which stops it there exactly, where the distance could
    // round to a hair short of it
    navigationView.followSwipe(.changed, translation: -distance - 10, velocity: -100, time: 10)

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
    navigationView.followSwipe(.began, translation: 0, velocity: 100, time: 10)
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
        navigationView.followSwipe(.began, translation: 0, velocity: 100, time: 10)
        navigationView.followSwipe(.ended, translation: 100, velocity: 1000, time: 10)
      }, true),
      ("pull back", { navigationView in
        navigationView.followSwipe(.began, translation: 0, velocity: -100, time: 10)
        navigationView.followSwipe(.changed, translation: -400, velocity: -100, time: 10)
        navigationView.followSwipe(.ended, translation: -400, velocity: 0, time: 10)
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
      expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 280, y: 240), on: navigationView), name) == true
      expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: -100, y: 0)), name) == true
      expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0)), name) == true
      expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 0, y: 100)), name) == false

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
      expect(navigationView.receiveSwipeTouch(at: point, on: navigationView.hitTest(point, with: nil)), name) == true

      // when: it drags to the right once the page is at rest
      expect(isMoveEnded, name).toEventually(beTrue())

      // then: the swipe doesn't start
      expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0)), name) == false
      expect(backCount, name) == 0

      // when: a finger lands at rest near the left edge
      let edgePoint = CGPoint(x: 5, y: 300)
      expect(navigationView.receiveSwipeTouch(at: edgePoint, on: navigationView.hitTest(edgePoint, with: nil)), name) == true

      // then: it can swipe back
      expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0)), name) == true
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
    expect(navigationView.receiveSwipeTouch(at: point, on: row)) == false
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
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 20, y: 240), on: navigationView)) == true
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: -100, y: 0))) == false
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))) == true

    // when: the finger drags it, and lets go
    navigationView.followSwipe(.began, translation: 0, velocity: 100, time: 10)
    expect(backCount) == 1
    expect(navigationView.swipe?.slot.page) === pageBelow
    navigationView.followSwipe(.ended, translation: 30, velocity: 1000, time: 10)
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
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 20, y: 240), on: navigationView)) == true
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))) == true
    navigationView.followSwipe(.began, translation: 0, velocity: 100, time: 10)
    let caughtX = pageBelowHost.unsafeLayer.position.x
    navigationView.followSwipe(.changed, translation: 30, velocity: 100, time: 10)
    navigationView.followSwipe(.changed, translation: -60, velocity: -100, time: 10)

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
    navigationView.followSwipe(.ended, translation: -60, velocity: -1000, time: 10)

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
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 5, y: 240), on: navigationView)) == true
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: -100, y: 0))) == true
    navigationView.followSwipe(.began, translation: 0, velocity: -100, time: 10)
    expect(navigationView.swipe?.slot.page) === pageBelow
    let caughtX = pageBelowHost.unsafeLayer.position.x
    navigationView.followSwipe(.changed, translation: -40, velocity: -100, time: 10)

    // then: it stays where it was caught, also as the time moves on, since it doesn't slide in anymore
    navigationView.unsafeLayer.timeOffset += 0.05
    navigationView.swipe?.step()
    expect(pageBelowHost.unsafeLayer.position.x) == caughtX

    // when: the finger flicks it to the left, and lets go
    navigationView.followSwipe(.ended, translation: -40, velocity: -1000, time: 10)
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
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: 290, y: 240), on: navigationView)) == true
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))) == false
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: -100, y: 0))) == false

    // then: the page popped last can be dragged either way
    expect(navigationView.receiveSwipeTouch(at: CGPoint(x: (pageBelowX + pageX) / 2, y: 240), on: navigationView)) == true
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))) == true
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: -100, y: 0))) == true

    // when: the finger pulls it back
    navigationView.followSwipe(.began, translation: 0, velocity: -100, time: 10)
    expect(navigationView.swipe?.slot.page) === pageBelow
    navigationView.followSwipe(.changed, translation: -300, velocity: -100, time: 10)
    navigationView.followSwipe(.ended, translation: -300, velocity: -1000, time: 10)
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
    navigationView.followSwipe(.began, translation: 0, velocity: 100, time: 10)
    navigationView.followSwipe(.changed, translation: 20, velocity: 100, time: 10)

    // then: the page's own animations go on as they were
    expect(navigationView.swipe) != nil
    expect(try spinner.unsafeLayer.animation(forKey: "spin").unwrap().beginTime) == spinBeginTime
    expect(try pageHost.unsafeLayer.animation(forKey: "move").unwrap().beginTime) == moveBeginTime

    // when: the finger lets go, and the page comes back
    navigationView.followSwipe(.ended, translation: 20, velocity: -1000, time: 10)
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
    expect(navigationView.beginSwipe()) == true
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
    expect(navigationView.beginSwipe()) == true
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
    expect(navigationView.beginSwipe()) == true

    // when: the finger moves to the right again, and another swipe begins
    let shouldBegin = navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))
    let isBegun = navigationView.beginSwipe()

    // then: neither begins
    expect(shouldBegin) == false
    expect(isBegun) == false
    expect(backCount) == 1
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

    // when: the recognizer begins
    navigationView.followSwipe(.began, translation: 0, velocity: 0, time: 10)

    // then: the swipe starts
    expect(navigationView.swipe) != nil

    // when: the finger moves
    navigationView.followSwipe(.changed, translation: 60, velocity: 100, time: 10)

    // then: the page follows the finger
    expect(pageHost.frame.minX) == 60

    // when: the finger lifts right away, flicking to the right
    navigationView.followSwipe(.ended, translation: 60, velocity: 600, time: 10.05)

    // then: the pop finishes
    expect(navigationView.swipe) == nil
    expect(try slideOffsets(of: pageHost).last?.x) == -240
  }

  func test_followSwipe_restsBeforeLifting() throws {
    // given: a navigation view with a swipe that a flick drags
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.onBack = { [weak navigationView] in
      navigationView?.pop(animated: true, completion: nil)
      return true
    }
    let page = PlainPage()
    navigationView.push(page, animated: false, completion: nil)
    let pageHost = try hostView(of: page)
    expect(navigationView.beginSwipe()) == true
    navigationView.followSwipe(.changed, translation: 60, velocity: 600, time: 10)

    // when: the finger rests before it lifts, and the recognizer still has the flick's velocity
    navigationView.followSwipe(.ended, translation: 60, velocity: 600, time: 10.2)

    // then: the page comes back from rest
    expect(navigationView.swipe) == nil
    let slide = try (pageHost.unsafeLayer.animationKeys().unwrap().compactMap { pageHost.unsafeLayer.animation(forKey: $0) as? CASpringAnimation }.last).unwrap()
    expect(slide.fromValue as? CGPoint) == CGPoint(x: 60, y: 0)
    expect(slide.initialVelocity) == 0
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
    navigationView.followSwipe(.began, translation: 0, velocity: 0, time: 10)

    // when: a fast flick that lifts right after the recognizer begins, without a move in between
    navigationView.followSwipe(.ended, translation: 20, velocity: 1500, time: 10.016)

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
    let didBegin = navigationView.beginSwipe()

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
    expect(navigationView.beginSwipe()) == true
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
      expect(navigationView.beginSwipe()) == true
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
    expect(navigationView.beginSwipe()) == true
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
      expect(navigationView.beginSwipe()) == true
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
    expect(navigationView.beginSwipe()) == true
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
      expect(navigationView.beginSwipe()) == true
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
    expect(navigationView.beginSwipe()) == true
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

    // when: the recognizer begins
    navigationView.followSwipe(.began, translation: 0, velocity: 0, time: 10)

    // then: it asked to go back once, no swipe starts, and the recognizer stays on for the next touch
    expect(backCount) == 1
    expect(navigationView.swipe) == nil
    expect(navigationView.swipeRecognizer.isEnabled) == true
  }

  func test_shouldBeginSwipe_withoutOnBack() {
    // given: a navigation view with a pushed page, without a router or another block to go back
    let (navigationView, window) = makeNavigationView()
    defer { window.close() }
    navigationView.push(PlainPage(), animated: false, completion: nil)

    // then: a swipe doesn't begin, so the recognizers that wait for it get the drag
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))) == false

    // when: set a block to go back
    navigationView.onBack = { true }

    // then: a swipe begins
    expect(navigationView.shouldBeginSwipe(velocity: CGPoint(x: 100, y: 0))) == true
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

    // when: the recognizer begins right away
    navigationView.followSwipe(.began, translation: 0, velocity: 0, time: 10)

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
      expect(navigationView.beginSwipe()) == true
      navigationView.followSwipe(.changed, translation: 250, velocity: 0, time: 10)

      // when: the recognizer is cancelled
      navigationView.followSwipe(state, translation: 250, velocity: 0, time: 10)

      // then: the page comes back
      expect(navigationView.swipe) == nil
      expect(try slideOffsets(of: hostView(of: page))) == [CGPoint(x: 250, y: 0)]
    }
  }

  // MARK: - Helpers

  /// Makes a visible navigation view with a bar, in a window.
  ///
  /// - Parameters:
  ///   - rootPage: The first page.
  ///   - bar: The bar.
  /// - Returns: The navigation view, and its window, which must be closed.
  private func makeNavigationView(rootPage: PlainPage = PlainPage(), bar: NavigationBar = NavigationBar()) -> (navigationView: NavigationView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    let window = RouterTestWindow(view: container)
    let navigationView = NavigationView(rootPage: rootPage, bar: bar)
    navigationView.frame = CGRect(x: 0, y: 0, width: 300, height: 480)
    container.addSubview(navigationView)
    navigationView.layoutIfNeeded()
    navigationView.updateViewAppearance(to: .viewDidAppear)
    return (navigationView, window)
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
