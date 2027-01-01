//
//  CAShapeLayer+SizedPath.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

import QuartzCore

import ChouTi
import ComposeUI

extension CAShapeLayer {

  private enum AssociateKey {
    static let sizedPathTracker = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  }

  /// Returns the layer's path for a size. When it's set, the path follows the layer's size, also while the size animates.
  ///
  /// Set it again when the path changes for another reason than the size, such as a new corner radius. Avoid setting the
  /// layer's `path` directly while it's set.
  ///
  /// Example:
  /// ```swift
  /// layer.sizedPath = { size in CGPath(ellipseIn: CGRect(origin: .zero, size: size), transform: nil) }
  /// ```
  var sizedPath: ((CGSize) -> CGPath)? {
    get { sizedPathTracker?.sizedPath }
    set {
      guard let newValue else {
        sizedPathTracker = nil
        return
      }
      if let sizedPathTracker {
        sizedPathTracker.sizedPath = newValue
      } else {
        sizedPathTracker = SizedPathTracker(hostLayer: self, pathLayer: self, sizedPath: newValue)
      }
    }
  }

  /// Changes `sizedPath` to another path over time. The path follows the layer's size on the way.
  ///
  /// - Parameters:
  ///   - fromPath: Returns the path to start from, for a size. If `nil`, it starts from the path on screen.
  ///   - toPath: Returns the path to end at, for a size.
  ///   - timing: The timing of the change.
  func animateSizedPath(from fromPath: ((CGSize) -> CGPath)? = nil, to toPath: @escaping (CGSize) -> CGPath, timing: AnimationTiming) {
    if sizedPathTracker == nil {
      sizedPath = fromPath ?? toPath
    }
    sizedPathTracker?.animate(from: fromPath, to: toPath, timing: timing)
  }

  /// The tracker of `sizedPath`, for other layers to have the same path, see `SizedPathTracker.addPathLayer(_:)`.
  private(set) var sizedPathTracker: SizedPathTracker? {
    get { getAssociatedObject(for: AssociateKey.sizedPathTracker) as? SizedPathTracker }
    set { setAssociatedObject(newValue, for: AssociateKey.sizedPathTracker) }
  }
}
