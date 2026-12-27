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
/// on the same frame. See `CALayer.sizedPathAnimation(of:at:morph:sizedPath:)`.
final class SizedPathTracker {

  /// Returns the path for a size.
  var sizedPath: (CGSize) -> CGPath {
    didSet {
      updatePath()
      layer?.setNeedsLayout()
    }
  }

  /// Returns the path that the layer's path changes from, for a size, while its progress animates.
  private var fromPath: ((CGSize) -> CGPath?)?

  /// The number of changes that were on their way when the next one began, all of which are part of `fromPath`.
  private var interruptedCount = 0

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
    layer?.removeAnimation(forKey: Constants.progressKey)
  }

  // MARK: - Morph

  /// Changes to another path over time. It follows the layer's size on the way.
  ///
  /// When Core Animation can't show the change along with a resize, the path is the new one right away.
  ///
  /// - Parameters:
  ///   - fromPath: Returns the path to start from, for a size. If `nil`, it starts from the path on screen.
  ///   - toPath: Returns the path to end at, for a size.
  ///   - timing: The timing of the change.
  func animate(from fromPath: ((CGSize) -> CGPath)?, to toPath: @escaping (CGSize) -> CGPath, timing: AnimationTiming) {
    guard let layer else {
      return
    }
    if let fromPath {
      self.fromPath = fromPath
      interruptedCount = 0
    } else {
      self.fromPath = shownPath()
    }
    layer.removeAnimation(forKey: Constants.progressKey) // a timing without a duration doesn't replace it
    layer.animate(key: Constants.progressKey, keyPath: Constants.progressKey, timing: timing, from: { _ in CGFloat(0) }, to: { _ in CGFloat(1) }, model: nil)
    if timing.delay == 0, let animation = layer.animation(forKey: Constants.progressKey)?.copy() as? CABasicAnimation {
      // begin at the commit, like a resize that is added along with it
      animation.beginTime = 0
      layer.addWithOwnTiming(animation, forKey: Constants.progressKey)
    }
    sizedPath = toPath
  }

  /// Returns the change from another path, while it's on its way.
  ///
  /// - Parameter now: The current time, in the layer's time space.
  /// - Returns: The change, or `nil` when there is none.
  private func morph(at now: TimeInterval) -> SizedPathMorph? {
    guard let fromPath, let progressAnimation = layer?.animation(forKey: Constants.progressKey) as? CABasicAnimation else {
      return nil
    }
    return SizedPathMorph(fromPath: fromPath, toPath: sizedPath, progressAnimation: progressAnimation, commitTime: now)
  }

  private func endMorph() {
    fromPath = nil
    layer?.removeAnimation(forKey: Constants.progressKey)
  }

  /// Returns the path that the layer shows now, for the next change to start from.
  ///
  /// - Returns: The path for a size, or `nil` for the sizes that it isn't known for.
  private func shownPath() -> (CGSize) -> CGPath? {
    guard let layer else {
      interruptedCount = 0
      return sizedPath
    }
    let now = layer.currentMediaTime
    guard let morph = morph(at: now), case let progress = morph.progress(at: now), progress != 1 else {
      interruptedCount = 0
      return sizedPath
    }
    let sizeOnScreen = layer.sizeOnScreen
    let path = morph.path(for: sizeOnScreen, progress: progress)
    // the path of every interrupted change is made again for each keyframe, so stop at some point
    if path != nil, interruptedCount < Constants.maximumInterruptedCount {
      interruptedCount += 1
      return { morph.path(for: $0, progress: progress) }
    }
    interruptedCount = 0
    let fixedPath = path ?? layer.presentation()?.path
    return { $0 == sizeOnScreen ? fixedPath : nil }
  }

  // MARK: - Path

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

    let now = layer.currentMediaTime
    let morph = morph(at: now)
    if morph == nil {
      fromPath = nil
    }

    // a layer that only moves can have size animations too
    let sizeAnimations = layer.sizeAnimations().filter { !$0.keepsSize }
    guard !sizeAnimations.isEmpty else {
      if let morph {
        layer.addWithOwnTiming(morph.pathAnimation(for: layer.bounds.size), forKey: Constants.animationKey)
      } else {
        removeAnimation()
      }
      stopLiveFrames()
      return
    }

    var animations = sizeAnimations
    var animation: CAAnimation?
    if let morph {
      animations.append(morph.progressAnimation)
      animation = layer.sizedPathAnimation(of: sizeAnimations, at: now, morph: morph, sizedPath: sizedPath)
      if animation == nil {
        // the path can't change on its way, but it can still follow the size
        endMorph()
      }
    }
    guard let animation = animation ?? layer.sizedPathAnimation(of: sizeAnimations, at: now, sizedPath: sizedPath) else {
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

  private enum Constants {

    /// The key of the path animation.
    static let animationKey = "sizedPath"

    /// The key and the key path of the animation that tells how far the path is on its way from another path.
    static let progressKey = "sizedPathProgress"

    /// The most interrupted changes that a path is made from.
    static let maximumInterruptedCount = 8
  }
}

private extension CAAnimation {

  /// Whether the animation adds nothing to the size, see `animateFrame(to:timing:)`.
  var keepsSize: Bool {
    guard let animation = self as? CABasicAnimation, animation.isAdditive else {
      return false
    }
    return animation.fromValue as? CGSize == .zero && animation.toValue as? CGSize == .zero
  }
}

private extension CAShapeLayer {

  /// The size that the layer has on screen.
  var sizeOnScreen: CGSize {
    let now = currentMediaTime
    return animatedSize(at: now, animations: sizeAnimations(), commitTime: now) ?? presentation()?.bounds.size ?? bounds.size
  }
}
