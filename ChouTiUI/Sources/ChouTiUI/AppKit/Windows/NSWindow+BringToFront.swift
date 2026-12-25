//
//  NSWindow+BringToFront.swift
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

public extension NSWindow {

  /// How bringing a window to the front activates the app.
  enum AppActivation: Sendable {

    /// Doesn't activate the app.
    case none

    /// Activates the app if no other app is active.
    case ifNoOtherAppIsActive

    /// Activates the app, even if another app is active.
    case always
  }

  /// Shows the window in front of the other windows at its level.
  ///
  /// It also makes a fully transparent window opaque, unless the window is visible already, since it may be fading in.
  ///
  /// - Parameters:
  ///   - makeKey: Whether to make the window the key window, if it can be.
  ///   - appActivation: How to activate the app.
  func bringToFront(makeKey: Bool = true, appActivation: AppActivation = .always) {
    if alphaValue == 0, !isVisible {
      alphaValue = 1
    }

    switch appActivation {
    case .none:
      break
    case .ifNoOtherAppIsActive:
      NSApplication.shared.activate(ignoringOtherApps: false)
    case .always:
      NSApplication.shared.activate(ignoringOtherApps: true)
    }

    let shouldMakeKey = makeKey && canBecomeKey
    if NSApplication.shared.isActive {
      if shouldMakeKey {
        makeKeyAndOrderFront(nil)
      } else {
        orderFront(nil)
      }
    } else {
      // `orderFront(_:)` can leave the window behind the active app's windows
      orderFrontRegardless()
      if shouldMakeKey {
        self.makeKey()
      }
    }
  }
}

#endif
