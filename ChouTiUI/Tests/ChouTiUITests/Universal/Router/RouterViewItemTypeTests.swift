//
//  RouterViewItemTypeTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/2/26.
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

@MainActor
class RouterViewItemTypeTests: XCTestCase {

  func test_viewAppearance() {
    // given: all appearances
    let all: [RouterViewItemAppearance] = [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]

    // then: each one tells what it is
    expect(all.map(\.isAppearing)) == [true, false, false, false]
    expect(all.map(\.isAppeared)) == [false, true, false, false]
    expect(all.map(\.isDisappearing)) == [false, false, true, false]
    expect(all.map(\.isDisappeared)) == [false, false, false, true]
    expect(all.map(\.isAppearingOrAppeared)) == [true, true, false, false]
    expect(all.map(\.isDisappearingOrDisappeared)) == [false, false, true, true]
  }

  func test_updateViewAppearance() {
    // given: every current state, and the events that the item gets for each event that is sent to it
    let expectedEvents: [RouterViewItemAppearance: [RouterViewItemAppearance: [RouterViewItemAppearance]]] = [
      .viewWillAppear: [
        .viewWillAppear: [],
        .viewDidAppear: [.viewDidAppear],
        .viewWillDisappear: [.viewWillDisappear],
        .viewDidDisappear: [.viewWillDisappear, .viewDidDisappear],
      ],
      .viewDidAppear: [
        .viewWillAppear: [],
        .viewDidAppear: [],
        .viewWillDisappear: [.viewWillDisappear],
        .viewDidDisappear: [.viewWillDisappear, .viewDidDisappear],
      ],
      .viewWillDisappear: [
        .viewWillAppear: [.viewWillAppear],
        .viewDidAppear: [.viewWillAppear, .viewDidAppear],
        .viewWillDisappear: [],
        .viewDidDisappear: [.viewDidDisappear],
      ],
      .viewDidDisappear: [
        .viewWillAppear: [.viewWillAppear],
        .viewDidAppear: [.viewWillAppear, .viewDidAppear],
        .viewWillDisappear: [],
        .viewDidDisappear: [],
      ],
    ]

    for (current, expectedEvents) in expectedEvents {
      for (event, expectedEvents) in expectedEvents {
        let item = TestView()
        if current == .viewWillDisappear {
          item.updateViewAppearance(to: .viewDidAppear)
        }
        item.updateViewAppearance(to: current)
        expect(item.viewAppearance.value) == current
        let recorder = AppearanceRecorder(item)

        // when: send an event
        item.updateViewAppearance(to: event)

        // then: the item gets no repeated event, and no "did" event without its "will" event
        expect(recorder.events) == expectedEvents
      }
    }
  }

  func test_updateViewAppearance_fromObserverOfViewWillAppear() {
    // given: an item whose observer makes it disappear when it is about to appear
    let item = TestView()
    let observation = item.viewAppearance.observe { [unowned item] in // swiftlint:disable:this unowned_variable_capture
      if $0 == .viewWillAppear {
        item.updateViewAppearance(to: .viewDidDisappear)
      }
    }
    let recorder = AppearanceRecorder(item)

    // when: the item appears
    item.updateViewAppearance(to: .viewDidAppear)

    // then: it doesn't finish appearing
    expect(recorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    _ = observation
  }

  func test_updateViewAppearance_loop() {
    // given: an item whose observers keep showing and hiding it
    let item = TestView()
    let observation = item.viewAppearance.observe { [unowned item] in // swiftlint:disable:this unowned_variable_capture
      switch $0 {
      case .viewDidAppear:
        item.updateViewAppearance(to: .viewDidDisappear)
      case .viewDidDisappear:
        item.updateViewAppearance(to: .viewDidAppear)
      case .viewWillAppear,
           .viewWillDisappear:
        break
      }
    }
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: the item appears
    item.updateViewAppearance(to: .viewDidAppear)

    // then: it asserts and stops
    expect(assertionMessages) == ["an item's observers keep changing its appearance"]
    _ = observation
  }

  func test_updateViewAppearance_fromObserver() {
    // given: an item whose first observer makes it disappear as soon as it appears
    let item = TestView()
    let observation = item.viewAppearance.observe { [unowned item] in // swiftlint:disable:this unowned_variable_capture
      if $0 == .viewDidAppear {
        item.updateViewAppearance(to: .viewDidDisappear)
      }
    }
    let recorder = AppearanceRecorder(item)

    // when: the item appears
    item.updateViewAppearance(to: .viewDidAppear)

    // then: every observer gets all events, in order
    expect(recorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
    _ = observation
  }
}
