//
//  NavigationBarStyleTests.swift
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

import ComposeUI

import ChouTiTest

@testable import ChouTiUI

class NavigationBarStyleTests: XCTestCase {

  func test_fonts() {
    // then: the titles have their sizes
    expect(NavigationBarStyle.titleFont.pointSize) == 20
    #if os(iOS)
    expect(NavigationBarStyle.buttonFont.pointSize) == 13
    #else
    expect(NavigationBarStyle.buttonFont.pointSize) == 14
    #endif
  }

  func test_buttonTitleOffset() {
    // then: the offset is a pixel
    for scale in [DisplayScale(1), DisplayScale(2), DisplayScale(3)] {
      #if os(iOS)
      expect(NavigationBarStyle.buttonTitleOffset(at: scale)) == scale.pixel
      #elseif os(macOS)
      expect(NavigationBarStyle.buttonTitleOffset(at: scale)) == -scale.pixel
      #else
      expect(NavigationBarStyle.buttonTitleOffset(at: scale)) == 0
      #endif
    }
  }

  func test_titleShadow() {
    // given: the shadow of a title
    let shadow = NavigationBarStyle.titleShadow(opacity: 0.5)

    // then: it is a sharp white line below the text
    expect(shadow.shadowBlurRadius) == 0
    expect(shadow.shadowOffset) == CGSize(width: 0, height: 1)
    #if canImport(AppKit)
    expect(shadow.shadowColor?.cgColor.alpha) == 0.5
    #else
    expect((shadow.shadowColor as? Color)?.cgColor.alpha) == 0.5
    #endif
  }

  @MainActor
  func test_titleShadow_isBelowText() throws {
    // given: a black title with a red line above it
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 40, height: 48))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let view = ComposeView {
      VStack {
        ColorNode(.red).frame(width: .flexible, height: .fixed(4))
        LabelNode("H")
          .font(NavigationBarStyle.titleFont)
          .textColor(.black)
          .textShadow(Themed(NavigationBarStyle.titleShadow(opacity: 1)))
          .frame(width: .flexible, height: .flexible)
      }
    }
    view.frame = CGRect(x: 0, y: 0, width: 40, height: 48)
    container.addSubview(view)
    view.refresh(animated: false)
    container.layoutIfNeeded()
    CATransaction.flush()

    // when: draw it over gray
    var rows = try rowsOfPixels(of: view)
    if try rows.firstIndex(where: { $0.contains(.red) }).unwrap() > rows.count / 2 {
      rows.reverse() // a layer can draw upside down
    }

    // then: the white edge is below the text
    let lastBlackRow = try rows.lastIndex { $0.contains(.black) }.unwrap()
    let lastWhiteRow = try rows.lastIndex { $0.contains(.white) }.unwrap()
    expect(lastWhiteRow > lastBlackRow) == true
    let firstBlackRow = try rows.firstIndex { $0.contains(.black) }.unwrap()
    let firstWhiteRow = try rows.firstIndex { $0.contains(.white) }.unwrap()
    expect(firstWhiteRow > firstBlackRow) == true
  }

  // MARK: - Helpers

  private enum Pixel {
    case red
    case black
    case white
    case other
  }

  /// Draws a view over gray.
  ///
  /// - Parameter view: The view.
  /// - Returns: The kinds of the pixels, row by row.
  @MainActor
  private func rowsOfPixels(of view: View) throws -> [[Pixel]] {
    let (width, height) = (Int(view.bounds.width) * 2, Int(view.bounds.height) * 2)
    var bytes = [UInt8](repeating: 128, count: width * height * 4)
    try bytes.withUnsafeMutableBytes {
      let context = try CGContext(
        data: $0.baseAddress,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB).unwrap(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      ).unwrap()
      context.scaleBy(x: 2, y: 2)
      view.unsafeLayer.render(in: context)
    }
    return (0 ..< height).map { y in
      (0 ..< width).map { x in
        let i = (y * width + x) * 4
        switch (bytes[i], bytes[i + 1], bytes[i + 2]) {
        case (200..., ..<60, ..<60):
          return .red
        case (..<60, ..<60, ..<60):
          return .black
        case (170..., 170..., 170...):
          return .white
        default:
          return .other
        }
      }
    }
  }
}
