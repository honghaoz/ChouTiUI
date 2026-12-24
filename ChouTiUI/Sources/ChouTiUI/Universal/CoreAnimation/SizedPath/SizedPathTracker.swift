//
//  SizedPathTracker.swift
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
@_spi(Private) import ComposeUI

/// Keeps a shape layer's path at its size, including while the size animates.
///
/// While the size animates, the layer has a path animation made from the size's animations, so Core Animation moves both
/// on the same frame. See `CALayer.sizedPathAnimation(of:at:under:sizedPath:)`.
final class SizedPathTracker {

  /// Returns the path for a size.
  var sizedPath: (CGSize) -> CGPath {
    didSet {
      updatePath()
      layer?.setNeedsLayout()
    }
  }

  private weak var layer: CAShapeLayer?

  private var animationsToken: CancellableToken?
  private var layoutToken: CancellableToken?
  private var boundsToken: CancellableToken?

  /// The token of the live frames, while the size has animations that a path animation can't be made from.
  private var liveFrameToken: CancellableToken?

  private var isUpdatingAnimation = false

  /// Initialize a tracker, and set the layer's path.
  ///
  /// - Parameters:
  ///   - layer: The layer whose path follows its size. The tracker doesn't retain it.
  ///   - sizedPath: Returns the path for a size.
  init(layer: CAShapeLayer, sizedPath: @escaping (CGSize) -> CGPath) {
    self.layer = layer
    self.sizedPath = sizedPath

    // order matters here, the methods are intercepted before the properties are observed, so that the interceptor only
    // changes the layer's class instead of `CALayer`'s methods, see `InstanceMethodInterceptor`
    animationsToken = layer.onAnimationsChange { [weak self] layer in
      if self?.isUpdatingAnimation == false {
        layer.setNeedsLayout()
      }
    }
    // the animation is made in the layout, right before the commit, when an animation without a begin time begins
    layoutToken = layer.onLayoutSublayers { [weak self] _ in
      self?.updateAnimation()
    }
    boundsToken = layer.onBoundsChange { [weak self] _, oldBounds, newBounds in
      if oldBounds.size != newBounds.size {
        self?.updatePath()
      }
    }

    updatePath()
    layer.setNeedsLayout()
  }

  deinit {
    boundsToken?.cancel()
    layoutToken?.cancel()
    animationsToken?.cancel()
    liveFrameToken?.cancel()
    removeAnimation()
  }

  /// Sets the path for the layer's size, or for the size on screen while there are live frames.
  private func updatePath() {
    guard let layer else {
      return
    }
    setPath(size: liveFrameToken == nil ? layer.bounds.size : layer.sizeOnScreen)
  }

  /// Sets the path without an implicit animation.
  ///
  /// - Parameter size: The size to make the path for.
  private func setPath(size: CGSize) {
    guard let layer else {
      return
    }
    layer.disableActions(for: "path") {
      layer.path = sizedPath(size)
    }
  }

  private func removeAnimation() {
    // the layer's animations count as changed even when there is nothing to remove
    if let layer, layer.animation(forKey: Constants.animationKey) != nil {
      layer.removeAnimation(forKey: Constants.animationKey)
    }
  }

  private func updateAnimation() {
    guard let layer else {
      return
    }

    isUpdatingAnimation = true
    defer { isUpdatingAnimation = false }

    let now = layer.currentTime
    let animations = layer.sizeAnimations(at: now)
    guard !animations.isEmpty else {
      removeAnimation()
      stopLiveFrames()
      return
    }

    guard let animation = layer.sizedPathAnimation(of: animations, at: now, under: layer.otherPathAnimations, sizedPath: sizedPath) else {
      removeAnimation()
      startLiveFrames()
      return
    }
    stopLiveFrames()
    layer.addWithOwnTiming(animation, forKey: Constants.animationKey)

    if !animation.isUncommitted, animations.contains(where: \.isUncommitted), !layer.isPaused {
      // some animations begin at the commit, a bit later than the time they are summed for. sum them again once it's known
      RunLoop.main.perform(inModes: [.common]) { [weak layer] in
        layer?.setNeedsLayout()
      }
    }
  }

  private func startLiveFrames() {
    if liveFrameToken == nil {
      liveFrameToken = layer?.onLiveFrameChange { [weak self] (layer: CAShapeLayer, frame) in
        // the frame has the transform
        self?.setPath(size: layer.isTransformed ? layer.sizeOnScreen : frame.size)
      }
    }
    updatePath()
  }

  private func stopLiveFrames() {
    guard liveFrameToken != nil else {
      return
    }
    liveFrameToken?.cancel()
    liveFrameToken = nil
    updatePath()
  }

  // MARK: - Constants

  fileprivate enum Constants {

    /// The key of the path animation.
    static let animationKey = "sizedPath"
  }
}

private extension CAShapeLayer {

  /// The animations of the path that aren't made from the size, such as when the shape animates.
  var otherPathAnimations: [CAAnimation] {
    (animationKeys() ?? []).filter { $0 != SizedPathTracker.Constants.animationKey }
      .compactMap { animation(forKey: $0) }
      .filter { $0.animates(["path"]) }
  }

  /// The size that the layer has on screen.
  var sizeOnScreen: CGSize {
    let now = currentTime
    return animatedSize(at: now, animations: sizeAnimations(at: now), commitTime: now) ?? presentation()?.bounds.size ?? bounds.size
  }
}
