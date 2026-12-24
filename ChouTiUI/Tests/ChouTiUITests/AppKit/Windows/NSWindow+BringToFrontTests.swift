//
//  NSWindow+BringToFrontTests.swift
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

class NSWindow_BringToFrontTests: XCTestCase {

  func test_bringToFront() {
    // given: a window that isn't shown
    let window = OrderWindow()

    // when: it's brought to the front
    window.bringToFront(appActivation: .none)
    defer {
      window.close()
    }

    // then: it's visible and asked to be the key window
    expect(window.isVisible) == true
    expect(window.makeKeyCount) == 1
  }

  func test_bringToFront_notKey() {
    // given: a window, and a window that can't be the key window
    let window = OrderWindow()
    let nonKeyWindow = OrderWindow()
    nonKeyWindow.canBeKey = false
    defer {
      window.close()
      nonKeyWindow.close()
    }

    // when: they're brought to the front, the first one without making it key
    window.bringToFront(makeKey: false, appActivation: .none)
    nonKeyWindow.bringToFront(makeKey: true, appActivation: .none)

    // then: both are visible, and none is asked to be the key window
    expect(window.isVisible) == true
    expect(window.makeKeyCount) == 0
    expect(nonKeyWindow.isVisible) == true
    expect(nonKeyWindow.makeKeyCount) == 0
  }

  func test_bringToFront_appActivation() {
    // given: an app that records its activations and doesn't activate
    var activations: [Bool] = []
    let token = NSApplication.shared.intercept(selector: #selector(NSApplication.activate(ignoringOtherApps:))) { (_, _, ignoringOtherApps: Bool, _) in
      activations.append(ignoringOtherApps)
    }
    defer {
      token.cancel()
    }
    let window = OrderWindow()
    defer {
      window.close()
    }

    // when: the window is brought to the front with each activation
    // then: the app is activated as asked
    window.bringToFront(appActivation: .none)
    expect(activations) == []

    window.bringToFront(appActivation: .ifNoOtherAppIsActive)
    expect(activations) == [false]

    window.bringToFront(appActivation: .always)
    expect(activations) == [false, true]
  }

  func test_bringToFront_alpha() {
    for (alpha, expected) in [(0, 1), (0.001, 0.001), (0.5, 0.5), (1, 1)] as [(CGFloat, CGFloat)] {
      // given: a window with an alpha
      let window = OrderWindow()
      window.alphaValue = alpha
      let alphaBefore = window.alphaValue

      // when: it's brought to the front
      window.bringToFront(appActivation: .none)

      // then: only a fully transparent window changes its alpha
      expect(window.alphaValue) == (alpha == 0 ? expected : alphaBefore)
      window.close()
    }
  }
}

/// A window that records when it's asked to be the key window.
private final class OrderWindow: NSWindow {

  var canBeKey = true
  private(set) var makeKeyCount = 0

  init() {
    super.init(contentRect: CGRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled, .closable], backing: .buffered, defer: false)
    isReleasedWhenClosed = false
  }

  override var canBecomeKey: Bool { canBeKey }

  override func makeKey() {
    makeKeyCount += 1
  }

  override func makeKeyAndOrderFront(_ sender: Any?) {
    makeKeyCount += 1
    orderFront(sender)
  }
}

#endif
