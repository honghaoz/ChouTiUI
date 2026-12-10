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
#endif
#if canImport(UIKit)
import UIKit
#endif

import Combine

import ChouTi

/// An appearance source that follows whether a view is in a window: the view appears when it enters a window, and
/// disappears when it leaves one.
///
/// It follows the view with a hidden subview, which UIKit and AppKit tell when it moves to or from a window, also when
/// one of its superviews does. Keep the subview on top: AppKit tells the subviews in order, so the views below it are
/// in the new window by then. The events come in pairs, `viewWillAppear` right before `viewDidAppear` and
/// `viewWillDisappear` right before `viewDidDisappear`, as a window change has no transition to wait for.
final class WindowAppearanceSource: RouterAppearanceSource {

  var viewAppearancePublisher: AnyPublisher<RouterViewItemAppearance, Never> { subject.eraseToAnyPublisher() }

  private let subject: CurrentValueSubject<RouterViewItemAppearance, Never>

  /// The hidden subview that follows the view. The view keeps it.
  private weak var trackingView: WindowTrackingView?

  /// Initialize a source that follows the view.
  ///
  /// - Parameter view: The view to follow. The source doesn't retain it.
  init(view: View) {
    subject = CurrentValueSubject(view.window != nil ? .viewDidAppear : .viewDidDisappear)
    let trackingView = WindowTrackingView { [weak self] isInWindow in
      self?.update(isInWindow: isInWindow)
    }
    view.addSubview(trackingView)
    self.trackingView = trackingView
  }

  deinit {
    trackingView?.removeFromSuperview()
  }

  private func update(isInWindow: Bool) {
    assertOnMainThread() // UIKit and AppKit change a view's window on the main thread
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

/// A hidden view that tells when it moves to or from a window.
final class WindowTrackingView: View {

  private let onWindowChange: (_ isInWindow: Bool) -> Void

  /// Initialize a tracking view.
  ///
  /// - Parameter onWindowChange: Called when the view moves to or from a window, with whether it's in one.
  init(onWindowChange: @escaping (_ isInWindow: Bool) -> Void) {
    self.onWindowChange = onWindowChange
    super.init(frame: .zero)
    isHidden = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  #if canImport(AppKit)
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    onWindowChange(window != nil)
  }
  #endif

  #if canImport(UIKit)
  override func didMoveToWindow() {
    super.didMoveToWindow()
    onWindowChange(window != nil)
  }
  #endif
}
