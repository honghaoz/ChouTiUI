//
//  RouterContentViewTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/9/26.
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

import Combine

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class RouterContentViewTests: XCTestCase {

  func test_initialState() {
    // given: a content view that isn't in a window
    let contentView = RouterContentView()

    // then: it starts disappeared
    expect(events(of: contentView) {}) == [.viewDidDisappear]

    // when: it's added to a view in a window
    let container = View()
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    container.addSubview(contentView)

    // then: it's appeared
    expect(events(of: contentView) {}) == [.viewDidAppear]
  }

  func test_entersAndLeavesWindow() {
    // given: a content view in a container that isn't in a window
    let container = View()
    let contentView = RouterContentView()
    container.addSubview(contentView)

    // when: the container enters a window, then the content view leaves it and enters it again
    var window: RouterTestWindow?
    let recorded = events(of: contentView) {
      window = RouterTestWindow(view: container)
      contentView.removeFromSuperview()
      container.addSubview(contentView)
    }
    defer { window?.close() }

    // then: it appears, disappears and appears, with each pair in order
    expect(recorded) == [
      .viewDidDisappear,
      .viewWillAppear, .viewDidAppear,
      .viewWillDisappear, .viewDidDisappear,
      .viewWillAppear, .viewDidAppear,
    ]
  }

  func test_movesBetweenWindows() {
    // given: a content view in a window
    let container = View()
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let contentView = RouterContentView()
    container.addSubview(contentView)

    // when: it moves to another window
    let otherContainer = View()
    let otherWindow = RouterTestWindow(view: otherContainer)
    defer { otherWindow.close() }
    let recorded = events(of: contentView) {
      otherContainer.addSubview(contentView)
    }

    // then: it stays appeared
    expect(recorded) == [.viewDidAppear]
  }

  func test_subviewsMoveFirst() {
    // given: a content view with a nested subview, in a container that isn't in a window
    let container = View()
    let contentView = RouterContentView()
    container.addSubview(contentView)
    let subview = View()
    let nestedSubview = View()
    subview.addSubview(nestedSubview)
    contentView.addSubview(subview)

    var windowsOnEvents: [Bool] = []
    let cancellable = contentView.viewAppearancePublisher.dropFirst().sink { _ in
      windowsOnEvents.append(nestedSubview.window != nil)
    }
    defer { cancellable.cancel() }

    // when: the container enters a window
    let window = RouterTestWindow(view: container)
    defer { window.close() }

    // then: the nested subview is in the window when the content view appears
    expect(windowsOnEvents) == [true, true]

    // when: the content view leaves the window
    contentView.removeFromSuperview()

    // then: the nested subview is out of the window when the content view disappears
    expect(windowsOnEvents) == [true, true, false, false]
  }

  /// The events a content view sends: its current state, then the changes while the block runs.
  ///
  /// - Parameters:
  ///   - contentView: The content view.
  ///   - block: The block that changes where the content view is.
  /// - Returns: The events.
  private func events(of contentView: RouterContentView, during block: () -> Void) -> [RouterViewItemAppearance] {
    var events: [RouterViewItemAppearance] = []
    let cancellable = contentView.viewAppearancePublisher.sink { events.append($0) }
    block()
    cancellable.cancel()
    return events
  }
}
