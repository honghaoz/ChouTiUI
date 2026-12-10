//
//  RouterContentView.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/9/26.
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
#endif
#if canImport(UIKit)
import UIKit
#endif
import Combine

import ChouTi

/// The view that a router puts in its hosting view, which holds the router's root view.
///
/// It takes no clicks or touches of its own, so the views behind it get the ones that the root view lets through.
///
/// It's also the router's appearance source when there's no other: it appears when it enters a window, and disappears
/// when it leaves one. Hiding or closing the window doesn't change it, since the view stays in the window.
///
/// UIKit and AppKit tell a view that it moved to or from a window after its subviews moved, so the root view and the
/// pages are in the new window by the time it sends the events. The events come in pairs, `viewWillAppear` right before
/// `viewDidAppear` and `viewWillDisappear` right before `viewDidDisappear`, as a window change has no transition to
/// wait for.
final class RouterContentView: View, RouterAppearanceSource {

  var viewAppearancePublisher: AnyPublisher<RouterViewItemAppearance, Never> { subject.eraseToAnyPublisher() }

  private let subject = CurrentValueSubject<RouterViewItemAppearance, Never>(.viewDidDisappear)

  #if canImport(AppKit)
  override func hitTest(_ point: NSPoint) -> NSView? {
    let hitView = super.hitTest(point)
    return hitView === self ? nil : hitView
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    updateAppearance()
  }
  #endif

  #if canImport(UIKit)
  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    let hitView = super.hitTest(point, with: event)
    return hitView === self ? nil : hitView
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    updateAppearance()
  }
  #endif

  /// Sends the events to the appearance of whether the view is in a window.
  private func updateAppearance() {
    let isInWindow = window != nil
    guard isInWindow != subject.value.isAppearingOrAppeared else {
      return
    }

    let willEvent: RouterViewItemAppearance = isInWindow ? .viewWillAppear : .viewWillDisappear
    subject.send(willEvent)

    // a subscriber can move the view to or from a window during the first event, which sends its own events instead
    guard subject.value == willEvent else {
      return
    }
    subject.send(isInWindow ? .viewDidAppear : .viewDidDisappear)
  }
}
