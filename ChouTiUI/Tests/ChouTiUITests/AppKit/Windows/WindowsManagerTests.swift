//
//  WindowsManagerTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

#if canImport(AppKit)

import AppKit

import ChouTi

import ChouTiTest

@testable import ChouTiUI

class WindowsManagerTests: XCTestCase {

  private var manager: WindowsManager!
  private var assertionMessages: [String] = []
  private var activationToken: CancellableToken?

  override func setUp() {
    super.setUp()
    manager = WindowsManager()
    manager.leakCheckDelay = 0.05

    assertionMessages = []
    Assert.setTestAssertionFailureHandler { [weak self] message, _, _, _, _ in
      self?.assertionMessages.append(message)
    }

    // don't take the focus from other apps
    activationToken = NSApplication.shared.intercept(selector: #selector(NSApplication.activate(ignoringOtherApps:))) { (_, _, _: Bool, _) in }
  }

  override func tearDown() {
    // a test that expects assertions removes them
    expect(self.assertionMessages) == []

    activationToken?.cancel()
    activationToken = nil
    Assert.resetTestAssertionFailureHandler()
    manager = nil
    super.tearDown()
  }

  // MARK: - Show

  func test_show() {
    // given: two windows
    let window1 = makeWindow()
    let window2 = makeWindow()
    var completions: [String] = []

    // when: both are shown
    manager.show(window1) { completions.append("1 \($0)") }
    expect(completions) == ["1 true"]
    manager.show(window2) { completions.append("2 \($0)") }

    // then: both are visible and kept, and each completion is called once
    expect(completions) == ["1 true", "2 true"]
    expect(window1.isVisible) == true
    expect(window2.isVisible) == true
    expect(self.manager.isManaging(window1)) == true
    expect(self.manager.isManaging(window2)) == true

    // when: the first one closes
    window1.close()

    // then: only the second one is kept
    expect(self.manager.isManaging(window1)) == false
    expect(self.manager.isManaging(window2)) == true
    window2.close()
  }

  func test_show_openTransition() {
    // given: two windows with transitions
    let window1 = makeTransitionWindow()
    let window2 = makeTransitionWindow()
    var completions: [String] = []

    // when: both are shown
    manager.show(window1) { completions.append("1 \($0)") }
    manager.show(window2) { completions.append("2 \($0)") }

    // then: each completion is called after the transition of its window
    expect(completions) == []
    window2.finishOpening(isFinished: false)
    expect(completions) == ["2 false"]
    window1.finishOpening()
    expect(completions) == ["2 false", "1 true"]

    close(window1, window2)
  }

  func test_show_whileOpening() {
    // given: a window that's opening
    let window = makeTransitionWindow()
    var completions: [Int] = []
    manager.show(window) { _ in completions.append(1) }

    // when: it's shown again
    manager.show(window) { _ in completions.append(2) }

    // then: both completions are called when it's open
    expect(completions) == []
    window.finishOpening()
    expect(completions) == [1, 2]

    // when: it's shown again while it's open
    manager.show(window) { _ in completions.append(3) }

    // then: only the new completion is called
    expect(completions) == [1, 2, 3]

    close(window)
  }

  func test_show_whileClosing() {
    // given: a window that's closing
    let window = makeTransitionWindow()
    manager.showWindow(identifier: "a") { window }
    window.finishOpening()
    window.close()
    expect(window.state) == .closing

    // when: it's shown again
    var completionCount = 0
    manager.show(window) { _ in completionCount += 1 }
    window.finishOpening()

    // then: it's visible and kept with its identifier
    expect(completionCount) == 1
    expect(window.isVisible) == true
    expect(self.manager.isManaging(window)) == true
    expect(self.manager.showWindow(identifier: "a") {
      fail("the window exists")
      return self.makeWindow()
    }) === window

    // then: it isn't reported as a leak
    wait(timeout: 0.15)
    expect(self.assertionMessages) == []

    // when: it closes
    close(window)

    // then: it's released
    expect(self.manager.isManaging(window)) == false
  }

  func test_show_completionClosesWindow() {
    // given: a window, and a window with transitions
    let window = makeWindow()
    let transitionWindow = makeTransitionWindow()

    // when: their completions close them
    manager.show(window) { [weak window] _ in window?.close() }
    manager.show(transitionWindow) { [weak transitionWindow] _ in transitionWindow?.close() }
    transitionWindow.finishOpening()
    transitionWindow.finishClosing()

    // then: they're closed and released
    expect(window.isVisible) == false
    expect(self.manager.isManaging(window)) == false
    expect(transitionWindow.isVisible) == false
    expect(self.manager.isManaging(transitionWindow)) == false
  }

  func test_show_windowClosesWhenOrderedFront() {
    // given: a window that closes as soon as it's ordered front
    let window = ClosingWindow()

    // when: it's shown
    manager.show(window)

    // then: it isn't kept
    expect(window.isVisible) == false
    expect(self.manager.isManaging(window)) == false
  }

  func test_show_options() {
    // given: a window that records how it's shown
    let window = KeyWindow()

    // when: it's shown without making it key
    manager.show(window, makeKey: false, appActivation: .none)

    // then: it isn't asked to be the key window
    expect(window.makeKeyCount) == 0

    // when: it's shown again with the defaults, both ways
    manager.show(window)
    manager.showWindow(identifier: "a") { window }

    // then: it's asked to be the key window each time
    expect(window.makeKeyCount) == 2
    window.close()
  }

  // MARK: - Release

  func test_releaseOnClose() {
    // given: a shown window that nothing else holds
    weak var weakWindow: NSWindow?
    autoreleasepool {
      let window = makeWindow()
      weakWindow = window
      manager.show(window)
    }
    expect(weakWindow) != nil

    // when: it closes
    autoreleasepool {
      weakWindow?.close()
    }

    // then: it's deallocated
    expect(weakWindow).toEventually(beNil())
    wait(timeout: 0.1)
    expect(self.assertionMessages) == []
  }

  func test_releaseOnClose_releasedWhenClosedWindow() {
    // given: a window that AppKit releases when it closes, as it does by default
    weak var weakWindow: NSWindow?
    autoreleasepool {
      let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
      expect(window.isReleasedWhenClosed) == true
      weakWindow = window

      // when: it's shown
      manager.show(window)

      // then: only the manager releases it
      expect(window.isReleasedWhenClosed) == false
      window.close()
    }
    expect(weakWindow).toEventually(beNil())
  }

  func test_releaseOnClose_false() {
    // given: a window that's kept after it closes
    let window = makeWindow()
    manager.showWindow(identifier: "a", releaseOnClose: false) { window }

    // when: it closes
    window.close()

    // then: it's kept and not visible
    expect(self.manager.isManaging(window)) == true
    expect(window.isVisible) == false
    expect(self.manager.window(identifier: "a")) === window

    // when: it's shown again
    manager.showWindow(identifier: "a", releaseOnClose: false) {
      fail("the window exists")
      return self.makeWindow()
    }

    // then: it's visible
    expect(window.isVisible) == true
    expect(self.manager.isManaging(window)) == true
    window.close()
  }

  func test_releaseOnClose_latestShowWins() {
    // given: a window that's kept after it closes
    let window = makeWindow()
    manager.show(window, releaseOnClose: false)

    // when: it's shown again to release it, then closes
    manager.show(window, releaseOnClose: true)
    window.close()

    // then: it's released
    expect(self.manager.isManaging(window)) == false

    // when: it's shown to release it, then again to keep it, then closes
    manager.show(window, releaseOnClose: true)
    manager.show(window, releaseOnClose: false)
    window.close()

    // then: it's kept
    expect(self.manager.isManaging(window)) == true
  }

  // MARK: - Identifier

  func test_showWindow() {
    // given: a manager without windows
    expect(self.manager.window(identifier: "a")) == nil
    var makeCount = 0
    let makeWindow: () -> NSWindow = {
      makeCount += 1
      return self.makeWindow()
    }

    // when: windows are shown with two identifiers, one of them twice
    let window1 = manager.showWindow(identifier: "a", makeWindow: makeWindow)
    let window2 = manager.showWindow(identifier: "b", makeWindow: makeWindow)
    var completionCount = 0
    let window3 = manager.showWindow(identifier: "a", completion: { _ in completionCount += 1 }, makeWindow: makeWindow)

    // then: each identifier has one window
    expect(makeCount) == 2
    expect(window1) !== window2
    expect(window3) === window1
    expect(completionCount) == 1
    expect(self.manager.window(identifier: "a")) === window1
    expect(self.manager.window(identifier: "b")) === window2

    // when: the first window closes
    window1.close()

    // then: its identifier is free for a new window
    expect(self.manager.window(identifier: "a")) == nil
    let window4 = manager.showWindow(identifier: "a", makeWindow: makeWindow)
    expect(makeCount) == 3
    expect(window4) !== window1
    expect(self.manager.window(identifier: "a")) === window4

    window2.close()
    window4.close()
  }

  func test_showWindow_windowShownWithoutIdentifier() {
    // given: a window that's shown without an identifier
    let window = makeWindow()
    manager.show(window)

    // when: it's shown with an identifier, then without one
    manager.showWindow(identifier: "a") { window }
    manager.show(window)

    // then: it has the identifier
    expect(self.manager.window(identifier: "a")) === window
    window.close()
  }

  func test_findWindows_offMainThread_asserts() throws {
    // given: a manager and a window
    nonisolated(unsafe) let manager = try XCTUnwrap(manager)
    nonisolated(unsafe) let window = makeWindow()

    // when: windows are looked up off the main thread
    let expectation = expectation(description: "lookup")
    DispatchQueue.global().async {
      _ = manager.window(identifier: "a")
      _ = manager.isManaging(window)
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 5)

    // then: both assert
    let message = "Should be on main thread. Message: \"\""
    expect(self.assertionMessages) == [message, message]
    assertionMessages = []
  }

  // MARK: - Memory Leak

  func test_assertMemoryLeak() {
    // given: a window that something else holds
    let window = makeWindow()

    // when: it's shown without the check, and closes
    manager.show(window, assertMemoryLeak: false)
    window.close()
    wait(timeout: 0.15)

    // then: it doesn't assert
    expect(self.assertionMessages) == []

    // when: it's shown with the check, and closes
    manager.show(window)
    window.close()

    // then: it asserts
    expect(self.assertionMessages).toEventually(beEqual(to: ["the window should be deallocated after it's closed"]))
    assertionMessages = []
  }

  func test_assertMemoryLeak_shownAgain() {
    // given: two closed windows
    let window1 = makeWindow()
    let window2 = makeWindow()
    manager.show(window1)
    manager.show(window2)
    window1.close()
    window2.close()

    // when: they're shown again before the check, one of them without the manager
    manager.show(window1)
    window2.orderFront(nil)
    wait(timeout: 0.15)

    // then: it doesn't assert
    expect(self.assertionMessages) == []

    // when: they close
    window1.close()
    window2.close()

    // then: only the one that the manager shows is checked again
    expect(self.assertionMessages).toEventually(beEqual(to: ["the window should be deallocated after it's closed"]))
    assertionMessages = []
  }

  // MARK: - Managers

  func test_separateManagers() {
    // given: another manager
    let otherManager = WindowsManager()
    otherManager.leakCheckDelay = 0.05
    let window = makeWindow()

    // when: a window is shown with the first one
    manager.showWindow(identifier: "a") { window }

    // then: the other one doesn't have it
    expect(otherManager.isManaging(window)) == false
    expect(otherManager.window(identifier: "a")) == nil
    window.close()
  }

  // MARK: - Helpers

  private func makeWindow() -> NSWindow {
    NSWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled, .closable], backing: .buffered, defer: false)
  }

  private func makeTransitionWindow() -> TestTransitionWindow {
    TestTransitionWindow(contentRect: CGRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled, .closable], backing: .buffered, defer: false)
  }

  private func close(_ windows: TestTransitionWindow...) {
    for window in windows {
      window.close()
      window.finishClosing()
    }
  }
}

/// A window that closes as soon as it's ordered front.
private final class ClosingWindow: NSWindow {

  override func orderFront(_ sender: Any?) {
    super.orderFront(sender)
    close()
  }

  override func orderFrontRegardless() {
    super.orderFrontRegardless()
    close()
  }

  override func makeKeyAndOrderFront(_ sender: Any?) {
    super.makeKeyAndOrderFront(sender)
    close()
  }
}

/// A window that records when it's asked to be the key window.
private final class KeyWindow: NSWindow {

  private(set) var makeKeyCount = 0

  override var canBecomeKey: Bool { true }

  override func makeKey() {
    makeKeyCount += 1
  }

  override func makeKeyAndOrderFront(_ sender: Any?) {
    makeKeyCount += 1
    orderFront(sender)
  }
}

#endif
