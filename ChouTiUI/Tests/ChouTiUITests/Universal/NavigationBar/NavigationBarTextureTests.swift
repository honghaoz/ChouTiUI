//
//  NavigationBarTextureTests.swift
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

import CoreGraphics

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class NavigationBarTextureTests: XCTestCase {

  func test_image() throws {
    // given: the texture's image
    let image = NavigationBarTexture.image

    // then: it has two pixels in a point
    expect(image.size) == CGSize(width: 128, height: 128)
    #if canImport(AppKit)
    let cgImage = try image.cgImage(forProposedRect: nil, context: nil, hints: nil).unwrap()
    #else
    let cgImage = try image.cgImage.unwrap()
    #endif
    expect(cgImage.width) == 256
    expect(cgImage.height) == 256

    // then: it is made of the pixels
    let data = try (cgImage.dataProvider?.data as Data?).unwrap()
    expect([UInt8](data.prefix(256))) == Array(NavigationBarTexture.makePixels().prefix(256))
  }

  func test_pixels() {
    // given: the pixels
    let pixels = NavigationBarTexture.makePixels()

    // then: they vary a little around a middle gray
    expect(pixels.count) == 256 * 256
    let mean = pixels.reduce(0) { $0 + Double($1) } / Double(pixels.count)
    let variance = pixels.reduce(0) { $0 + (Double($1) - mean) * (Double($1) - mean) } / Double(pixels.count)
    expect(abs(mean - 104.5) < 0.2) == true
    expect(abs(variance.squareRoot() - 12) < 0.2) == true

    // then: they are the same each time
    expect(NavigationBarTexture.makePixels()) == pixels
  }
}
