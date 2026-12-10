//
//  RouterPageAppearanceCoordinatorTests.swift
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

class RouterPageAppearanceCoordinatorTests: XCTestCase {

  private var container: TestView!
  private var first: TestView!
  private var second: TestView!
  private var firstRecorder: AppearanceRecorder!
  private var secondRecorder: AppearanceRecorder!
  private var coordinator: RouterPageAppearanceCoordinator!

  override func setUp() {
    super.setUp()
    container = TestView()
    first = TestView()
    second = TestView()
    firstRecorder = AppearanceRecorder(first)
    secondRecorder = AppearanceRecorder(second)
    coordinator = RouterPageAppearanceCoordinator(container: container, page: first)
  }

  func test_containerAppearance() {
    // given: a container view that shows a page, which gets nothing yet
    expect(firstRecorder.events) == []

    // when: the container view appears, then disappears
    container.updateViewAppearance(to: .viewWillAppear)
    container.updateViewAppearance(to: .viewDidAppear)
    container.updateViewAppearance(to: .viewWillDisappear)
    container.updateViewAppearance(to: .viewDidDisappear)

    // then: the page gets the same events
    expect(firstRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_containerAppearance_coordinatorDoesNotRetainContainer() {
    // given: a coordinator for a container view that nothing else keeps
    weak var weakContainer: TestView?
    var coordinator: RouterPageAppearanceCoordinator?
    autoreleasepool {
      let container = TestView()
      weakContainer = container
      coordinator = RouterPageAppearanceCoordinator(container: container, page: TestView())
    }

    // then: it doesn't keep the container view
    expect(weakContainer) == nil
    _ = coordinator
  }

  func test_transition_endsAfterContainerIsReleased() {
    // given: a visible container view with a transition, which is released before the transition ends
    var coordinator: RouterPageAppearanceCoordinator?
    let leaving = TestView()
    let arriving = TestView()
    let arrivingRecorder = AppearanceRecorder(arriving)
    autoreleasepool {
      let container = TestView()
      coordinator = RouterPageAppearanceCoordinator(container: container, page: leaving)
      container.updateViewAppearance(to: .viewDidAppear)
      coordinator?.begin(from: leaving, to: arriving)
    }

    // when: the transition ends
    coordinator?.end(from: leaving, to: arriving)

    // then: the page that came in is hidden
    expect(arrivingRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    expect(leaving.viewAppearance.value) == .viewDidDisappear
  }

  func test_transition() {
    // given: a visible container view
    container.updateViewAppearance(to: .viewDidAppear)
    firstRecorder.reset()

    // when: begin a transition
    coordinator.begin(from: first, to: second)

    // then: the pages start disappearing and appearing
    expect(coordinator.isIdle) == false
    expect(firstRecorder.events) == [.viewWillDisappear]
    expect(secondRecorder.events) == [.viewWillAppear]

    // when: the transition ends
    coordinator.end(from: first, to: second)

    // then: they finish disappearing and appearing
    expect(coordinator.isIdle) == true
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_transition_hiddenContainer() {
    // given: a hidden container view

    // when: a transition begins and ends
    coordinator.begin(from: first, to: second)
    coordinator.end(from: first, to: second)

    // then: the pages get nothing
    expect(firstRecorder.events) == []
    expect(secondRecorder.events) == []

    // when: the container view appears
    container.updateViewAppearance(to: .viewWillAppear)
    container.updateViewAppearance(to: .viewDidAppear)

    // then: only the shown page appears
    expect(firstRecorder.events) == []
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_transition_containerAppears() {
    // given: a hidden container view with a transition
    coordinator.begin(from: first, to: second)

    // when: the container view appears during the transition
    container.updateViewAppearance(to: .viewWillAppear)
    container.updateViewAppearance(to: .viewDidAppear)

    // then: the arriving page waits for the transition to finish appearing
    expect(firstRecorder.events) == []
    expect(secondRecorder.events) == [.viewWillAppear]

    // when: the transition ends
    coordinator.end(from: first, to: second)

    // then: the page appears
    expect(firstRecorder.events) == []
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_transition_endsWhileContainerDisappears() {
    // given: a visible container view with a transition
    container.updateViewAppearance(to: .viewDidAppear)
    firstRecorder.reset()
    coordinator.begin(from: first, to: second)

    // when: the container view starts disappearing, then the transition ends
    container.updateViewAppearance(to: .viewWillDisappear)
    coordinator.end(from: first, to: second)

    // then: the shown page waits for the container view to disappear
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewWillDisappear]

    // when: the container view appears again instead, as when a swipe back is cancelled
    container.updateViewAppearance(to: .viewWillAppear)
    container.updateViewAppearance(to: .viewDidAppear)

    // then: the page appears again
    expect(secondRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewWillAppear, .viewDidAppear]
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
  }

  func test_transition_containerDisappears() {
    // given: a visible container view with a transition
    container.updateViewAppearance(to: .viewDidAppear)
    firstRecorder.reset()
    coordinator.begin(from: first, to: second)

    // when: the container view disappears during the transition
    container.updateViewAppearance(to: .viewWillDisappear)
    container.updateViewAppearance(to: .viewDidDisappear)

    // then: both pages disappear
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]

    // when: the transition ends
    coordinator.end(from: first, to: second)

    // then: they get nothing more
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_reversedTransition() {
    // given: a visible container view with a transition
    container.updateViewAppearance(to: .viewDidAppear)
    firstRecorder.reset()
    coordinator.begin(from: first, to: second)

    // when: a second transition turns it around, and the second transition ends first
    coordinator.begin(from: second, to: first)
    coordinator.end(from: second, to: first)

    // then: the pages wait for the first transition
    expect(firstRecorder.events) == [.viewWillDisappear, .viewWillAppear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewWillDisappear]

    // when: the first transition ends
    coordinator.end(from: first, to: second)

    // then: the pages end where the latest transition moved them
    expect(firstRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    expect(coordinator.isIdle) == true
  }

  func test_transition_startedByEarlierContainerObserver() {
    // given: a visible container view, whose first observer changes the page as the container view starts disappearing
    let container = TestView()
    let arriving = TestView()
    let leaving = TestView()
    var coordinator: RouterPageAppearanceCoordinator?
    let observation = container.viewAppearance.observe {
      if $0 == .viewWillDisappear {
        coordinator?.begin(from: leaving, to: arriving)
        coordinator?.end(from: leaving, to: arriving)
      }
    }
    coordinator = RouterPageAppearanceCoordinator(container: container, page: leaving)
    container.updateViewAppearance(to: .viewDidAppear)
    let arrivingRecorder = AppearanceRecorder(arriving)

    // when: the container view disappears
    container.updateViewAppearance(to: .viewDidDisappear)

    // then: the page that came in never appeared
    expect(arrivingRecorder.events) == []
    expect(leaving.viewAppearance.value) == .viewDidDisappear
    _ = observation
  }

  func test_transition_containerDisappears_order() {
    for _ in 0 ..< 50 {
      // given: a visible container view with a transition
      let container = TestView()
      let leaving = TestView()
      let arriving = TestView()
      let coordinator = RouterPageAppearanceCoordinator(container: container, page: leaving)
      container.updateViewAppearance(to: .viewDidAppear)
      coordinator.begin(from: leaving, to: arriving)
      var names: [String] = []
      let leavingObservation = leaving.viewAppearance.observe {
        if $0 == .viewDidDisappear {
          names.append("leaving")
        }
      }
      let arrivingObservation = arriving.viewAppearance.observe {
        if $0 == .viewDidDisappear {
          names.append("arriving")
        }
      }

      // when: the container view disappears
      container.updateViewAppearance(to: .viewDidDisappear)

      // then: the leaving page gets its event first
      expect(names) == ["leaving", "arriving"]
      _ = (leavingObservation, arrivingObservation)
    }
  }

  func test_overlappingTransitions_containerDisappears_order() {
    for _ in 0 ..< 50 {
      // given: a visible container view with two overlapping transitions, so two pages are leaving
      let container = TestView()
      let pages = [TestView(), TestView(), TestView()]
      let coordinator = RouterPageAppearanceCoordinator(container: container, page: pages[0])
      container.updateViewAppearance(to: .viewDidAppear)
      coordinator.begin(from: pages[0], to: pages[1])
      coordinator.begin(from: pages[1], to: pages[2])
      var indexes: [Int] = []
      let observations = pages.enumerated().map { index, page in
        page.viewAppearance.observe {
          if $0 == .viewDidDisappear {
            indexes.append(index)
          }
        }
      }

      // when: the container view disappears
      container.updateViewAppearance(to: .viewDidDisappear)

      // then: the pages get their events in the order that they came in
      expect(indexes) == [0, 1, 2]
      _ = observations
    }
  }

  func test_transition_startedByLeavingPage() {
    // given: a visible container view, whose first page goes back as soon as another page replaces it
    container.updateViewAppearance(to: .viewDidAppear)
    var didGoBack = false
    let observation = first.viewAppearance.observe { [unowned self] in // swiftlint:disable:this unowned_variable_capture
      if $0 == .viewWillDisappear, !didGoBack {
        didGoBack = true
        self.coordinator.begin(from: self.second, to: self.first)
        self.coordinator.end(from: self.second, to: self.first)
      }
    }

    // when: a transition to the other page begins and ends
    coordinator.begin(from: first, to: second)
    coordinator.end(from: first, to: second)

    // then: the first page is shown, and the other page is hidden
    expect(first.viewAppearance.value) == .viewDidAppear
    expect(second.viewAppearance.value) == .viewDidDisappear
    expect(coordinator.isIdle) == true
    _ = observation
  }

  func test_replace_withAPageThatATransitionMoves() {
    // given: a visible container view with two transitions, whose second one ends
    container.updateViewAppearance(to: .viewDidAppear)
    let third = TestView()
    coordinator.begin(from: first, to: second)
    coordinator.begin(from: second, to: third)
    coordinator.end(from: second, to: third)

    // when: replace the shown page with the first page, then the first transition ends
    coordinator.replace(third, with: first)
    coordinator.end(from: first, to: second)

    // then: the first page is shown
    expect(first.viewAppearance.value) == .viewDidAppear
    expect(third.viewAppearance.value) == .viewDidDisappear
    expect(coordinator.isIdle) == true
  }

  func test_replace() {
    // given: a visible container view
    container.updateViewAppearance(to: .viewDidAppear)
    firstRecorder.reset()

    // when: replace its page
    coordinator.replace(first, with: second)

    // then: the old page disappears and the new one appears
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]

    // when: the container view disappears
    container.updateViewAppearance(to: .viewDidDisappear)

    // then: only the new page disappears
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_end_withoutBegin() {
    // given: pages with no transition
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: end a transition
    coordinator.end(from: first, to: second)

    // then: it asserts, and leaves the pages alone
    expect(assertionMessages) == Array(repeating: "ending a transition that didn't begin", count: 2)
    expect(firstRecorder.events) == []
    expect(secondRecorder.events) == []
  }
}
