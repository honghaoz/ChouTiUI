//
//  DisplayScale.swift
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

import ComposeUI

/// The number of pixels in a point on a display, and the sizes of the thin lines for it.
struct DisplayScale: Hashable {

  /// The number of pixels in a point.
  let scale: CGFloat

  /// The size of a pixel.
  var pixel: CGFloat {
    1 / scale
  }

  /// The size of the whole pixels closest to half a point, but at least one pixel.
  ///
  /// - 1x: 1 point, which is 1 pixel.
  /// - 2x: 0.5 points, which is 1 pixel.
  /// - 3x: 0.666 points, which is 2 pixels.
  var halfPoint: CGFloat {
    scale == 3 ? pixel * 2 : pixel
  }

  /// Initialize a display scale.
  ///
  /// - Parameter scale: The number of pixels in a point.
  init(_ scale: CGFloat) {
    self.scale = scale
  }
}

extension View {

  /// The scale of the display that the view is on, or of the main screen when the view isn't on a display.
  var displayScale: DisplayScale {
    #if os(visionOS)
    return DisplayScale(Sizing.visionOS.scaleFactor)
    #elseif canImport(AppKit)
    return DisplayScale(window?.backingScaleFactor ?? Screen.mainScreenScale)
    #else
    let scale = traitCollection.displayScale
    return DisplayScale(scale > 0 ? scale : Screen.mainScreenScale) // 0 is for an unknown scale
    #endif
  }
}
