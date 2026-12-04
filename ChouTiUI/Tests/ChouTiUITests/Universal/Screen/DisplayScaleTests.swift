//
//  DisplayScaleTests.swift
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

import CoreGraphics

import ComposeUI

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class DisplayScaleTests: XCTestCase {

  func test_sizes() {
    // then: the sizes are whole pixels
    let sizes: [(scale: CGFloat, pixel: CGFloat, halfPoint: CGFloat)] = [(1, 1, 1), (2, 0.5, 0.5), (3, 1 / 3, 2 / 3)]
    for (scale, pixel, halfPoint) in sizes {
      expect(DisplayScale(scale).scale) == scale
      expect(DisplayScale(scale).pixel) == pixel
      expect(DisplayScale(scale).halfPoint) == halfPoint
    }
  }

  func test_view() {
    // given: a view without a window
    let view = View()

    // then: it has the main screen's scale
    expect(view.displayScale) == .mainScreen
  }

  #if !os(visionOS)
  func test_view_inWindow() throws {
    guard #available(iOS 17.0, tvOS 17.0, *) else {
      throw XCTSkip("needs trait overrides")
    }
    // given: a view in a window
    let view = View()
    let window = DisplayScaleTestWindow(view: view)
    defer { window.close() }

    for scale in [1, 2, 3] as [CGFloat] {
      // when: the window is on a display with a scale
      window.displayScale = scale

      // then: the view has that scale
      expect(view.displayScale) == DisplayScale(scale)
    }
  }
  #endif
}
