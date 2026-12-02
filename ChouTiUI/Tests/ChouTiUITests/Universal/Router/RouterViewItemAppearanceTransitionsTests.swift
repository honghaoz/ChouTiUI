//
//  RouterViewItemAppearanceTransitionsTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/1/26.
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

@testable import ChouTi

import ChouTiTest
import XCTest

@testable import ChouTiUI

class RouterViewItemAppearanceTransitionsTests: XCTestCase {

  func test_transition() {
    // given: an appeared item and a disappeared item
    let transitions = RouterViewItemAppearanceTransitions()
    let leaving = TestView()
    leaving.updateViewAppearance(to: .viewDidAppear)
    let leavingRecorder = AppearanceRecorder(leaving)
    let arriving = TestView()
    let arrivingRecorder = AppearanceRecorder(arriving)

    // when: begin a transition between them
    transitions.beginDisappearing(leaving)
    transitions.beginAppearing(arriving)

    // then: they start disappearing and appearing
    expect(transitions.isEmpty) == false
    expect(leavingRecorder.events) == [.viewWillDisappear]
    expect(arrivingRecorder.events) == [.viewWillAppear]

    // when: end the transition
    transitions.end(leaving)
    transitions.end(arriving)

    // then: they finish disappearing and appearing
    expect(transitions.isEmpty) == true
    expect(leavingRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(arrivingRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_reversedTransition() {
    // given: an item that started appearing
    let transitions = RouterViewItemAppearanceTransitions()
    let item = TestView()
    let recorder = AppearanceRecorder(item)
    transitions.beginAppearing(item)

    // when: a second transition turns it around, and the second transition ends first
    transitions.beginDisappearing(item)
    transitions.end(item)

    // then: the item waits for the first transition
    expect(recorder.events) == [.viewWillAppear, .viewWillDisappear]

    // when: the first transition ends
    transitions.end(item)

    // then: the item settles where the latest transition sent it
    expect(recorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_repeatedTransition() {
    // given: an item that started appearing
    let transitions = RouterViewItemAppearanceTransitions()
    let item = TestView()
    let recorder = AppearanceRecorder(item)
    transitions.beginAppearing(item)

    // when: a second transition also makes it appear
    transitions.beginAppearing(item)

    // then: it doesn't get a second `viewWillAppear`
    expect(recorder.events) == [.viewWillAppear]

    // when: both transitions end
    transitions.end(item)
    transitions.end(item)

    // then: it appears once
    expect(recorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_end_withoutBegin() {
    // given: an item with no transition
    let transitions = RouterViewItemAppearanceTransitions()
    let item = TestView()
    let recorder = AppearanceRecorder(item)

    var assertionMessage: String?
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessage = message
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: end a transition
    transitions.end(item)

    // then: it asserts and leaves the item alone
    expect(assertionMessage) == "ending a transition that didn't begin"
    expect(recorder.events) == []
  }
}
