//
//  RGBA+PremultipliedMixTests.swift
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

class RGBA_PremultipliedMixTests: XCTestCase {

  func test_premultipliedMix() {
    // given: two colors, the second with more opacity
    let from = RGBA(0, 0, 1, 0.2)
    let to = RGBA(1, 0, 0, 0.8)

    // when: mixing at the ends
    // then: it's the colors themselves
    expectColor(from.premultipliedMix(with: to, progress: 0), from)
    expectColor(from.premultipliedMix(with: to, progress: 1), to)

    // when: mixing halfway
    // then: the color with less opacity counts less
    expectColor(from.premultipliedMix(with: to, progress: 0.5), RGBA(0.8, 0, 0.2, 0.5))
  }

  func test_premultipliedMix_clear() {
    // given: a clear color and one that isn't
    let clear = RGBA(0, 0, 0, 0)
    let color = RGBA(1, 0, 0, 0.8)

    // when: mixing them halfway
    let mixed = clear.premultipliedMix(with: color, progress: 0.5)

    // then: only the color that isn't clear counts
    expectColor(mixed, RGBA(1, 0, 0, 0.4))

    // when: mixing two clear colors
    // then: it's clear
    expect(clear.premultipliedMix(with: clear, progress: 0.5).alpha) == 0
  }

  func test_premultipliedMix_pastTheEnds() {
    // given: an opaque color and one that is nearly clear
    let opaque = RGBA(0, 0, 1, 1)
    let faint = RGBA(1, 0, 0, 0.1)

    for progress in [1.05, 1.1, 1.12, 1.5] as [CGFloat] {
      // when: a spring goes past the faint color
      let past = opaque.premultipliedMix(with: faint, progress: progress)
      let before = faint.premultipliedMix(with: opaque, progress: 1 - progress)

      // then: the color goes no further than the spring, and the opacity stays within its limits
      let expected = RGBA(red: progress, green: 0, blue: 1 - progress, alpha: max(1 - 0.9 * progress, 0))
      expectColor(past, expected)
      expectColor(before, expected)
    }

    // when: a spring goes past the opaque color
    // then: it stays opaque
    expect(faint.premultipliedMix(with: opaque, progress: 1.2).alpha) == 1
  }

  func test_differsInColorAndOpacity() {
    // given: a color
    let color = RGBA(0.2, 0.4, 0.6, 0.5)

    // then: only a color with another color and another opacity differs in both
    expect(color.differsInColorAndOpacity(from: color)) == false
    expect(color.differsInColorAndOpacity(from: RGBA(0.2, 0.4, 0.6, 1))) == false
    expect(color.differsInColorAndOpacity(from: RGBA(0.3, 0.4, 0.6, 0.5))) == false
    expect(color.differsInColorAndOpacity(from: RGBA(0.3, 0.4, 0.6, 1))) == true
  }

  func test_extendedSRGBColor() {
    // given: a color with components past the limits of sRGB
    let color = RGBA(red: 1.1, green: 0.5, blue: -0.1, alpha: 0.4)

    // then: they stay as they are
    expect(color.extendedSRGBColor.components) == [1.1, 0.5, -0.1, 0.4]
    expect(color.extendedSRGBColor.colorSpace) == .extendedSRGB()
  }

  // MARK: - Helpers

  /// Expects two colors to be the same.
  ///
  /// - Parameters:
  ///   - color: The color.
  ///   - expected: The expected color.
  private func expectColor(_ color: RGBA, _ expected: RGBA) {
    expect(color.red).to(beApproximatelyEqual(to: expected.red, within: 1e-6))
    expect(color.green).to(beApproximatelyEqual(to: expected.green, within: 1e-6))
    expect(color.blue).to(beApproximatelyEqual(to: expected.blue, within: 1e-6))
    expect(color.alpha).to(beApproximatelyEqual(to: expected.alpha, within: 1e-6))
  }
}
