//
//  CGColor+GradientMix.swift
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

import ChouTi
@_spi(Private) import ComposeUI

extension CGColor {

  /// Returns the color of a gradient on its way from this color to another one, mixed as an animated `backgroundColor` is
  /// drawn.
  ///
  /// - Parameters:
  ///   - color: The other color.
  ///   - progress: 0 for this color, 1 for the other one. A spring can go past them.
  /// - Returns: The color, or `nil` if one of the colors can't be mixed, such as a pattern.
  func gradientMix(with color: CGColor, progress: CGFloat) -> CGColor? {
    let isPastFainterColor = (progress > 1 && color.alpha < alpha) || (progress < 0 && alpha < color.alpha)
    guard isPastFainterColor, let opaqueColor = copy(alpha: 1), let otherOpaqueColor = color.copy(alpha: 1) else {
      return AnimationInterpolation.color(from: self, to: color, progress: progress)
    }
    // the other color would count many times over there and flash in the gradient, so both count without their opacity
    return AnimationInterpolation.color(from: opaqueColor, to: otherOpaqueColor, progress: progress)?
      .copy(alpha: (alpha + (color.alpha - alpha) * progress).clamped(to: 0 ... 1))
  }

  /// Returns whether both the color and its opacity are different from another color's.
  ///
  /// - Parameter color: The other color, in the same color space.
  /// - Returns: `false` if only one of them is different, or none.
  func differsInColorAndOpacity(from color: CGColor) -> Bool {
    guard alpha != color.alpha, let components, let otherComponents = color.components else {
      return false
    }
    // the last component is the opacity
    return zip(components, otherComponents).dropLast().contains { abs($0 - $1) > Constants.componentTolerance }
  }
}

// MARK: - Constants

private enum Constants {

  /// The rounding error of a color component from a conversion to another color space, too small to be seen.
  static let componentTolerance: CGFloat = 1e-5
}
