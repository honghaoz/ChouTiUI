//
//  PremultipliedColorTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/25/26.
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

import ChouTiTest

@testable import ChouTiUI

class PremultipliedColorTests: XCTestCase {

  func test_cgColor() {
    // the color stays the same
    expectColor(PremultipliedColor(.rgba(0.2, 0.4, 0.6, 0.5)), [0.2, 0.4, 0.6, 0.5])

    // without any opacity, it's clear
    expect(PremultipliedColor(Color.red.withAlphaComponent(0)).cgColor.alpha) == 0
  }

  func test_mixed() {
    let from = PremultipliedColor(.rgba(0, 0, 1, 0.2))
    let to = PremultipliedColor(.rgba(1, 0, 0, 0.8))
    expect(from.mixed(with: to, progress: 0)) == from
    expectColor(from.mixed(with: to, progress: 1), [1, 0, 0, 0.8])

    // the color with less opacity counts less
    expectColor(from.mixed(with: to, progress: 0.5), [0.8, 0, 0.2, 0.5])

    // a clear color doesn't count
    let clear = PremultipliedColor(.clear)
    expectColor(clear.mixed(with: to, progress: 0.5), [1, 0, 0, 0.4])

    // past the ends, the opacity stays within its limits
    expect(from.mixed(with: to, progress: 1.5).cgColor.alpha) == 1
    expect(from.mixed(with: to, progress: -1).cgColor.alpha) == 0
  }

  func test_differsInColorAndOpacity() {
    let color = Color.rgba(0.2, 0.4, 0.6, 0.5)
    expect(color.differsInColorAndOpacity(from: color)) == false
    expect(color.differsInColorAndOpacity(from: .rgba(0.2, 0.4, 0.6, 1))) == false
    expect(color.differsInColorAndOpacity(from: .rgba(0.3, 0.4, 0.6, 0.5))) == false
    expect(color.differsInColorAndOpacity(from: .rgba(0.3, 0.4, 0.6, 1))) == true
  }

  // MARK: - Helpers

  /// Expects a color to have the components, in extended sRGB.
  ///
  /// - Parameters:
  ///   - color: The color.
  ///   - components: The red, green, blue and alpha components.
  private func expectColor(_ color: PremultipliedColor, _ components: [CGFloat]) {
    for (component, expected) in zip(color.cgColor.components ?? [], components) {
      expect(component).to(beApproximatelyEqual(to: expected, within: 1e-6))
    }
  }
}
