//
//  NavigationBarTexture.swift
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

import ChouTi

/// The texture of a navigation bar, which looks like paper.
@MainActor
enum NavigationBarTexture {

  /// The image to tile over the bar.
  static let image: Image = {
    let pixels = makePixels()
    guard let context = CGContext(
      data: nil,
      width: Constants.pixelLength,
      height: Constants.pixelLength,
      bitsPerComponent: 8,
      bytesPerRow: Constants.pixelLength,
      space: CGColorSpaceCreateDeviceGray(),
      bitmapInfo: CGImageAlphaInfo.none.rawValue
    ), let data = context.data else {
      ChouTi.assertFailure("failed to make a context for the texture")
      return Image()
    }
    data.copyMemory(from: pixels, byteCount: pixels.count)
    guard let image = context.makeImage() else {
      ChouTi.assertFailure("failed to make the texture")
      return Image()
    }

    #if canImport(AppKit)
    let length = CGFloat(Constants.pixelLength) / Constants.scale
    return NSImage(cgImage: image, size: CGSize(width: length, height: length))
    #endif
    #if canImport(UIKit)
    return UIImage(cgImage: image, scale: Constants.scale, orientation: .up)
    #endif
  }()

  /// Makes the gray levels of the pixels, which vary around a middle gray by a normal distribution.
  ///
  /// The pixels are the same each time, so the bar looks the same each time.
  ///
  /// - Returns: The gray levels.
  static func makePixels() -> [UInt8] {
    var state = Constants.seed

    /// Makes the next number with the SplitMix64 algorithm.
    ///
    /// - Returns: A number from 0 up to 1.
    func next() -> Double {
      state &+= 0x9E3779B97F4A7C15
      var bits = state
      bits = (bits ^ (bits >> 30)) &* 0xBF58476D1CE4E5B9
      bits = (bits ^ (bits >> 27)) &* 0x94D049BB133111EB
      bits ^= bits >> 31
      return Double(bits >> 11) / Double(1 << 53)
    }

    return (0 ..< Constants.pixelLength * Constants.pixelLength).map { _ in
      // two even numbers make a normally distributed one, see the Box-Muller transform
      let radius = (-2 * log(1 - next())).squareRoot()
      let normal = radius * cos(2 * .pi * next())
      return UInt8(max(0, min(255, (Constants.mean + normal * Constants.deviation).rounded())))
    }
  }

  // MARK: - Constants

  private enum Constants {

    static let pixelLength = 256

    /// The number of pixels in a point.
    static let scale: CGFloat = 2

    /// The average gray level.
    static let mean: Double = 104.5

    /// How far most gray levels are from the average.
    static let deviation: Double = 12

    static let seed: UInt64 = 2012
  }
}
