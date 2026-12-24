//
//  CallbackListTests.swift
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

import ChouTi

import ChouTiTest

@testable import ChouTiUI

class CallbackListTests: XCTestCase {

  func test_callbacks() {
    testCallbacks(
      makeObject: { CallbackList<() -> Void>(didRemoveLast: {}) },
      addCallback: { list, callback in list.add(callback) },
      trigger: { list in list.forEach { $0() } }
    )
  }

  func test_isEmpty_didRemoveLast() {
    // given: an empty list
    var removeCount = 0
    let list = CallbackList<() -> Void>(didRemoveLast: { removeCount += 1 })
    expect(list.isEmpty) == true

    // when: adding two callbacks and cancelling one of them twice
    let token1 = list.add {}
    let token2 = list.add {}
    token1.cancel()
    token1.cancel()

    // then: the other one is left
    expect(list.isEmpty) == false
    expect(removeCount) == 0

    // when: cancelling the other one too
    token2.cancel()

    // then: the list is empty, and it reports that once
    expect(list.isEmpty) == true
    expect(removeCount) == 1
  }

  func test_didRemoveLast_isCalledBeforeTheCallbackIsReleased() {
    // given: a list whose only callback keeps an object that adds another callback when it's deallocated
    var events: [String] = []
    let list = CallbackList<() -> Void>(didRemoveLast: { events.append("didRemoveLast") })
    let token = autoreleasepool {
      let object = NSObject()
      object.onDeallocate {
        events.append("release, isEmpty: \(list.isEmpty)")
        _ = list.add {}
      }
      return list.add { _ = object }
    }

    // when: the callback is cancelled
    token.cancel()

    // then: the list is empty when the object adds the callback, and keeps it
    expect(events) == ["didRemoveLast", "release, isEmpty: true"]
    expect(list.isEmpty) == false
  }

  func test_token_afterListIsDeallocated() {
    // given: a token of a list that's deallocated
    var removeCount = 0
    var list: CallbackList<() -> Void>? = CallbackList(didRemoveLast: { removeCount += 1 })
    let token = list?.add {}
    list = nil

    // when: the token is cancelled
    token?.cancel()

    // then: nothing happens
    expect(removeCount) == 0
  }

  func test_offMainThread_asserts() {
    // given: a list with a callback
    nonisolated(unsafe) let list = CallbackList<() -> Void>(didRemoveLast: {})
    nonisolated(unsafe) let token = list.add {}
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: adding a callback and cancelling one off the main thread
    let expectation = expectation(description: "called")
    DispatchQueue.global().async {
      _ = list.add {}
      token.cancel()
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 5)

    // then: both assert
    expect(assertionMessages) == Array(repeating: "Should be on main thread. Message: \"\"", count: 2)
  }
}
