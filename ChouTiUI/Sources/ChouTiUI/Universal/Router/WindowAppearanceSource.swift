//
//  WindowAppearanceSource.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/2/26.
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
import Combine

import ChouTi

/// An appearance source that follows whether a view is in a window.
///
/// The view appears when it enters a window and disappears when it leaves. Hiding or closing the window doesn't change
/// it, since the view stays in the window.
final class WindowAppearanceSource: RouterAppearanceSource {

  var viewAppearancePublisher: AnyPublisher<RouterViewItemAppearance, Never> { subject.eraseToAnyPublisher() }

  private let subject: CurrentValueSubject<RouterViewItemAppearance, Never>

  private var windowObservation: NSKeyValueObservation?

  /// Initialize a source that follows the view.
  ///
  /// - Parameter view: The view to follow. The source doesn't retain it.
  init(view: NSView) {
    subject = CurrentValueSubject(view.window != nil ? .viewDidAppear : .viewDidDisappear)
    windowObservation = view.observe(\.window) { [weak self] view, _ in
      self?.update(view)
    }
  }

  deinit {
    // the last reference can go away on any thread
    let observation = windowObservation
    onMainAsync {
      observation?.invalidate()
    }
  }

  private func update(_ view: NSView) {
    assertOnMainThread() // AppKit changes a view's window on the main thread
    let isInWindow = view.window != nil
    guard isInWindow != subject.value.isAppearingOrAppeared else {
      return
    }

    if isInWindow {
      subject.send(.viewWillAppear)
      subject.send(.viewDidAppear)
    } else {
      subject.send(.viewWillDisappear)
      subject.send(.viewDidDisappear)
    }
  }
}

#endif
