//
//  DisplayScaleTestWindow.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/3/26.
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

import ComposeUI

@testable import ChouTiUI

extension DisplayScale {

  /// The scale of the main screen.
  static var mainScreen: DisplayScale { DisplayScale(Screen.mainScreenScale) }
}

#if !os(visionOS)

/// A window on a display with a scale that a test chooses.
@MainActor
@available(iOS 17.0, tvOS 17.0, *)
final class DisplayScaleTestWindow {

  #if canImport(AppKit)
  private let window = MockWindow()
  #endif

  #if canImport(UIKit)
  private let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
  #endif

  /// The scale of the display.
  var displayScale: CGFloat = 2 {
    didSet {
      applyDisplayScale()
    }
  }

  /// Initialize a window that shows a view.
  ///
  /// - Parameter view: The view. It keeps its frame.
  init(view: View) {
    #if canImport(AppKit)
    window.contentView?.addSubview(view)
    window.orderFront(nil)
    #endif
    #if canImport(UIKit)
    let viewController = UIViewController()
    viewController.view.addSubview(view)
    window.rootViewController = viewController
    window.isHidden = false
    #endif
    applyDisplayScale()
  }

  /// Removes the window from the screen.
  func close() {
    #if canImport(AppKit)
    window.close()
    #endif
    #if canImport(UIKit)
    window.isHidden = true
    #endif
  }

  private func applyDisplayScale() {
    #if canImport(AppKit)
    window.mockBackingScaleFactor = displayScale
    #endif
    #if canImport(UIKit)
    window.traitOverrides.displayScale = displayScale
    window.updateTraitsIfNeeded()
    window.layoutIfNeeded()
    #endif
  }
}

#if canImport(AppKit)
private final class MockWindow: NSWindow {

  /// The backing scale factor. Setting it tells the views and the observers, like AppKit does.
  var mockBackingScaleFactor: CGFloat = 2 {
    didSet {
      NotificationCenter.default.post(name: NSWindow.didChangeBackingPropertiesNotification, object: self)
      contentView.map { Self.notify($0) }
      layoutIfNeeded()
    }
  }

  override var backingScaleFactor: CGFloat { mockBackingScaleFactor }

  init() {
    super.init(contentRect: CGRect(x: 0, y: 0, width: 320, height: 480), styleMask: [.titled], backing: .buffered, defer: false)
    isReleasedWhenClosed = false
    contentView?.wantsLayer = true
  }

  private static func notify(_ view: NSView) {
    view.viewDidChangeBackingProperties()
    view.subviews.forEach { notify($0) }
  }
}
#endif

#endif
