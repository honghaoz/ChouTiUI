//
//  NSWindow+AssertDeallocatedTests.swift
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

class NSWindow_AssertDeallocatedTests: XCTestCase {

  private var assertionCount = 0

  override func setUp() {
    super.setUp()
    assertionCount = 0
    Assert.setTestAssertionFailureHandler { [weak self] _, _, _, _, _ in
      self?.assertionCount += 1
    }
  }

  override func tearDown() {
    Assert.resetTestAssertionFailureHandler()
    super.tearDown()
  }

  func test_windowExists() {
    // given: a window that something holds
    let window = NSWindow()

    // when: the delay passes
    window.assertDeallocated(after: 0.05, unless: { _ in false })
    expect(self.assertionCount) == 0

    // then: it asserts once
    expect(self.assertionCount).toEventually(beEqual(to: 1))
    wait(timeout: 0.1)
    expect(self.assertionCount) == 1
    withExtendedLifetime(window) {}
  }

  func test_windowInUse() {
    // given: a window that's in use again after the delay
    let window = NSWindow()
    var checkedWindow: NSWindow?

    // when: the delay passes
    window.assertDeallocated(after: 0.05, unless: {
      checkedWindow = $0
      return true
    })
    expect(checkedWindow).toEventually(beIdentical(to: window))

    // then: it doesn't assert
    expect(self.assertionCount) == 0
  }

  func test_windowDeallocated() {
    // given: a window that nothing holds
    var isChecked = false
    weak var weakWindow: NSWindow?
    autoreleasepool {
      let window = NSWindow()
      window.isReleasedWhenClosed = false
      weakWindow = window
      window.assertDeallocated(after: 0.05, unless: { _ in
        isChecked = true
        return false
      })
    }

    // when: the delay passes
    wait(timeout: 0.1)

    // then: the check doesn't keep the window, and it doesn't assert
    expect(weakWindow) == nil
    expect(isChecked) == false
    expect(self.assertionCount) == 0
  }

  func test_waitsForDefaultRunLoopMode() {
    // given: a window that something holds
    let window = NSWindow()
    window.assertDeallocated(after: 0.05, unless: { _ in false })

    // when: the delay passes while a modal window is shown
    let endDate = Date(timeIntervalSinceNow: 0.15)
    while Date() < endDate {
      RunLoop.main.run(mode: .modalPanel, before: endDate)
    }

    // then: it asserts only after the modal window closes
    expect(self.assertionCount) == 0
    expect(self.assertionCount).toEventually(beEqual(to: 1))
    withExtendedLifetime(window) {}
  }
}

#endif
