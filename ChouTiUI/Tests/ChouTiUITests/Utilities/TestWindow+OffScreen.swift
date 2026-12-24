//
//  TestWindow+OffScreen.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/6/26.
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

import ChouTiTest

extension TestWindow {

  /// Makes the window visible, outside of the screens, for tests that need animations to run in real time.
  ///
  /// On macOS, Core Animation sometimes doesn't start an animation in a window that isn't visible until a later change.
  func orderInOffScreen() {
    #if canImport(AppKit)
    setFrameOrigin(CGPoint(x: -20000, y: -20000))
    orderFrontRegardless()
    #endif
  }

  /// Hides the window again, which lets it be released.
  func orderOutOffScreen() {
    #if canImport(AppKit)
    orderOut(nil)
    #endif
  }
}
