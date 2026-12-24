//
//  NSWindow+EventsTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/23/26.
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

import ChouTiUI

@MainActor
class NSWindow_EventsTests: XCTestCase {

  // MARK: - Close

  func test_onWillClose() {
    // given: a window with a callback
    let window = makeWindow()
    var callCount = 0
    window.onWillClose { callCount += 1 }

    // when: the window closes
    window.close()

    // then: the callback is called once
    expect(callCount) == 1
  }

  func test_onWillClose_closeAgainInCallback() {
    // given: a window whose callback closes the window again
    let window = makeWindow()
    var notificationCount = 0
    let observer = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: nil) { _ in
      notificationCount += 1
    }
    defer {
      NotificationCenter.default.removeObserver(observer)
    }

    var callCount = 0
    var isClosingAfterClosingAgain: Bool?
    window.onWillClose { [weak window] in
      callCount += 1
      window?.close()
      isClosingAfterClosingAgain = window?.isClosing
    }

    // when: the window closes
    window.close()

    // then: the window reports the second close, but the callback isn't called again
    expect(notificationCount) == 2
    expect(callCount) == 1
    expect(isClosingAfterClosingAgain) == true
    expect(window.isClosing) == false
  }

  func test_isClosing() {
    // given: a window with two callbacks
    let window = makeWindow()
    var values: [Bool?] = []
    window.onWillClose { [weak window] in values.append(window?.isClosing) }
    window.onWillClose { [weak window] in values.append(window?.isClosing) }

    // then: it's not closing before it closes
    expect(window.isClosing) == false

    // when: the window closes
    window.close()

    // then: it's closing only while the callbacks are called
    expect(values) == [true, true]
    expect(window.isClosing) == false
  }

  func test_isClosing_lastCallbackCancelledWhileClosing() {
    // given: a window whose only callback cancels itself
    let window = makeWindow()
    var token: CancellableToken?
    var isClosing: Bool?
    token = window.onWillClose { [weak window] in
      token?.cancel()
      isClosing = window?.isClosing
    }

    // when: the window closes
    window.close()

    // then: it's still closing after the callback is cancelled
    expect(isClosing) == true
    expect(window.isClosing) == false
  }

  func test_isClosing_withoutWillCloseCallbacks_isFalseWhileClosing() {
    // given: a window without a will close callback
    let window = makeWindow()
    var isClosing: Bool?
    let observer = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: nil) { [weak window] _ in
      MainActor.assumeIsolated {
        isClosing = window?.isClosing
      }
    }
    defer {
      NotificationCenter.default.removeObserver(observer)
    }

    // when: the window closes
    window.close()

    // then: it's not reported as closing
    expect(isClosing) == false
  }

  // MARK: - Key Window

  func test_onKeyChanged() {
    // given: a window with a callback
    let window = makeWindow()
    var values: [Bool] = []
    window.onKeyChanged { values.append($0) }

    // when: the window becomes key
    window.isKeyWindow = true
    window.becomeKey()

    // then: the callback gets true
    expect(values) == [true]

    // when: the window resigns key
    window.isKeyWindow = false
    window.resignKey()

    // then: the callback gets false
    expect(values) == [true, false]
  }

  func test_onKeyChanged_windowNotKeyYetWhenItBecomesKey() {
    // given: a window that isn't the key window
    let window = makeWindow()
    var values: [Bool] = []
    window.onKeyChanged { values.append($0) }

    // when: it reports that it became key before `isKeyWindow` is true
    window.becomeKey()

    // then: the callback isn't called
    expect(values) == []

    // when: the app becomes active after `isKeyWindow` is true
    window.isKeyWindow = true
    postAppDidBecomeActive()

    // then: the callback is called once with true
    expect(values) == [true]
  }

  func test_onKeyChanged_appBecomesActive_withoutChange() {
    // given: a key window and another window
    let keyWindow = makeWindow()
    keyWindow.isKeyWindow = true
    let otherWindow = makeWindow()
    var callCount = 0
    keyWindow.onKeyChanged { _ in callCount += 1 }
    otherWindow.onKeyChanged { _ in callCount += 1 }

    // when: the app becomes active
    postAppDidBecomeActive()

    // then: no callback is called
    expect(callCount) == 0
  }

  func test_onKeyChanged_changedInEarlierCallback_doesNotRepeatValue() {
    // given: a window whose first callback makes it resign key, then become key again
    let window = makeWindow()
    var values1: [Bool] = []
    var values2: [Bool] = []
    window.onKeyChanged { [weak window] isKey in
      values1.append(isKey)
      if let window, values1.count < 3 {
        self.setKey(!isKey, window)
      }
    }
    window.onKeyChanged { values2.append($0) }

    // when: the window becomes key
    setKey(true, window)

    // then: the first callback gets every change, and the second one gets the final value once
    expect(values1) == [true, false, true]
    expect(values2) == [true]
  }

  func test_onKeyChanged_changedBackInEarlierCallback() {
    // given: a window whose first callback makes it resign key
    let window = makeWindow()
    var values1: [Bool] = []
    var values2: [Bool] = []
    window.onKeyChanged { [weak window] isKey in
      values1.append(isKey)
      if let window, isKey {
        self.setKey(false, window)
      }
    }
    window.onKeyChanged { values2.append($0) }

    // when: the window becomes key
    setKey(true, window)

    // then: the second callback isn't called, since the window isn't key again when its turn comes
    expect(values1) == [true, false]
    expect(values2) == []
  }

  func test_onKeyChanged_callImmediately() {
    // given: a key window and another window
    let keyWindow = makeWindow()
    keyWindow.isKeyWindow = true
    let otherWindow = makeWindow()
    var values: [Bool] = []

    // when: adding callbacks to call immediately
    keyWindow.onKeyChanged(callImmediately: true) { values.append($0) }
    otherWindow.onKeyChanged(callImmediately: true) { values.append($0) }

    // then: they are called with the current values
    expect(values) == [true, false]

    // when: adding a callback without calling it immediately
    keyWindow.onKeyChanged { values.append($0) }

    // then: it isn't called
    expect(values) == [true, false]

    // when: the app becomes active
    postAppDidBecomeActive()

    // then: no callback is called again with the same value
    expect(values) == [true, false]
  }

  // MARK: - Main Window

  func test_onMainChanged() {
    // given: a window with a callback
    let window = makeWindow()
    var values: [Bool] = []
    window.onMainChanged { values.append($0) }

    // when: the window becomes main
    window.isMainWindow = true
    window.becomeMain()

    // then: the callback gets true
    expect(values) == [true]

    // when: the window resigns main
    window.isMainWindow = false
    window.resignMain()

    // then: the callback gets false
    expect(values) == [true, false]
  }

  func test_onMainChanged_withoutChange() {
    // given: a main window with a callback
    let window = makeWindow()
    window.isMainWindow = true
    var callCount = 0
    window.onMainChanged { _ in callCount += 1 }

    // when: the window reports that it became main again
    window.becomeMain()

    // then: the callback isn't called
    expect(callCount) == 0
  }

  func test_onMainChanged_windowNotMainYetWhenItBecomesMain() {
    // given: a window that isn't the main window
    let window = makeWindow()
    var values: [Bool] = []
    window.onMainChanged { values.append($0) }

    // when: it reports that it became main before `isMainWindow` is true
    window.becomeMain()

    // then: the callback isn't called
    expect(values) == []

    // when: the app becomes active after `isMainWindow` is true
    window.isMainWindow = true
    postAppDidBecomeActive()

    // then: the callback is called once with true
    expect(values) == [true]
  }

  func test_onMainChanged_appBecomesActive_withoutChange() {
    // given: a main window and another window
    let mainWindow = makeWindow()
    mainWindow.isMainWindow = true
    let otherWindow = makeWindow()
    var callCount = 0
    mainWindow.onMainChanged { _ in callCount += 1 }
    otherWindow.onMainChanged { _ in callCount += 1 }

    // when: the app becomes active
    postAppDidBecomeActive()

    // then: no callback is called
    expect(callCount) == 0
  }

  func test_onMainChanged_otherWindowBecomesMainInEarlierCallback() {
    // given: a window whose first callback makes another window main
    let window = makeWindow()
    let otherWindow = makeWindow()
    var values1: [Bool] = []
    var values2: [Bool] = []
    var otherValues: [Bool] = []
    window.onMainChanged { [weak window] isMain in
      values1.append(isMain)
      if let window, isMain {
        self.setMain(false, window)
        self.setMain(true, otherWindow)
      }
    }
    window.onMainChanged { values2.append($0) }
    otherWindow.onMainChanged { otherValues.append($0) }

    // when: the window becomes main
    setMain(true, window)

    // then: the second callback isn't called, since the window isn't main again when its turn comes
    expect(values1) == [true, false]
    expect(values2) == []
    expect(otherValues) == [true]
  }

  func test_onMainChanged_callImmediately() {
    // given: a main window and another window
    let mainWindow = makeWindow()
    mainWindow.isMainWindow = true
    let otherWindow = makeWindow()
    var values: [Bool] = []

    // when: adding callbacks to call immediately
    mainWindow.onMainChanged(callImmediately: true) { values.append($0) }
    otherWindow.onMainChanged(callImmediately: true) { values.append($0) }

    // then: they are called with the current values
    expect(values) == [true, false]

    // when: adding a callback without calling it immediately
    mainWindow.onMainChanged { values.append($0) }

    // then: it isn't called
    expect(values) == [true, false]

    // when: the main window resigns main
    setMain(false, mainWindow)

    // then: both of its callbacks are called
    expect(values) == [true, false, false, false]
  }

  // MARK: - Full Screen

  func test_onFullScreenMode() {
    // given: a window with a callback for each phase
    let window = makeWindow()
    var calls: [String] = []
    window.onFullScreenModeWillChange { calls.append("will \($0)") }
    window.onFullScreenModeChanged { calls.append("did \($0)") }

    // when: the window enters full screen
    post(NSWindow.willEnterFullScreenNotification, window)
    post(NSWindow.didEnterFullScreenNotification, window)

    // then: each callback is called once with true
    expect(calls) == ["will true", "did true"]

    // when: the window exits full screen
    calls = []
    post(NSWindow.willExitFullScreenNotification, window)
    post(NSWindow.didExitFullScreenNotification, window)

    // then: each callback is called once with false
    expect(calls) == ["will false", "did false"]
  }

  func test_onFullScreenMode_cancelOnePhase() {
    // given: a window with a callback for each phase
    let window = makeWindow()
    var calls: [String] = []
    let willChangeToken = window.onFullScreenModeWillChange { calls.append("will \($0)") }
    window.onFullScreenModeChanged { calls.append("did \($0)") }

    // when: the window enters full screen after one callback is cancelled
    willChangeToken.cancel()
    post(NSWindow.willEnterFullScreenNotification, window)
    post(NSWindow.didEnterFullScreenNotification, window)

    // then: the other callback is still called
    expect(calls) == ["did true"]
  }

  // MARK: - Move

  func test_onWillMove() {
    // given: a window with a callback
    let window = makeWindow()
    var frames: [CGRect] = []
    window.onWillMove { frames.append($0) }

    // when: the window is about to move
    post(NSWindow.willMoveNotification, window)

    // then: the callback gets the frame before the move
    expect(frames) == [CGRect(x: 0, y: 0, width: 500, height: 500)]
  }

  func test_onMoved() {
    // given: a window with a callback
    let window = makeWindow()
    var frames: [CGRect] = []
    window.onMoved { frames.append($0) }

    // when: the window moves
    window.setFrameOrigin(CGPoint(x: 50, y: 60))

    // then: the callback gets the new frame
    expect(frames) == [CGRect(x: 50, y: 60, width: 500, height: 500)]
  }

  // MARK: - Resize

  func test_onWillStartLiveResize_onDidEndLiveResize() {
    // given: a window with a callback for the start and the end of a live resize
    let window = makeWindow()
    var willStartSizes: [CGSize] = []
    var didEndSizes: [CGSize] = []
    window.onWillStartLiveResize { willStartSizes.append($0) }
    window.onDidEndLiveResize { didEndSizes.append($0) }

    // when: a live resize starts
    post(NSWindow.willStartLiveResizeNotification, window)

    // then: the start callback gets the size before the resize
    expect(willStartSizes) == [CGSize(width: 500, height: 500)]
    expect(didEndSizes) == []

    // when: the live resize changes the size, then ends
    window.setContentSize(CGSize(width: 300, height: 200))
    post(NSWindow.didEndLiveResizeNotification, window)

    // then: the end callback gets the size after the resize
    expect(willStartSizes) == [CGSize(width: 500, height: 500)]
    expect(didEndSizes) == [CGSize(width: 300, height: 200)]
  }

  func test_onWillStartLiveResize_onDidEndLiveResize_notLiveResize() {
    // given: a window with a callback for the start and the end of a live resize
    let window = makeWindow()
    var callCount = 0
    window.onWillStartLiveResize { _ in callCount += 1 }
    window.onDidEndLiveResize { _ in callCount += 1 }

    // when: the window resizes without a live resize
    window.setContentSize(CGSize(width: 300, height: 200))

    // then: no callback is called
    expect(callCount) == 0
  }

  func test_onResized() {
    // given: a window with a callback
    let window = makeWindow()
    var sizes: [CGSize] = []
    window.onResized { sizes.append($0) }

    // when: the window resizes
    window.setContentSize(CGSize(width: 300, height: 200))

    // then: the callback gets the new size
    expect(sizes) == [CGSize(width: 300, height: 200)]
  }

  // MARK: - Frame

  func test_onFrameChanged() {
    // given: a window with a callback
    let window = makeWindow()
    var frames: [CGRect] = []
    window.onFrameChanged { frames.append($0) }

    // when: the window moves
    window.setFrameOrigin(CGPoint(x: 50, y: 60))

    // then: the callback gets the new frame
    expect(frames) == [CGRect(x: 50, y: 60, width: 500, height: 500)]

    // when: the window resizes in place
    frames = []
    window.setFrame(CGRect(x: 50, y: 60, width: 300, height: 200), display: false)

    // then: the callback gets the new frame
    expect(frames) == [CGRect(x: 50, y: 60, width: 300, height: 200)]
  }

  func test_onFrameChanged_moveAndResizeInOneChange_callsOnce() {
    // given: a window with a callback for each kind of frame change
    let window = makeWindow()
    var frames: [CGRect] = []
    var movedFrames: [CGRect] = []
    var sizes: [CGSize] = []
    window.onFrameChanged { frames.append($0) }
    window.onMoved { movedFrames.append($0) }
    window.onResized { sizes.append($0) }

    // when: one change moves and resizes the window
    window.setFrame(CGRect(x: 50, y: 60, width: 300, height: 200), display: false)

    // then: AppKit reports only the resize
    expect(frames) == [CGRect(x: 50, y: 60, width: 300, height: 200)]
    expect(sizes) == [CGSize(width: 300, height: 200)]
    expect(movedFrames) == []
  }

  func test_onFrameChanged_moveAndResizeBothReported_callsTwice() {
    // given: a window with a callback
    let window = makeWindow()
    var frames: [CGRect] = []
    window.onFrameChanged { frames.append($0) }

    // when: the window reports both a move and a resize
    post(NSWindow.didMoveNotification, window)
    post(NSWindow.didResizeNotification, window)

    // then: the callback is called for each, with the same frame
    expect(frames) == [window.frame, window.frame]
  }

  func test_onFrameChanged_calledInOrderWithOtherCallbacks() {
    // given: a window with callbacks for frame changes between callbacks for moves and resizes
    let window = makeWindow()
    var calls: [String] = []
    window.onMoved { _ in calls.append("moved 1") }
    window.onResized { _ in calls.append("resized 1") }
    window.onFrameChanged { _ in calls.append("frame") }
    window.onMoved { _ in calls.append("moved 2") }
    window.onResized { _ in calls.append("resized 2") }

    // when: the window moves
    window.setFrameOrigin(CGPoint(x: 50, y: 60))

    // then: the callbacks are called in the order they were added
    expect(calls) == ["moved 1", "frame", "moved 2"]

    // when: the window resizes
    calls = []
    window.setContentSize(CGSize(width: 300, height: 200))

    // then: the callbacks are called in the order they were added
    expect(calls) == ["resized 1", "frame", "resized 2"]
  }

  // MARK: - Miniaturize

  func test_onMiniaturize() {
    // given: a window with a callback for each phase
    let window = makeWindow()
    var calls: [String] = []
    window.onWillMiniaturize { calls.append("will miniaturize") }
    window.onMiniaturized { calls.append("miniaturized") }
    window.onDeminiaturized { calls.append("deminiaturized") }

    // when: the window miniaturizes
    post(NSWindow.willMiniaturizeNotification, window)
    post(NSWindow.didMiniaturizeNotification, window)

    // then: only the callbacks for miniaturizing are called
    expect(calls) == ["will miniaturize", "miniaturized"]

    // when: the window deminiaturizes
    calls = []
    post(NSWindow.didDeminiaturizeNotification, window)

    // then: only the callback for deminiaturizing is called
    expect(calls) == ["deminiaturized"]
  }

  // MARK: - Occlusion State

  func test_onOcclusionStateChanged() {
    // given: a window with a callback
    let window = OcclusionWindow()
    var states: [NSWindow.OcclusionState] = []
    window.onOcclusionStateChanged { states.append($0) }

    // when: the window becomes visible, then hidden
    window.state = .visible
    post(NSWindow.didChangeOcclusionStateNotification, window)
    window.state = []
    post(NSWindow.didChangeOcclusionStateNotification, window)

    // then: the callback gets both states
    expect(states) == [.visible, []]
  }

  // MARK: - Screen

  func test_onScreenChanged() {
    // given: a window with a callback
    let window = makeWindow()
    var callCount = 0
    window.onScreenChanged { callCount += 1 }

    // when: the window changes screen
    post(NSWindow.didChangeScreenNotification, window)

    // then: the callback is called
    expect(callCount) == 1
  }

  // MARK: - Every Event

  func test_callOrder() {
    for event in Self.events {
      // given: a window with three callbacks
      let window = makeWindow()
      var calls: [Int] = []
      for index in 1 ... 3 {
        event.addCallback(window) { calls.append(index) }
      }

      // when: the event happens
      post(event, window)

      // then: the callbacks are called in the order they were added
      expect(calls, event.name) == [1, 2, 3]
    }
  }

  func test_otherWindow() {
    for event in Self.events {
      // given: two windows with a callback each
      let window1 = makeWindow()
      let window2 = makeWindow()
      var calls: [Int] = []
      event.addCallback(window1) { calls.append(1) }
      event.addCallback(window2) { calls.append(2) }

      // when: the event happens in one window
      post(event, window2)

      // then: only its callback is called
      expect(calls, event.name) == [2]
    }
  }

  func test_token_notKept() {
    for event in Self.events {
      // given: a window with a callback whose token isn't kept
      let window = makeWindow()
      var callCount = 0
      weak var token: CancellableToken?
      autoreleasepool {
        token = event.addCallback(window) { callCount += 1 }
      }

      // then: the token is deallocated
      expect(token, event.name) == nil

      // when: the event happens twice
      post(event, window)
      post(event, window)

      // then: the callback is called each time
      expect(callCount, event.name) == 2
    }
  }

  func test_cancel_oneOfSeveral() {
    for event in Self.events {
      // given: a window with three callbacks
      let window = makeWindow()
      var calls: [Int] = []
      let tokens = (1 ... 3).map { index in
        event.addCallback(window) { calls.append(index) }
      }

      // when: the event happens after one callback is cancelled twice
      tokens[1].cancel()
      tokens[1].cancel()
      post(event, window)

      // then: the other callbacks are called
      expect(calls, event.name) == [1, 3]
    }
  }

  func test_cancel_last_thenAddAgain() {
    for event in Self.events {
      // given: a window whose only callback is cancelled
      let window = makeWindow()
      var calls: [Int] = []
      event.addCallback(window) { calls.append(1) }.cancel()

      // when: the event happens
      post(event, window)

      // then: the callback isn't called
      expect(calls, event.name) == []

      // when: the event happens after adding a callback again
      event.addCallback(window) { calls.append(2) }
      post(event, window)

      // then: the new callback is called once
      expect(calls, event.name) == [2]
    }
  }

  func test_cancel_last_addsAgainWhenReleased() {
    for event in Self.events {
      // given: a window whose only callback keeps an object that adds another callback when it's deallocated
      let window = makeWindow()
      var callCount = 0
      var newToken: CancellableToken?
      let token = autoreleasepool {
        let object = NSObject()
        object.onDeallocate {
          newToken = event.addCallback(window) { callCount += 1 }
        }
        return event.addCallback(window) { _ = object }
      }

      // when: the event happens after the callback is cancelled
      token.cancel()
      expect(newToken, event.name) != nil
      post(event, window)

      // then: the new callback is called once
      expect(callCount, event.name) == 1

      // when: the event happens after the new callback is cancelled too
      newToken?.cancel()
      post(event, window)

      // then: it isn't called again
      expect(callCount, event.name) == 1
    }
  }

  func test_cancel_inEarlierCallback() {
    for event in Self.events {
      // given: a window whose first callback cancels the second one
      let window = makeWindow()
      var calls: [Int] = []
      var token: CancellableToken?
      event.addCallback(window) {
        calls.append(1)
        token?.cancel()
      }
      token = event.addCallback(window) { calls.append(2) }

      // when: the event happens
      post(event, window)

      // then: the cancelled callback isn't called
      expect(calls, event.name) == [1]
    }
  }

  func test_cancel_allInFirstCallback() {
    for event in Self.events {
      // given: a window whose first callback cancels every callback
      let window = makeWindow()
      var calls: [Int] = []
      var tokens: [CancellableToken] = []
      tokens.append(event.addCallback(window) {
        calls.append(1)
        tokens.forEach { $0.cancel() }
      })
      tokens.append(event.addCallback(window) { calls.append(2) })

      // when: the event happens twice
      post(event, window)
      post(event, window)

      // then: only the first callback is called, for the first event
      expect(calls, event.name) == [1]
    }
  }

  func test_cancel_offMainThread_asserts() {
    for event in Self.events {
      // given: a window with two callbacks
      let window = makeWindow()
      nonisolated(unsafe) let token = event.addCallback(window) {}
      event.addCallback(window) {}
      var assertionMessages: [String] = []
      Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
        assertionMessages.append(message)
      }
      defer { Assert.resetTestAssertionFailureHandler() }

      // when: one callback is cancelled off the main thread
      let expectation = expectation(description: event.name)
      DispatchQueue.global().async {
        token.cancel()
        expectation.fulfill()
      }
      wait(for: [expectation], timeout: 5)

      // then: it asserts
      expect(Set(assertionMessages), event.name) == ["Should be on main thread. Message: \"\""]
    }
  }

  func test_addCallback_inCallback() {
    for event in Self.events {
      // given: a window whose callback adds another callback
      let window = makeWindow()
      var calls: [Int] = []
      var isAdded = false
      event.addCallback(window) { [weak window] in
        calls.append(1)
        if let window, !isAdded {
          isAdded = true
          event.addCallback(window) { calls.append(2) }
        }
      }

      // when: the event happens
      post(event, window)

      // then: the new callback isn't called for this event
      expect(calls, event.name) == [1]

      // when: the event happens again
      calls = []
      post(event, window)

      // then: both callbacks are called
      expect(calls, event.name) == [1, 2]
    }
  }

  func test_changeInCallback_laterCallbackGetsCurrentValue() {
    // given: a window whose first callback moves the window again
    let window = makeWindow()
    var origins: [CGPoint] = []
    var isMovedAgain = false
    window.onMoved { [weak window] _ in
      if !isMovedAgain {
        isMovedAgain = true
        window?.setFrameOrigin(CGPoint(x: 70, y: 80))
      }
    }
    window.onMoved { origins.append($0.origin) }

    // when: the window moves
    window.setFrameOrigin(CGPoint(x: 50, y: 60))

    // then: the second callback gets the latest frame for both moves
    expect(origins) == [CGPoint(x: 70, y: 80), CGPoint(x: 70, y: 80)]
  }

  // MARK: - Deallocation

  func test_callbackCancelsItself_isDeallocated() {
    for event in Self.events {
      // given: a window with a callback that captures the window and its own token
      weak var weakWindow: NSWindow?
      weak var weakToken: CancellableToken?
      weak var weakObject: NSObject?
      var callCount = 0
      autoreleasepool {
        let window = makeWindow()
        weakWindow = window
        let object = NSObject()
        weakObject = object
        var token: CancellableToken?
        token = event.addCallback(window) {
          callCount += 1
          token?.cancel()
          _ = (window, object)
        }
        weakToken = token

        // when: the event happens twice, and the callback cancels itself the first time
        post(event, window)
        post(event, window)
      }

      // then: the callback is called once, and everything is deallocated
      expect(callCount, event.name) == 1
      expect(weakToken, event.name) == nil
      expect(weakObject, event.name) == nil
      expect(weakWindow, event.name) == nil
    }
  }

  func test_windowDeallocated_callbackCapturesItsToken() {
    for event in Self.events {
      // given: a window with a callback that captures its own token
      weak var weakToken: CancellableToken?
      weak var weakObject: NSObject?
      autoreleasepool {
        let window = makeWindow()
        let object = NSObject()
        weakObject = object
        var token: CancellableToken?
        token = event.addCallback(window) {
          token?.cancel()
          _ = object
        }
        weakToken = token

        // when: the window is released, with the callback still added
      }

      // then: the callback and its token are deallocated
      expect(weakToken, event.name) == nil
      expect(weakObject, event.name) == nil
    }
  }

  func test_windowDeallocated_withCallbacks() {
    for event in Self.events {
      // given: a window with a callback that keeps an object
      weak var weakWindow: NSWindow?
      weak var weakObject: NSObject?
      var token: CancellableToken?
      autoreleasepool {
        let window = makeWindow()
        weakWindow = window
        let object = NSObject()
        weakObject = object

        // when: the window is released, with the callback still added
        event.addCallback(window) { _ = object }
        token = event.addCallback(window) {}
      }

      // then: the window and the callback are deallocated
      expect(weakWindow, event.name) == nil
      expect(weakObject, event.name) == nil

      // then: cancelling afterwards does nothing
      token?.cancel()
    }
  }

  func test_windowDeallocated_withoutCallbacksLeft() {
    for event in Self.events {
      // given: a window whose only callback is cancelled
      weak var weakWindow: NSWindow?
      autoreleasepool {
        let window = makeWindow()
        weakWindow = window

        // when: the window is released
        event.addCallback(window) {}.cancel()
      }

      // then: the window is deallocated
      expect(weakWindow, event.name) == nil
    }
  }

  // MARK: - Helpers

  /// A window event, with one of the notifications that report it.
  private struct Event {

    let name: String
    let notification: Notification.Name

    /// Adds a callback for the event to a window.
    let add: @MainActor (_ window: NSWindow, _ callback: @escaping () -> Void) -> CancellableToken

    @MainActor
    @discardableResult
    func addCallback(_ window: NSWindow, _ callback: @escaping () -> Void) -> CancellableToken {
      add(window, callback)
    }
  }

  private static let events: [Event] = [
    Event(name: "onWillClose", notification: NSWindow.willCloseNotification) { window, callback in window.onWillClose(block: callback) },
    Event(name: "onKeyChanged", notification: NSWindow.didBecomeKeyNotification) { window, callback in window.onKeyChanged { _ in callback() } },
    Event(name: "onMainChanged", notification: NSWindow.didBecomeMainNotification) { window, callback in window.onMainChanged { _ in callback() } },
    Event(name: "onFullScreenModeWillChange", notification: NSWindow.willEnterFullScreenNotification) { window, callback in window.onFullScreenModeWillChange { _ in callback() } },
    Event(name: "onFullScreenModeChanged", notification: NSWindow.didEnterFullScreenNotification) { window, callback in window.onFullScreenModeChanged { _ in callback() } },
    Event(name: "onWillMove", notification: NSWindow.willMoveNotification) { window, callback in window.onWillMove { _ in callback() } },
    Event(name: "onMoved", notification: NSWindow.didMoveNotification) { window, callback in window.onMoved { _ in callback() } },
    Event(name: "onWillStartLiveResize", notification: NSWindow.willStartLiveResizeNotification) { window, callback in window.onWillStartLiveResize { _ in callback() } },
    Event(name: "onResized", notification: NSWindow.didResizeNotification) { window, callback in window.onResized { _ in callback() } },
    Event(name: "onDidEndLiveResize", notification: NSWindow.didEndLiveResizeNotification) { window, callback in window.onDidEndLiveResize { _ in callback() } },
    Event(name: "onFrameChanged (move)", notification: NSWindow.didMoveNotification) { window, callback in window.onFrameChanged { _ in callback() } },
    Event(name: "onFrameChanged (resize)", notification: NSWindow.didResizeNotification) { window, callback in window.onFrameChanged { _ in callback() } },
    Event(name: "onWillMiniaturize", notification: NSWindow.willMiniaturizeNotification) { window, callback in window.onWillMiniaturize(block: callback) },
    Event(name: "onMiniaturized", notification: NSWindow.didMiniaturizeNotification) { window, callback in window.onMiniaturized(block: callback) },
    Event(name: "onDeminiaturized", notification: NSWindow.didDeminiaturizeNotification) { window, callback in window.onDeminiaturized(block: callback) },
    Event(name: "onOcclusionStateChanged", notification: NSWindow.didChangeOcclusionStateNotification) { window, callback in window.onOcclusionStateChanged { _ in callback() } },
    Event(name: "onScreenChanged", notification: NSWindow.didChangeScreenNotification) { window, callback in window.onScreenChanged(block: callback) },
  ]

  /// Posts an event's notification, after making the change that it reports.
  private func post(_ event: Event, _ window: StateWindow) {
    switch event.notification {
    case NSWindow.didBecomeKeyNotification:
      window.isKeyWindow.toggle()
    case NSWindow.didBecomeMainNotification:
      window.isMainWindow.toggle()
    default:
      break
    }
    post(event.notification, window)
  }

  /// Sets whether a window is the key window, then posts the notification that reports it.
  private func setKey(_ isKey: Bool, _ window: StateWindow) {
    window.isKeyWindow = isKey
    post(isKey ? NSWindow.didBecomeKeyNotification : NSWindow.didResignKeyNotification, window)
  }

  /// Sets whether a window is the main window, then posts the notification that reports it.
  private func setMain(_ isMain: Bool, _ window: StateWindow) {
    window.isMainWindow = isMain
    post(isMain ? NSWindow.didBecomeMainNotification : NSWindow.didResignMainNotification, window)
  }

  private func postAppDidBecomeActive() {
    NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApplication.shared)
  }

  private func makeWindow() -> StateWindow {
    let window = StateWindow(
      contentRect: CGRect(x: 0, y: 0, width: 500, height: 500),
      styleMask: [.closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false
    )
    window.isReleasedWhenClosed = false
    return window
  }

  private func post(_ name: Notification.Name, _ window: NSWindow) {
    NotificationCenter.default.post(name: name, object: window)
  }
}

/// A window with a key and main state to set.
private final class StateWindow: NSWindow {

  private var isKey = false
  private var isMain = false

  override var isKeyWindow: Bool {
    get { isKey }
    set { isKey = newValue }
  }

  override var isMainWindow: Bool {
    get { isMain }
    set { isMain = newValue }
  }
}

/// A window with an occlusion state to set.
private final class OcclusionWindow: NSWindow {

  var state: NSWindow.OcclusionState = []

  override var occlusionState: NSWindow.OcclusionState { state }
}

#endif
