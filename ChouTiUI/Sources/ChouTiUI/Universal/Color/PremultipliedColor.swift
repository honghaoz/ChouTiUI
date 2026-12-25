//
//  PremultipliedColor.swift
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

/// A color whose components are multiplied by its opacity, in extended sRGB.
///
/// Mixing such colors is what fading between two layers looks like: a color with less opacity counts less.
struct PremultipliedColor: Equatable {

  private let red: CGFloat
  private let green: CGFloat
  private let blue: CGFloat
  private let alpha: CGFloat

  /// Initialize with a color.
  ///
  /// - Parameter color: The color.
  init(_ color: Color) {
    let rgba = color.rgba() ?? RGBA(0, 0, 0, 0)
    self.init(red: rgba.red * rgba.alpha, green: rgba.green * rgba.alpha, blue: rgba.blue * rgba.alpha, alpha: rgba.alpha)
  }

  private init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
    self.red = red
    self.green = green
    self.blue = blue
    self.alpha = alpha
  }

  /// Returns the color between this color and another one.
  ///
  /// - Parameters:
  ///   - color: The other color.
  ///   - progress: 0 for this color, 1 for the other one. A spring can go past them.
  /// - Returns: The color.
  func mixed(with color: PremultipliedColor, progress: CGFloat) -> PremultipliedColor {
    func mix(_ from: CGFloat, _ to: CGFloat) -> CGFloat {
      from + (to - from) * progress
    }
    return PremultipliedColor(red: mix(red, color.red), green: mix(green, color.green), blue: mix(blue, color.blue), alpha: mix(alpha, color.alpha))
  }

  /// The color without the multiplied opacity, which is limited to 0 to 1.
  var cgColor: CGColor {
    guard alpha > 0 else {
      return Color.clear.cgColor
    }
    // swiftlint:disable:next force_unwrapping
    return CGColor(colorSpace: .extendedSRGB(), components: [red / alpha, green / alpha, blue / alpha, min(alpha, 1)])!
  }
}

extension Color {

  /// Returns whether both the color and its opacity are different from another color's.
  ///
  /// - Parameter color: The other color.
  /// - Returns: `false` if only one of them is different, or none.
  func differsInColorAndOpacity(from color: Color) -> Bool {
    guard let rgba = rgba(), let other = color.rgba(), rgba.alpha != other.alpha else {
      return false
    }
    return (rgba.red, rgba.green, rgba.blue) != (other.red, other.green, other.blue)
  }
}
