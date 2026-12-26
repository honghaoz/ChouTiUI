//
//  CGColor+GradientMixTests.swift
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

class CGColor_GradientMixTests: XCTestCase {

  func test_gradientMix() {
    // given: two colors, the second with more opacity
    let from = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 0.2)
    let to = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 0.8)

    // then: at the ends it's the colors themselves
    expectComponents(of: from.gradientMix(with: to, progress: 0), [0, 0, 1, 0.2])
    expectComponents(of: from.gradientMix(with: to, progress: 1), [1, 0, 0, 0.8])

    // then: halfway the color with less opacity counts less
    expectComponents(of: from.gradientMix(with: to, progress: 0.5), [0.8, 0, 0.2, 0.5])
  }

  func test_gradientMix_pastFainterColor() {
    // given: an opaque color and one that is nearly clear
    let opaque = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    let faint = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 0.1)

    for progress in [1.05, 1.1, 1.12, 1.5] as [CGFloat] {
      // when: a spring goes past the faint color, at either end
      let past = opaque.gradientMix(with: faint, progress: progress)
      let before = faint.gradientMix(with: opaque, progress: 1 - progress)

      // then: the color goes no further than the spring, and the opacity stays within its limits
      let expected = [progress, 0, 1 - progress, max(1 - 0.9 * progress, 0)]
      expectComponents(of: past, expected)
      expectComponents(of: before, expected)
    }
  }

  func test_gradientMix_pastMoreOpaqueColor() {
    // given: a faint color and an opaque one
    let faint = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 0.5)
    let opaque = CGColor(srgbRed: 0.8, green: 0.4, blue: 0, alpha: 1)

    // then: past the opaque color, it's opaque and mixed with the opacity
    expectComponents(of: faint.gradientMix(with: opaque, progress: 1.2), [0.96, 0.48, -0.1, 1])
    expectComponents(of: opaque.gradientMix(with: faint, progress: -0.2), [0.96, 0.48, -0.1, 1])
  }

  func test_gradientMix_pattern() throws {
    // given: a pattern
    var callbacks = CGPatternCallbacks(version: 0, drawPattern: { _, _ in }, releaseInfo: nil)
    let pattern = try CGPattern(info: nil, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), matrix: .identity, xStep: 1, yStep: 1, tiling: .noDistortion, isColored: true, callbacks: &callbacks).unwrap()
    var alpha: CGFloat = 1
    let patternColor = try CGColor(patternSpace: CGColorSpace(patternBaseSpace: nil).unwrap(), pattern: pattern, components: &alpha).unwrap()

    // then: it can't be mixed
    expect(patternColor.gradientMix(with: CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 0.5), progress: 0.5)) == nil
  }

  func test_differsInColorAndOpacity() {
    // given: a color
    let color = CGColor(srgbRed: 0.2, green: 0.4, blue: 0.6, alpha: 0.5)

    // then: only a color with another color and another opacity differs in both
    expect(color.differsInColorAndOpacity(from: color)) == false
    expect(color.differsInColorAndOpacity(from: CGColor(srgbRed: 0.2, green: 0.4, blue: 0.6, alpha: 1))) == false
    expect(color.differsInColorAndOpacity(from: CGColor(srgbRed: 0.3, green: 0.4, blue: 0.6, alpha: 0.5))) == false
    expect(color.differsInColorAndOpacity(from: CGColor(srgbRed: 0.3, green: 0.4, blue: 0.6, alpha: 1))) == true

    // then: a rounding error isn't another color
    expect(color.differsInColorAndOpacity(from: CGColor(srgbRed: 0.2000001, green: 0.4, blue: 0.6, alpha: 1))) == false
  }

  // MARK: - Helpers

  /// Expects a color to have the given components.
  ///
  /// - Parameters:
  ///   - color: The color.
  ///   - expected: The expected red, green, blue and alpha in extended sRGB.
  private func expectComponents(of color: CGColor?, _ expected: [CGFloat], file: StaticString = #filePath, line: UInt = #line) {
    let components = color?.components ?? []
    expect(color?.colorSpace, file: file, line: line) == .extendedSRGB()
    expect(components.count, file: file, line: line) == expected.count
    for (component, expectedComponent) in zip(components, expected) {
      expect(component, "\(components)", file: file, line: line).to(beApproximatelyEqual(to: expectedComponent, within: 1e-6))
    }
  }
}
