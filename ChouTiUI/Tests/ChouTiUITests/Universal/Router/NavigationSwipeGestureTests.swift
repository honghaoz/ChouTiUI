//
//  NavigationSwipeGestureTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/19/26.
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

@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

@MainActor
class NavigationSwipeGestureTests: XCTestCase {

  // MARK: - Mode

  func test_init() {
    // given: a gesture whose container adds its recognizer
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    let recognizer = gesture.recognizer

    // then: the recognizer is on, follows one finger, and asks the gesture
    expect(recognizer.view) === container
    expect(recognizer.isEnabled) == true
    expect(recognizer.maximumNumberOfTouches) == 1
    expect(recognizer.delegate) === gesture

    // when: turn the swipe off
    gesture.mode = .off

    // then: the recognizer is off, and takes no touch
    expect(recognizer.isEnabled) == false
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == false

    // when: turn it on again
    gesture.mode = .full

    // then: the recognizer is on
    expect(recognizer.isEnabled) == true
  }

  func test_init_off() {
    // given: a gesture that is off
    let gesture = NavigationSwipeGesture(mode: .off)

    // then: its recognizer is off
    expect(gesture.recognizer.isEnabled) == false
  }

  func test_withoutContainer() {
    // given: a gesture whose recognizer isn't in a view
    let gesture = NavigationSwipeGesture(mode: .full)

    // when: a touch lands, and the recognizer moves
    let isReceived = gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: nil)
    let shouldBegin = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))
    gesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: nothing happens
    expect(isReceived) == false
    expect(shouldBegin) == false
    expect(gesture.waits(for: UIPanGestureRecognizer())) == false
    expect(gesture.isWaited(by: UIScrollView().panGestureRecognizer)) == false
  }

  func test_doesNotRetainContainer() {
    // given: a gesture whose container adds its recognizer
    let gesture = NavigationSwipeGesture(mode: .edge)
    weak var weakContainer: MockContainer?
    autoreleasepool {
      let container = MockContainer()
      container.addGestureRecognizer(gesture.recognizer)
      weakContainer = container
      expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == true
    }

    // then: the container goes away, and the gesture takes no more touches
    expect(weakContainer) == nil
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: nil)) == false
  }

  // MARK: - Touch

  func test_receiveTouch_edge() {
    // given: a gesture that swipes from the left edge
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }

    // then: a touch on the top page starts near the left edge
    expect(gesture.receiveTouch(at: CGPoint(x: 0, y: 300), on: container)) == true
    expect(gesture.receiveTouch(at: CGPoint(x: 20, y: 300), on: container)) == true
    expect(gesture.receiveTouch(at: CGPoint(x: 21, y: 300), on: container)) == false

    // when: the touch lands on a page that slides in, or on the page popped last
    container.target = NavigationSwipeGesture.Target(kind: .pushing)
    let onPushing = gesture.receiveTouch(at: CGPoint(x: 250, y: 300), on: container)
    let slot = PageSlot(page: PlainPage(), cornerRadius: 0)
    container.target = NavigationSwipeGesture.Target(kind: .popping, slot: slot)
    let onPopping = gesture.receiveTouch(at: CGPoint(x: 250, y: 300), on: container)

    // then: it starts anywhere
    expect(onPushing) == true
    expect(onPopping) == true

    // when: the touch acts on no page, such as one on the bar
    container.target = nil

    // then: it doesn't start
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == false
  }

  func test_receiveTouch_full() {
    // given: a gesture that swipes from anywhere
    let (gesture, container, window) = makeGesture(mode: .full)
    defer { window.close() }

    // then: a touch on the top page starts anywhere
    expect(gesture.receiveTouch(at: CGPoint(x: 0, y: 300), on: container)) == true
    expect(gesture.receiveTouch(at: CGPoint(x: 250, y: 300), on: container)) == true
  }

  func test_receiveTouch_full_control() {
    // given: a full swipe gesture, in a container that has a slider, a switch, a segmented control, a button, and a
    // label in a tappable control
    let (gesture, container, window) = makeGesture(mode: .full)
    defer { window.close() }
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
      container.addSubview(view)
    }

    // then: a touch on a control that the finger drags stays with it, and a touch on a button or in a tappable
    // control can start a swipe
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: slider)) == false
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: toggle)) == false
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: segmentedControl)) == false
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: segment)) == false
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: button)) == true
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: label)) == true

    // then: a touch on a disabled control can start a swipe, since the control doesn't move
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: disabledSlider)) == true

    // when: the gesture swipes from the edge
    gesture.mode = .edge

    // then: a touch on the slider at the edge can start a swipe
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 240), on: slider)) == true
  }

  func test_receiveTouch_full_textBeingEdited() {
    // given: a full swipe gesture, in a container that has a text field and a text view
    let (gesture, container, window) = makeGesture(mode: .full)
    defer { window.close() }
    let textField = UITextField(frame: CGRect(x: 20, y: 100, width: 200, height: 40))
    let textFieldContent = View()
    textField.addSubview(textFieldContent)
    let textView = UITextView(frame: CGRect(x: 20, y: 200, width: 200, height: 100))
    container.addSubview(textField)
    container.addSubview(textView)

    // then: a touch on text that isn't being edited can start a swipe
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 120), on: textField)) == true
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 250), on: textView)) == true

    // when: the text field is being edited
    expect(textField.becomeFirstResponder()) == true

    // then: a touch on it stays with it
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 120), on: textField)) == false
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 120), on: textFieldContent)) == false
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 250), on: textView)) == true

    // when: the text view is being edited
    expect(textView.becomeFirstResponder()) == true

    // then: a touch on it stays with it
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 250), on: textView)) == false
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 120), on: textField)) == true
    textView.resignFirstResponder()
  }

  func test_receiveTouch_refused() {
    // given: a full swipe gesture with a touch on a sideways scroll view scrolled to the right
    let (gesture, container, window) = makeGesture(mode: .full)
    defer { window.close() }
    let scrollView = UIScrollView(frame: CGRect(x: 0, y: 200, width: 300, height: 80))
    scrollView.contentSize = CGSize(width: 900, height: 80)
    scrollView.contentOffset = CGPoint(x: 50, y: 0)
    let tile = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 80))
    scrollView.addSubview(tile)
    container.addSubview(scrollView)
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: tile)) == true

    // when: a second touch lands where it acts on no page, such as on the bar, then the first one moves to the right
    container.target = nil
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 20), on: container)) == false
    container.target = NavigationSwipeGesture.Target(kind: .top)
    let began = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the scroll view under the first touch still scrolls instead
    expect(began) == false
  }

  // MARK: - Begin

  func test_shouldBegin_top() {
    // given: a gesture with a touch on the top page
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == true

    // then: it begins when the finger moves more to the right than down
    expect(gesture.shouldBegin(velocity: CGPoint(x: 100, y: 99))) == true
    expect(gesture.shouldBegin(velocity: CGPoint(x: 100, y: -99))) == true
    expect(gesture.shouldBegin(velocity: CGPoint(x: 100, y: 100))) == false
    expect(gesture.shouldBegin(velocity: CGPoint(x: -100, y: 0))) == false
    expect(gesture.shouldBegin(velocity: .zero)) == false

    // when: the page can no longer swipe
    container.isSwipeable = false

    // then: it doesn't begin
    expect(gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == false
    expect(container.events) == []
  }

  func test_shouldBegin_movingPage() throws {
    let slot = PageSlot(page: PlainPage(), cornerRadius: 0)
    for target in [NavigationSwipeGesture.Target(kind: .pushing), NavigationSwipeGesture.Target(kind: .popping, slot: slot)] {
      // given: a gesture with a touch on a page that moves
      let (gesture, container, window) = makeGesture(mode: .edge)
      defer { window.close() }
      container.target = target
      expect(gesture.receiveTouch(at: CGPoint(x: 250, y: 300), on: container)) == true

      // then: it begins when the finger moves sideways, either way
      expect(gesture.shouldBegin(velocity: CGPoint(x: 100, y: 99))) == true
      expect(gesture.shouldBegin(velocity: CGPoint(x: -100, y: 99))) == true
      expect(gesture.shouldBegin(velocity: CGPoint(x: 0, y: 100))) == false

      // when: the page stops moving before the finger moves
      container.isSwipeable = false

      // then: it doesn't begin
      expect(gesture.shouldBegin(velocity: CGPoint(x: -100, y: 0))) == false
    }
  }

  func test_shouldBegin_withoutTouch() {
    // given: a gesture that took no touch
    let (gesture, _, window) = makeGesture(mode: .full)
    defer { window.close() }

    // then: it doesn't begin
    expect(gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == false
  }

  func test_shouldBegin_withoutMove() throws {
    // given: a gesture with a touch on the top page
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == true

    // when: the recognizer asks to begin before the finger moves
    let recognizer = gesture.recognizer
    let shouldBegin = try recognizer.delegate.unwrap().gestureRecognizerShouldBegin?(recognizer)

    // then: it doesn't begin
    expect(shouldBegin) == false
  }

  func test_shouldBegin_full_scrollView() {
    // given: a full swipe gesture, in a container that has a sideways scroll view scrolled to the right
    let (gesture, container, window) = makeGesture(mode: .full)
    defer { window.close() }
    let scrollView = UIScrollView(frame: CGRect(x: 0, y: 200, width: 300, height: 80))
    scrollView.contentSize = CGSize(width: 900, height: 80)
    scrollView.contentOffset = CGPoint(x: 50, y: 0)
    let tile = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 80))
    scrollView.addSubview(tile)
    container.addSubview(scrollView)

    // when: a touch on the scroll view moves to the right
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: tile)) == true
    let whileScrolled = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the scroll view scrolls instead
    expect(whileScrolled) == false

    // when: the scroll view doesn't scroll
    scrollView.isScrollEnabled = false
    let whileNotScrollable = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer can begin
    expect(whileNotScrollable) == true

    // when: the scroll view scrolls again, and the touch is on a page that slides in
    scrollView.isScrollEnabled = true
    container.target = NavigationSwipeGesture.Target(kind: .pushing)
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: tile)) == true

    // then: the page is caught, since the scroll view doesn't move with it
    expect(gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))) == true
  }

  func test_shouldBegin_full_scrollViewAtLeftEnd() {
    // given: a full swipe gesture, in a container that has a sideways scroll view with a left inset, scrolled into its
    // inset
    let (gesture, container, window) = makeGesture(mode: .full)
    defer { window.close() }
    let scrollView = UIScrollView(frame: CGRect(x: 0, y: 200, width: 300, height: 80))
    scrollView.contentSize = CGSize(width: 900, height: 80)
    scrollView.contentInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)
    scrollView.contentOffset = CGPoint(x: -10, y: 0)
    container.addSubview(scrollView)

    // when: a touch on the scroll view moves to the right
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: scrollView)) == true
    let inInset = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the scroll view scrolls back to the end of its inset instead
    expect(inInset) == false

    // when: the scroll view is at its left end, with its inset
    scrollView.contentOffset = CGPoint(x: -20, y: 0)
    let didBegin = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer can begin
    expect(didBegin) == true
  }

  func test_shouldBegin_full_nestedScrollViews() {
    // given: a full swipe gesture, in a container whose vertical list is scrolled down and holds a sideways row
    // scrolled to the right
    let (gesture, container, window) = makeGesture(mode: .full)
    defer { window.close() }
    let list = UIScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
    list.contentSize = CGSize(width: 300, height: 2000)
    list.contentOffset = CGPoint(x: 0, y: 500)
    let row = UIScrollView(frame: CGRect(x: 0, y: 700, width: 300, height: 80))
    row.contentSize = CGSize(width: 900, height: 80)
    row.contentOffset = CGPoint(x: 50, y: 0)
    let tile = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 80))
    row.addSubview(tile)
    list.addSubview(row)
    container.addSubview(list)

    // when: a touch on the row moves to the right
    expect(gesture.receiveTouch(at: CGPoint(x: 150, y: 240), on: tile)) == true
    let whileScrolled = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the row scrolls back, although the list is at its left end
    expect(whileScrolled) == false

    // when: the row is at its left end
    row.contentOffset = .zero
    let atLeftEnd = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer can begin, although the list is scrolled down
    expect(atLeftEnd) == true
  }

  func test_shouldBegin_edge_scrollView() {
    // given: an edge swipe gesture, in a container that has a sideways scroll view scrolled to the right
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    let scrollView = UIScrollView(frame: CGRect(x: 0, y: 200, width: 300, height: 80))
    scrollView.contentSize = CGSize(width: 900, height: 80)
    scrollView.contentOffset = CGPoint(x: 50, y: 0)
    container.addSubview(scrollView)

    // when: a touch on the scroll view at the left edge moves to the right
    expect(gesture.receiveTouch(at: CGPoint(x: 10, y: 240), on: scrollView)) == true
    let didBegin = gesture.shouldBegin(velocity: CGPoint(x: 100, y: 0))

    // then: the recognizer can begin, since a swipe from the edge goes before the scroll view
    expect(didBegin) == true
  }

  // MARK: - Other Gestures

  func test_waits_full() throws {
    // given: a full swipe gesture, in a container that has a drag, a tap, a scroll view with another drag, and a
    // container of its own, and a drag outside the container
    let (gesture, container, window) = makeGesture(mode: .full)
    defer { window.close() }
    let pan = UIPanGestureRecognizer()
    container.addGestureRecognizer(pan)
    let child = View()
    let childPan = UIPanGestureRecognizer()
    child.addGestureRecognizer(childPan)
    let tap = UITapGestureRecognizer()
    child.addGestureRecognizer(tap)
    let scrollView = UIScrollView()
    let scrollViewPan = UIPanGestureRecognizer()
    scrollView.addGestureRecognizer(scrollViewPan)
    let innerContainer = MockContainer()
    let innerGesture = NavigationSwipeGesture(mode: .full)
    innerContainer.addGestureRecognizer(innerGesture.recognizer)
    for view in [child, scrollView, innerContainer] {
      container.addSubview(view)
    }
    let outsidePan = UIPanGestureRecognizer()
    let outsideView = View()
    outsideView.addGestureRecognizer(outsidePan)
    let recognizer = gesture.recognizer
    let delegate = try recognizer.delegate.unwrap()

    // then: the swipe waits for the drags in the container, but not for the scroll view's own drag, which waits for the
    // swipe instead, nor for a tap, a drag on the container itself, or a drag outside
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: childPan)) == true
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: scrollViewPan)) == true
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: innerGesture.recognizer)) == true
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: scrollView.panGestureRecognizer)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: tap)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: pan)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: outsidePan)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: recognizer)) == false

    // when: the gesture swipes from the edge
    gesture.mode = .edge

    // then: the swipe doesn't wait for the drags in the container
    expect(delegate.gestureRecognizer?(recognizer, shouldRequireFailureOf: childPan)) == false
  }

  func test_isWaited() throws {
    // given: a gesture in a container that has a scroll view, a drag and a tap, and a scroll view outside it
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    let scrollView = UIScrollView()
    container.addSubview(scrollView)
    let outsideScrollView = UIScrollView()
    let pan = UIPanGestureRecognizer()
    container.addGestureRecognizer(pan)
    let tap = UITapGestureRecognizer()
    scrollView.addGestureRecognizer(tap)
    let recognizer = gesture.recognizer
    let delegate = try recognizer.delegate.unwrap()

    // then: only the drag of a scroll view in the container waits for the swipe
    expect(delegate.gestureRecognizer?(recognizer, shouldBeRequiredToFailBy: scrollView.panGestureRecognizer)) == true
    expect(delegate.gestureRecognizer?(recognizer, shouldBeRequiredToFailBy: outsideScrollView.panGestureRecognizer)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldBeRequiredToFailBy: pan)) == false
    expect(delegate.gestureRecognizer?(recognizer, shouldBeRequiredToFailBy: tap)) == false
  }

  func test_isWaited_around() throws {
    // given: a container in a scroll view, in another container
    let (outerGesture, outerContainer, window) = makeGesture(mode: .edge)
    defer { window.close() }
    let scrollView = UIScrollView()
    outerContainer.addSubview(scrollView)
    let innerContainer = MockContainer()
    let innerGesture = NavigationSwipeGesture(mode: .edge)
    innerContainer.addGestureRecognizer(innerGesture.recognizer)
    scrollView.addSubview(innerContainer)
    let innerRecognizer = innerGesture.recognizer
    let innerDelegate = try innerRecognizer.delegate.unwrap()
    let outerRecognizer = outerGesture.recognizer
    let outerDelegate = try outerRecognizer.delegate.unwrap()
    let otherPan = UIPanGestureRecognizer()
    outerContainer.addGestureRecognizer(otherPan)

    // then: the scroll view around the inner container and the outer swipe wait for the inner swipe
    expect(innerDelegate.gestureRecognizer?(innerRecognizer, shouldBeRequiredToFailBy: scrollView.panGestureRecognizer)) == true
    expect(innerDelegate.gestureRecognizer?(innerRecognizer, shouldBeRequiredToFailBy: outerRecognizer)) == true

    // then: the inner swipe doesn't wait for the outer one, and a drag on the outer container isn't a swipe
    expect(outerDelegate.gestureRecognizer?(outerRecognizer, shouldBeRequiredToFailBy: innerRecognizer)) == false
    expect(outerDelegate.gestureRecognizer?(outerRecognizer, shouldBeRequiredToFailBy: outerRecognizer)) == false
    expect(innerDelegate.gestureRecognizer?(innerRecognizer, shouldBeRequiredToFailBy: otherPan)) == false
  }

  // MARK: - Moves

  func test_follow() {
    // given: a gesture with a touch on the top page
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == true

    // when: the recognizer begins, the finger moves, and lifts right away
    gesture.follow(.possible, translation: 0, velocity: 0, time: 10)
    gesture.follow(.began, translation: 0, velocity: 100, time: 10)
    gesture.follow(.changed, translation: 60, velocity: 100, time: 10.1)
    gesture.follow(.ended, translation: 60, velocity: 600, time: 10.15)

    // then: the container begins, drags and ends the swipe, with the flick's velocity
    expect(container.events) == ["begin top", "drag 60.0 100.0", "end 60.0 600.0"]
    expect(gesture.recognizer.isEnabled) == true
  }

  func test_follow_restsBeforeLifting() {
    // given: a gesture whose finger moved a swipe with a flick
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == true
    gesture.follow(.began, translation: 0, velocity: 0, time: 10)
    gesture.follow(.changed, translation: 60, velocity: 600, time: 10)

    // when: the finger rests before it lifts, and the recognizer still has the flick's velocity
    gesture.follow(.ended, translation: 60, velocity: 600, time: 10.2)

    // then: the swipe ends from rest
    expect(container.events.last) == "end 60.0 0.0"
  }

  func test_follow_flickWithoutMove() {
    // given: a gesture whose recognizer began
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == true
    gesture.follow(.began, translation: 0, velocity: 0, time: 10)

    // when: a fast flick lifts right after, without a move in between
    gesture.follow(.ended, translation: 20, velocity: 1500, time: 10.016)

    // then: the swipe ends with the flick's velocity
    expect(container.events) == ["begin top", "end 20.0 1500.0"]
  }

  func test_follow_cancelled() {
    for state in [UIGestureRecognizer.State.cancelled, .failed] {
      // given: a gesture whose finger moved a swipe
      let (gesture, container, window) = makeGesture(mode: .edge)
      defer { window.close() }
      expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == true
      gesture.follow(.began, translation: 0, velocity: 0, time: 10)

      // when: the recognizer is cancelled, or fails
      gesture.follow(state, translation: 30, velocity: 0, time: 10)

      // then: the container cancels the swipe
      expect(container.events) == ["begin top", "cancel"]
    }
  }

  func test_follow_began_movingPage() {
    // given: a gesture with a touch on a page that slides in
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    container.target = NavigationSwipeGesture.Target(kind: .pushing)
    expect(gesture.receiveTouch(at: CGPoint(x: 250, y: 300), on: container)) == true

    // when: the recognizer begins
    container.target = NavigationSwipeGesture.Target(kind: .top)
    gesture.follow(.began, translation: 0, velocity: -100, time: 10)

    // then: the swipe begins on the page that the touch acted on
    expect(container.events) == ["begin pushing"]
  }

  func test_follow_began_refused() {
    // given: a gesture with a touch, whose container doesn't begin a swipe
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    container.beginsSwipe = false
    expect(gesture.receiveTouch(at: CGPoint(x: 5, y: 300), on: container)) == true

    // when: the recognizer begins
    gesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: the container is asked once, and the recognizer stays on for the next touch
    expect(container.events) == ["begin top"]
    expect(gesture.recognizer.isEnabled) == true
  }

  func test_follow_began_cancelsOtherGestures() {
    // given: a touch in a page, which recognizers in the page and around it follow
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    let page = PlainPage()
    let button = UIView()
    container.addSubview(page)
    page.addSubview(button)
    let began = MockRecognizer(state: .began, view: button)
    let changed = MockRecognizer(state: .changed, view: page)
    let possible = MockRecognizer(state: .possible, view: button)
    let onContainer = MockRecognizer(state: .changed, view: container)
    let aroundContainer = MockRecognizer(state: .changed, view: container.superview)
    let withoutTouch = MockRecognizer(state: .changed, view: button)
    let touch = MockTouch(at: CGPoint(x: 5, y: 300), on: button, recognizers: [began, changed, possible, onContainer, aroundContainer, gesture.recognizer])

    // when: the touch lands
    expect(gesture.gestureRecognizer(gesture.recognizer, shouldReceive: touch)) == true

    // then: every recognizer goes on
    expect(began.cancelCount) == 0

    // when: the swipe starts
    gesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: the recognizers in the page that follow the touch are cancelled, and work for the next touch
    expect(began.cancelCount) == 1
    expect(began.isEnabled) == true
    expect(changed.cancelCount) == 1
    expect(changed.isEnabled) == true
    expect(possible.cancelCount) == 1
    expect(possible.isEnabled) == true

    // then: the others go on
    expect(onContainer.cancelCount) == 0
    expect(aroundContainer.cancelCount) == 0
    expect(withoutTouch.cancelCount) == 0

    // when: the finger moves and lifts
    gesture.follow(.changed, translation: 10, velocity: 100, time: 10.1)
    gesture.follow(.ended, translation: 10, velocity: 100, time: 10.1)

    // then: nothing is cancelled again
    expect(began.cancelCount) == 1
    expect(container.events) == ["begin top", "drag 10.0 100.0", "end 10.0 100.0"]
  }

  func test_follow_began_refused_keepsOtherGestures() {
    // given: a container that refuses to swipe, and a touch that a button in it recognized
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }
    container.beginsSwipe = false
    let button = UIView()
    container.addSubview(button)
    let press = MockRecognizer(state: .began, view: button)
    let touch = MockTouch(at: CGPoint(x: 5, y: 300), on: button, recognizers: [press])
    expect(gesture.gestureRecognizer(gesture.recognizer, shouldReceive: touch)) == true

    // when: the recognizer begins
    gesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: no swipe starts, so the button keeps its press
    expect(container.events) == ["begin top"]
    expect(press.cancelCount) == 0
  }

  func test_follow_began_withoutTouch() {
    // given: a gesture that took no touch
    let (gesture, container, window) = makeGesture(mode: .edge)
    defer { window.close() }

    // when: the recognizer begins
    gesture.follow(.began, translation: 0, velocity: 100, time: 10)

    // then: no swipe begins
    expect(container.events) == []
  }

  func test_stop() {
    for mode in [NavigationView.SwipeBack.edge, .off] {
      // given: a gesture
      let gesture = NavigationSwipeGesture(mode: mode)

      // when: stop its touch
      gesture.stop()

      // then: the recognizer is on again, unless the gesture is off
      expect(gesture.recognizer.isEnabled, "\(mode)") == (mode != .off)
    }
  }

  // MARK: - Helpers

  /// Makes a gesture in a mock container, in a window.
  ///
  /// - Parameter mode: How the user swipes back.
  /// - Returns: The gesture, its container, and the window, which must be closed.
  private func makeGesture(mode: NavigationView.SwipeBack) -> (gesture: NavigationSwipeGesture, container: MockContainer, window: RouterTestWindow) {
    let container = MockContainer()
    let window = RouterTestWindow(view: container)
    let gesture = NavigationSwipeGesture(mode: mode)
    container.addGestureRecognizer(gesture.recognizer)
    return (gesture, container, window)
  }
}

/// A recognizer in a fixed state, which counts how many times it's cancelled.
private final class MockRecognizer: UIGestureRecognizer {

  /// How many times the recognizer was turned off, which cancels it.
  private(set) var cancelCount = 0

  private let mockState: State

  override var state: State {
    get { mockState }
    set {}
  }

  override var isEnabled: Bool {
    didSet {
      if !isEnabled {
        cancelCount += 1
      }
    }
  }

  init(state: State, view: UIView?) {
    mockState = state
    super.init(target: nil, action: nil)
    view?.addGestureRecognizer(self)
  }
}

/// A touch at a fixed point, which recognizers follow.
private final class MockTouch: UITouch {

  private let point: CGPoint
  private let touchedView: UIView
  private let recognizers: [UIGestureRecognizer]

  override var view: UIView? { touchedView }

  override var gestureRecognizers: [UIGestureRecognizer]? { recognizers }

  /// Initialize a touch.
  ///
  /// - Parameters:
  ///   - point: Where the touch is, in any view.
  ///   - view: The view that the touch starts on.
  ///   - recognizers: The recognizers that follow the touch.
  init(at point: CGPoint, on view: UIView, recognizers: [UIGestureRecognizer]) {
    self.point = point
    touchedView = view
    self.recognizers = recognizers
    super.init()
  }

  override func location(in view: UIView?) -> CGPoint {
    point
  }
}

/// A container that acts on the touches as it's told, and records the swipes that the gesture asks for.
private final class MockContainer: UIView, NavigationSwipeContainer {

  /// The page that a touch acts on.
  var target: NavigationSwipeGesture.Target? = NavigationSwipeGesture.Target(kind: .top)

  /// Whether a swipe can start.
  var isSwipeable = true

  /// Whether a swipe starts when it's asked to.
  var beginsSwipe = true

  /// The swipes that the gesture asked for.
  private(set) var events: [String] = []

  init() {
    super.init(frame: CGRect(x: 0, y: 0, width: 300, height: 480))
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  func swipeTarget(at point: CGPoint) -> NavigationSwipeGesture.Target? {
    target
  }

  func canSwipe(_ target: NavigationSwipeGesture.Target) -> Bool {
    isSwipeable
  }

  func beginSwipe(_ target: NavigationSwipeGesture.Target) -> Bool {
    switch target.kind {
    case .top:
      events.append("begin top")
    case .pushing:
      events.append("begin pushing")
    case .popping:
      events.append("begin popping")
    }
    return beginsSwipe
  }

  func dragSwipe(by translation: CGFloat, velocity: CGFloat) {
    events.append("drag \(translation) \(velocity)")
  }

  func endSwipe(by translation: CGFloat, velocity: CGFloat) {
    events.append("end \(translation) \(velocity)")
  }

  func cancelSwipe() {
    events.append("cancel")
  }
}

#endif
