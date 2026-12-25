//
//  TestTransitionWindow.swift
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

/// A window that opens and closes with transitions that the test finishes.
final class TestTransitionWindow: NSWindow, OpenTransitionWindow {

  enum State {
    case closed
    case opening
    case open
    case closing
  }

  private(set) var state: State = .closed
  private var openCompletions: [(Bool) -> Void] = []

  func addOpenCompletion(_ completion: @escaping (_ isFinished: Bool) -> Void) {
    openCompletions.append(completion)
  }

  func finishOpening(isFinished: Bool = true) {
    guard state == .opening else {
      return
    }
    state = .open
    callOpenCompletions(isFinished: isFinished)
  }

  func finishClosing() {
    guard state == .closing else {
      return
    }
    super.close()
    state = .closed
  }

  override func makeKeyAndOrderFront(_ sender: Any?) {
    open { super.makeKeyAndOrderFront(sender) }
  }

  override func orderFront(_ sender: Any?) {
    open { super.orderFront(sender) }
  }

  override func orderFrontRegardless() {
    open { super.orderFrontRegardless() }
  }

  override func close() {
    finishOpening()
    if state == .open {
      state = .closing
    }
  }

  private func open(_ orderFront: () -> Void) {
    // closes first when it's closing
    finishClosing()
    orderFront()

    switch state {
    case .closed:
      state = .opening
    case .open:
      callOpenCompletions(isFinished: true)
    case .opening,
         .closing:
      break
    }
  }

  private func callOpenCompletions(isFinished: Bool) {
    let completions = openCompletions
    openCompletions = []
    completions.forEach { $0(isFinished) }
  }
}

#endif
