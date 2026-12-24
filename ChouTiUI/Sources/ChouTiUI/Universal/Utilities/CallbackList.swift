//
//  CallbackList.swift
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

/// A list of callbacks, each with a token to cancel it.
///
/// The list holds the callbacks. A token only removes its callback, so a callback can capture its own token without
/// leaking.
final class CallbackList<Callback> {

  /// The callbacks by id, in the order they were added.
  private var callbacks = OrderedDictionary<Int, Callback>()
  private var nextId = 0

  private let didRemoveLast: () -> Void

  /// Whether the list has no callbacks.
  var isEmpty: Bool {
    callbacks.isEmpty
  }

  /// Creates an empty list.
  ///
  /// - Parameter didRemoveLast: The block to call when the last callback is cancelled.
  init(didRemoveLast: @escaping () -> Void) {
    self.didRemoveLast = didRemoveLast
  }

  /// Adds a callback.
  ///
  /// - Parameter callback: The callback.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  func add(_ callback: Callback) -> CancellableToken {
    assertOnMainThread()

    let id = nextId
    nextId += 1
    callbacks[id] = callback

    return SimpleCancellableToken(cancelOnDeallocate: false, cancel: { [weak self] _ in
      self?.remove(id)
    })
  }

  private func remove(_ id: Int) {
    assertOnMainThread()

    // releasing the callback can add another callback, so release it after `didRemoveLast`
    withExtendedLifetime(callbacks.removeValue(forKey: id)) {
      if callbacks.isEmpty {
        didRemoveLast()
      }
    }
  }

  /// Calls a block for each callback, in the order they were added.
  ///
  /// It skips the callbacks that are cancelled or added by an earlier callback.
  ///
  /// - Parameter body: The block to call with each callback.
  func forEach(_ body: (Callback) -> Void) {
    for id in callbacks.keys {
      if let callback = callbacks[id] {
        body(callback)
      }
    }
  }
}
