//
//  RGBA+PremultipliedMix.swift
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

extension RGBA {

  /// Returns the color between this color and another one, mixed with their opacity, as fading between two layers looks.
  ///
  /// A color with less opacity counts less.
  ///
  /// - Parameters:
  ///   - color: The other color.
  ///   - progress: 0 for this color, 1 for the other one. A spring can go past them.
  /// - Returns: The color.
  func premultipliedMix(with color: RGBA, progress: CGFloat) -> RGBA {
    let mixedAlpha = alpha + (color.alpha - alpha) * progress
    // when a spring goes past a color that is nearly clear, the other color would count many times over and flash in the
    // gradient, so it counts at most as much as the progress
    let weight = mixedAlpha > 0 ? (color.alpha * progress / mixedAlpha).clamped(to: min(progress, 0) ... max(progress, 1)) : progress
    return RGBA(
      red: red + (color.red - red) * weight,
      green: green + (color.green - green) * weight,
      blue: blue + (color.blue - blue) * weight,
      alpha: mixedAlpha.clamped(to: 0 ... 1)
    )
  }

  /// Returns whether both the color and its opacity are different from another color's.
  ///
  /// - Parameter color: The other color.
  /// - Returns: `false` if only one of them is different, or none.
  func differsInColorAndOpacity(from color: RGBA) -> Bool {
    alpha != color.alpha && (red, green, blue) != (color.red, color.green, color.blue)
  }

  /// The color in extended sRGB, whose components can be below 0 or over 1.
  var extendedSRGBColor: CGColor {
    CGColor(colorSpace: .extendedSRGB(), components: [red, green, blue, alpha])! // swiftlint:disable:this force_unwrapping
  }
}
