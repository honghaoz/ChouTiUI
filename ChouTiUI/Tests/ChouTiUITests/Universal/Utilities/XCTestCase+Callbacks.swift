//
//  XCTestCase+Callbacks.swift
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

import QuartzCore

import ChouTi

import ChouTiTest

extension XCTestCase {

  /// Tests what every method that adds a callback to an object has in common.
  ///
  /// - Parameters:
  ///   - makeObject: Makes an object.
  ///   - addCallback: Adds a callback to the object with the method to test.
  ///   - trigger: Makes the object call its callbacks once.
  func testCallbacks<Object: AnyObject>(
    makeObject: () -> Object,
    addCallback: @escaping (_ object: Object, _ callback: @escaping () -> Void) -> CancellableToken,
    trigger: (Object) -> Void
  ) {
    testCallbackCancelsItself(makeObject: makeObject, addCallback: addCallback, trigger: trigger)
    testCallbackCapturesItsToken(makeObject: makeObject, addCallback: addCallback)

    // a callback that an earlier callback cancels isn't called
    do {
      // given: an object whose first callback cancels the second one
      let object = makeObject()
      var calls: [Int] = []
      var token: CancellableToken?
      _ = addCallback(object) {
        calls.append(1)
        token?.cancel()
      }
      token = addCallback(object) { calls.append(2) }
      _ = addCallback(object) { calls.append(3) }

      // when: it calls its callbacks
      trigger(object)

      // then: the other callbacks are called in order
      expect(calls) == [1, 3]
    }

    // a callback that's added by a callback is called from the next time on
    do {
      // given: an object whose callback adds another callback
      let object = makeObject()
      var calls: [Int] = []
      var isAdded = false
      _ = addCallback(object) { [weak object] in
        calls.append(1)
        if let object, !isAdded {
          isAdded = true
          _ = addCallback(object) { calls.append(2) }
        }
      }

      // when: it calls its callbacks
      trigger(object)

      // then: the new callback isn't called
      expect(calls) == [1]

      // when: it calls its callbacks again
      trigger(object)

      // then: both are called
      expect(calls) == [1, 1, 2]
    }

    // a callback can be added when the last one is released
    do {
      // given: an object whose only callback keeps an object that adds another callback when it's deallocated
      let object = makeObject()
      var callCount = 0
      var newToken: CancellableToken?
      let token = autoreleasepool {
        let captured = NSObject()
        captured.onDeallocate {
          newToken = addCallback(object) { callCount += 1 }
        }
        return addCallback(object) { _ = captured }
      }

      // when: it calls its callbacks after the callback is cancelled
      token.cancel()
      trigger(object)

      // then: the new callback is called once
      expect(callCount) == 1

      // when: it calls its callbacks after the new callback is cancelled too
      newToken?.cancel()
      trigger(object)

      // then: the callback isn't called again
      expect(callCount) == 1

      // when: it calls its callbacks after adding a callback again
      _ = addCallback(object) { callCount += 1 }
      trigger(object)

      // then: the callback is called once
      expect(callCount) == 2
    }
  }

  private func testCallbackCancelsItself<Object: AnyObject>(
    makeObject: () -> Object,
    addCallback: (_ object: Object, _ callback: @escaping () -> Void) -> CancellableToken,
    trigger: (Object) -> Void
  ) {
    // given: an object with a callback that captures the object and its own token
    weak var weakObject: Object?
    weak var weakToken: CancellableToken?
    var callCount = 0
    autoreleasepool {
      let object = makeObject()
      weakObject = object
      var token: CancellableToken?
      token = addCallback(object) {
        callCount += 1
        token?.cancel()
        _ = object
      }
      weakToken = token

      // when: it calls its callbacks twice, and the callback cancels itself the first time
      trigger(object)
      trigger(object)
    }

    // a transaction keeps the layers that changed until it's committed
    CATransaction.flush()

    // then: the callback is called once, and everything is deallocated
    expect(callCount) == 1
    expect(weakToken) == nil
    expect(weakObject) == nil
  }

  private func testCallbackCapturesItsToken<Object: AnyObject>(
    makeObject: () -> Object,
    addCallback: (_ object: Object, _ callback: @escaping () -> Void) -> CancellableToken
  ) {
    // given: an object with a callback that captures its own token
    weak var weakToken: CancellableToken?
    weak var weakCaptured: NSObject?
    autoreleasepool {
      let object = makeObject()
      let captured = NSObject()
      weakCaptured = captured
      var token: CancellableToken?
      token = addCallback(object) {
        token?.cancel()
        _ = captured
      }
      weakToken = token

      // when: the object is released, with the callback still added
    }

    // then: the callback and its token are deallocated
    expect(weakToken) == nil
    expect(weakCaptured) == nil
  }
}
