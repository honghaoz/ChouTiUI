//
//  CALayer+FullSizeLayer.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 7/12/25.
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

@_spi(Private) import ComposeUI

public extension CALayer {

  /// Adds a sublayer that fills the layer.
  ///
  /// The sublayer stays at the layer's bounds, also while they animate, for as long as it's a sublayer of the layer. To
  /// take it away, call `removeFromSuperlayer()` on it.
  ///
  /// - Parameters:
  ///   - sublayer: The sublayer to add.
  ///   - index: The index to insert the sublayer at. If it's `nil`, the sublayer is added to the top.
  ///   - expansion: How far the sublayer extends past each edge of the layer. The default value is 0.
  func addFullSizeSublayer(_ sublayer: CALayer, at index: UInt32? = nil, expandedBy expansion: CGFloat = 0) {
    keepFullSize(sublayer, expandedBy: expansion) {
      if let index {
        insertSublayer(sublayer, at: index)
      } else {
        addSublayer(sublayer)
      }
    }
  }

  /// Sets a mask that fills the layer.
  ///
  /// The mask stays at the layer's bounds, also while they animate, for as long as it's the layer's mask. To take it
  /// away, set the layer's `mask` to `nil`.
  ///
  /// - Parameters:
  ///   - maskLayer: The mask to set.
  ///   - expansion: How far the mask extends past each edge of the layer. The default value is 0.
  func setFullSizeMask(_ maskLayer: CALayer, expandedBy expansion: CGFloat = 0) {
    setFullSizeMask(maskLayer, expandedBy: expansion, corners: .own)
  }

  private func keepFullSize(_ layer: CALayer,
                            expandedBy expansion: CGFloat = 0,
                            corners: FullSizeLayerTracker.Corners = .own,
                            attach: () -> Void)
  {
    CATransaction.disableAnimations(attach) // disable the implicit animation to avoid ghost layer

    makeFullSizeLayerTrackerIfNeeded().track(layer, expandedBy: expansion, corners: corners)
  }
}

extension CALayer {

  /// Adds a sublayer to the top that fills the layer.
  ///
  /// - Parameters:
  ///   - sublayer: The sublayer to add.
  ///   - expansion: How far the sublayer extends past each edge of the layer. A corner radius that it gets from the layer
  ///     is larger by as much.
  ///   - corners: How the sublayer gets its corners.
  func addFullSizeSublayer(_ sublayer: CALayer, expandedBy expansion: CGFloat = 0, corners: FullSizeLayerTracker.Corners) {
    keepFullSize(sublayer, expandedBy: expansion, corners: corners) {
      if sublayer.superlayer !== self {
        addSublayer(sublayer)
      }
    }
  }

  /// Sets a mask that fills the layer.
  ///
  /// - Parameters:
  ///   - maskLayer: The mask to set.
  ///   - expansion: How far the mask extends past each edge of the layer. A corner radius that it gets from the layer is
  ///     larger by as much.
  ///   - corners: How the mask gets its corners.
  func setFullSizeMask(_ maskLayer: CALayer, expandedBy expansion: CGFloat = 0, corners: FullSizeLayerTracker.Corners) {
    keepFullSize(maskLayer, expandedBy: expansion, corners: corners) {
      if mask !== maskLayer {
        mask = maskLayer
      }
    }
  }

  /// Adds a sublayer that fills the layer like its background color does, including the round corners.
  ///
  /// - Parameters:
  ///   - sublayer: The sublayer to add.
  ///   - index: The index to insert the sublayer at.
  func addBackgroundSublayer(_ sublayer: CALayer, at index: UInt32) {
    keepFullSize(sublayer, corners: .hostUnlessClipped) {
      insertSublayer(sublayer, at: index)
    }
  }
}
