//
//  CALayer+Shape.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 3/22/22.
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
import CoreGraphics
import QuartzCore

import ChouTi
@_spi(Private) import ComposeUI

private enum AssociateKey {
  static let shape = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  static let shapeMaskLayer = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  static let shapePathTracker = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
}

public extension CALayer {

  /// The shape of the layer.
  ///
  /// Setting a shape installs a shape-managed mask layer on the layer. The mask layer automatically follows the layer's
  /// bounds, including when the layer's bounds is animated.
  ///
  /// The shape API manages the layer's `mask`. Avoid setting the layer's `mask` directly when using the shape API.
  ///
  /// The interactions between the shape and the mask:
  /// - Setting a shape replaces the layer's existing mask, if any, with the shape-managed mask layer. This includes a
  ///   mask you set directly before setting the shape.
  /// - Setting the shape to `nil` removes the shape-managed mask layer. If the layer has no shape installed, or the
  ///   mask was changed externally after the shape was set, the current mask is left untouched, since the mask is not
  ///   managed by the shape API.
  /// - Changing the mask externally (removing or replacing) while a shape is installed breaks the shape: the mask no
  ///   longer follows the layer's bounds and the shape is no longer rendered. The shape is not restored automatically,
  ///   and reading `shape` still returns the previously set shape. The shape-managed mask layer is reinstalled the next
  ///   time the shape is set, via this property or `animateShape`.
  var shape: (any Shape)? {
    get {
      getAssociatedObject(for: AssociateKey.shape) as? (any Shape)
    }
    set {
      let oldShape = shape
      setAssociatedObject(newValue, for: AssociateKey.shape)
      updateShape(oldShape: oldShape)
      if shownBorder != nil { // also while the last border animates away
        updateBorder()
      }
    }
  }

  /// The mask layer installed by the `shape` API.
  ///
  /// This is used to distinguish the shape-managed mask layer from a mask layer set by the user directly, and to clean
  /// up the tracking of a previously installed mask layer if the mask is removed externally.
  private var shapeMaskLayer: BaseCAShapeLayer? {
    get {
      (getAssociatedObject(for: AssociateKey.shapeMaskLayer) as? WeakBox<BaseCAShapeLayer>)?.object
    }
    set {
      setAssociatedObject(newValue.map { WeakBox($0) }, for: AssociateKey.shapeMaskLayer)
    }
  }

  private func updateShape(oldShape: (any Shape)?) {
    switch (oldShape, shape) {
    case (nil, nil):
      // no shape before and after: nothing to do. don't touch the mask, since it's not installed by the shape API.
      break

    case (.some, nil):
      // remove shape.
      //
      // only remove the mask if it's still the shape-installed one: if the mask was replaced externally after the
      // shape was set, the replacement is a deliberate, later action, so removing the shape shouldn't destroy it.
      if mask === shapeMaskLayer {
        mask = nil
      }
      shapeMaskLayer = nil
      shapePathTracker = nil

    case (nil, .some):
      // none -> new shape
      setupMaskLayer()

    case (.some, .some(let newShape)):
      let existingMaskLayer = (mask as? CAShapeLayer).assertNotNil("should have mask layer")
      if let existingMaskLayer, existingMaskLayer === shapeMaskLayer {
        shapePathTracker?.sizedPath = Self.sizedPath(of: newShape)
      } else {
        // the mask is missing or replaced externally, reinstall the mask layer to restore the shape
        ChouTi.assert(existingMaskLayer == nil, "mask layer should be the shape-installed mask layer")
        setupMaskLayer()
      }
    }
  }

  private func setupMaskLayer() {
    guard let shape = self.shape else {
      ChouTi.assertFailure("shape is nil") // impossible, all call sites should have a shape
      return
    }

    let maskLayer = BaseCAShapeLayer()
    shapePathTracker = SizedPathTracker(hostLayer: self, pathLayer: maskLayer, sizedPath: Self.sizedPath(of: shape))
    setFullSizeMask(maskLayer)
    shapeMaskLayer = maskLayer
  }

  /// Returns a block that makes a shape's path for a size, for `SizedPathTracker.sizedPath`.
  ///
  /// - Parameter shape: The shape.
  /// - Returns: The block.
  private static func sizedPath(of shape: any Shape) -> (CGSize) -> CGPath {
    { size in shape.path(in: CGRect(origin: .zero, size: size)) }
  }

  /// Animate the shape of the layer.
  ///
  /// The layer's shape will be updated to the new shape. When the layer's size animates too, the shape follows it.
  /// Core Animation can't show both for two shapes whose paths have different segments. The layer has the new shape right
  /// away then, at the size on screen.
  ///
  /// - Note: If the layer's mask was changed externally after the shape was set, the animation is skipped and the
  ///   new shape is applied directly, reinstalling the shape-managed mask layer.
  ///
  /// - Parameters:
  ///   - fromShape: The from shape. If `nil`, the current shape will be used. Default is `nil`.
  ///   - toShape: The to shape.
  ///   - timing: The timing of the animation.
  func animateShape(from fromShape: (any Shape)? = nil, to toShape: any Shape, timing: AnimationTiming) {
    guard shape != nil || fromShape != nil else {
      ChouTi.assertFailure("layer has no shape and no from shape")
      return
    }
    if shape == nil {
      shape = fromShape
    }

    guard let shapePathTracker, let maskLayer = mask as? CAShapeLayer, maskLayer === shapeMaskLayer else {
      ChouTi.assertFailure("no mask layer")
      // the mask is missing or replaced externally, skip the animation and set the shape directly to restore the shape
      shape = toShape
      return
    }

    shapePathTracker.animate(from: fromShape.map { Self.sizedPath(of: $0) }, to: Self.sizedPath(of: toShape), timing: timing)
    shape = toShape
  }
}

extension CALayer {

  /// The tracker that makes the path of the layer's `shape`, `nil` when the layer has no shape. The mask has the path, and
  /// so has the border.
  fileprivate(set) var shapePathTracker: SizedPathTracker? {
    get { getAssociatedObject(for: AssociateKey.shapePathTracker) as? SizedPathTracker }
    set { setAssociatedObject(newValue, for: AssociateKey.shapePathTracker) }
  }
}
