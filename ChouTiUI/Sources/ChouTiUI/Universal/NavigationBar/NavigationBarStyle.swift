//
//  NavigationBarStyle.swift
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
import ComposeUI

/// The look of a navigation bar and its buttons.
enum NavigationBarStyle {

  /// The color of the titles.
  static let titleColor = Color.hex("#48484a")

  /// The font of the bar's title.
  static let titleFont = font(size: 20)

  /// The font of the buttons' titles.
  static let buttonFont: Font = {
    #if os(iOS)
    return font(size: 13)
    #else
    return font(size: 14)
    #endif
  }()

  /// How far the titles of buttons are moved up from the center, so they are where the legacy bar draws them.
  ///
  /// - Parameter scale: The scale of the display.
  /// - Returns: The offset.
  static func buttonTitleOffset(at scale: DisplayScale) -> CGFloat {
    #if os(iOS)
    return scale.pixel
    #elseif os(macOS)
    return -scale.pixel
    #else
    return 0
    #endif
  }

  /// The shadow under the titles, which makes them look engraved.
  ///
  /// - Parameter opacity: The opacity of the shadow.
  /// - Returns: The shadow.
  static func titleShadow(opacity: CGFloat) -> NSShadow {
    let shadow = NSShadow()
    shadow.shadowColor = Color.white.withAlphaComponent(opacity)
    // a label offsets a shadow downwards for a positive height on all platforms
    shadow.shadowOffset = CGSize(width: 0, height: 1)
    shadow.shadowBlurRadius = 0
    return shadow
  }

  /// Makes the font of the titles.
  ///
  /// - Parameter size: The font's size.
  /// - Returns: The font.
  private static func font(size: CGFloat) -> Font {
    Font(name: "HelveticaNeue-Bold", size: size) ?? .boldSystemFont(ofSize: size)
  }
}
