//
//  ListRowMark.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/23/26.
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

/// The mark at the end of a row.
enum ListRowMark {

  case arrow
  case checkmark

  /// The mark's size.
  var size: CGSize {
    switch self {
    case .arrow:
      return CGSize(width: 9, height: 13)
    case .checkmark:
      return CGSize(width: 14, height: 14)
    }
  }

  /// The mark's path, in its size.
  var path: CGPath {
    let line = CGMutablePath()
    line.addLines(between: points)
    return line.copy(strokingWithWidth: Constants.lineWidth, lineCap: .butt, lineJoin: .miter, miterLimit: 10)
  }

  /// The points of the mark's line.
  private var points: [CGPoint] {
    switch self {
    case .arrow:
      return [CGPoint(x: 1.1, y: 1.1), CGPoint(x: 6.5, y: 6.5), CGPoint(x: 1.1, y: 11.9)]
    case .checkmark:
      return [CGPoint(x: 1.1, y: 7.8), CGPoint(x: 4.8, y: 11.5), CGPoint(x: 12.7, y: 0.9)]
    }
  }

  // MARK: - Constants

  private enum Constants {

    static let lineWidth: CGFloat = 2
  }
}
