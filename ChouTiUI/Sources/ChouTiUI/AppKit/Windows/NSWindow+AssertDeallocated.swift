//
//  NSWindow+AssertDeallocated.swift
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

#if DEBUG

extension NSWindow {

  /// Asserts that a closed window is deallocated after a delay.
  ///
  /// - Parameters:
  ///   - delay: The delay, in seconds.
  ///   - isInUse: Whether the window is meant to exist after all. It's called after the delay.
  func assertDeallocated(after delay: TimeInterval, unless isInUse: @escaping (NSWindow) -> Bool) {
    // a modal window that's shown meanwhile can keep objects alive until it closes, so wait for the default mode
    let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
      guard let self, !isInUse(self) else {
        return
      }
      ChouTi.assertFailure("the window should be deallocated after it's closed", metadata: ["window": "\(self)"])
    }
    RunLoop.main.add(timer, forMode: .default)
  }
}

#endif

#endif
