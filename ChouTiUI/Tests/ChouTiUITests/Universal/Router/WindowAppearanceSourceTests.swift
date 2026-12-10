//
//  WindowAppearanceSourceTests.swift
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
class WindowAppearanceSourceTests: XCTestCase {

  func test_initialState() {
    // given: a view in a window, and a view that isn't
    let viewInWindow = View()
    let window = RouterTestWindow(view: viewInWindow)
    defer { window.close() }
    let viewOutsideWindow = View()

    // when: make a source for each
    let sourceInWindow = WindowAppearanceSource(view: viewInWindow)
    let sourceOutsideWindow = WindowAppearanceSource(view: viewOutsideWindow)

    // then: each sends its current state first
    expect(events(of: sourceInWindow) {}) == [.viewDidAppear]
    expect(events(of: sourceOutsideWindow) {}) == [.viewDidDisappear]
  }

  func test_entersAndLeavesWindow() {
    // given: a source for a view in a container that isn't in a window
    let container = View()
    let view = View()
    container.addSubview(view)
    let source = WindowAppearanceSource(view: view)

    // when: the container enters a window
    let window = RouterTestWindow(view: container)
    defer { window.close() }

    // then: the view appears
    expect(events(of: source) {}) == [.viewDidAppear]

    // when: the view leaves the window, then enters it again
    let recorded = events(of: source) {
      view.removeFromSuperview()
      container.addSubview(view)
    }

    // then: it disappears and appears, with each pair in order
    expect(recorded) == [.viewDidAppear, .viewWillDisappear, .viewDidDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_movesBetweenWindows() {
    // given: a source for a view in a window
    let container = View()
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let view = View()
    container.addSubview(view)
    let source = WindowAppearanceSource(view: view)

    // when: the view moves to another window
    let otherContainer = View()
    let otherWindow = RouterTestWindow(view: otherContainer)
    defer { otherWindow.close() }
    let recorded = events(of: source) {
      otherContainer.addSubview(view)
    }

    // then: it stays appeared
    expect(recorded) == [.viewDidAppear]
  }

  func test_trackingView() throws {
    // given: a source for a view
    let view = View()
    var source: WindowAppearanceSource? = WindowAppearanceSource(view: view)

    // then: the view has a hidden tracking view with no size
    let trackingView = try view.subviews.compactMap { $0 as? WindowTrackingView }.first.unwrap()
    expect(trackingView.isHidden) == true
    expect(trackingView.frame.size) == .zero

    // when: the source goes away
    _ = source
    source = nil

    // then: the tracking view goes away too
    expect(view.subviews.contains { $0 is WindowTrackingView }) == false
  }

  /// The events a source sends: its current state, then the changes while the block runs.
  ///
  /// - Parameters:
  ///   - source: The source.
  ///   - block: The block that changes the source's view.
  /// - Returns: The events.
  private func events(of source: WindowAppearanceSource, during block: () -> Void) -> [RouterViewItemAppearance] {
    var events: [RouterViewItemAppearance] = []
    let cancellable = source.viewAppearancePublisher.sink { events.append($0) }
    block()
    cancellable.cancel()
    return events
  }
}
