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

  /// Returns the path that the layer's path changes from, for a size, while its progress animates.
  private var fromPath: ((CGSize) -> CGPath)?

  /// Whether the change from `fromPath` begins right away and isn't committed yet.
  private var beginsWithCommit = false

  private weak var layer: CAShapeLayer?

  private var animationsToken: CancellableToken?
  private var layoutToken: CancellableToken?
  private var boundsToken: CancellableToken?

  /// The token of the live frames, while the size has animations that a path animation can't be made from.
  private var liveFrameToken: CancellableToken?

  private var isUpdatingAnimation = false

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

  /// Changes to another path over time. It follows the layer's size on the way.
  ///
  /// - Parameters:
  ///   - fromPath: Returns the path to start from, for a size. If `nil`, it starts from the path on screen.
  ///   - toPath: Returns the path to end at, for a size.
  ///   - timing: The timing of the change.
  func animate(from fromPath: ((CGSize) -> CGPath)?, to toPath: @escaping (CGSize) -> CGPath, timing: AnimationTiming) {
    guard let layer else {
      return
    }
    self.fromPath = fromPath ?? shownPath()
    layer.removeAnimation(forKey: Constants.progressKey) // a timing without a duration doesn't replace it
    layer.animate(key: Constants.progressKey, keyPath: Constants.progressKey, timing: timing, from: { _ in CGFloat(0) }, to: { _ in CGFloat(1) }, model: nil)
    beginsWithCommit = timing.delay == 0
    sizedPath = toPath
  }

  /// Lets a change that isn't committed yet begin together with the size's animations, when they begin at the commit.
  ///
  /// - Parameter sizeAnimations: The layer's animations that change its size.
  private func beginMorph(with sizeAnimations: [CAAnimation]) {
    defer { beginsWithCommit = false }
    guard beginsWithCommit, !sizeAnimations.isEmpty, sizeAnimations.allSatisfy(\.isUncommitted),
          let layer, let progressAnimation = layer.animation(forKey: Constants.progressKey)?.copy() as? CABasicAnimation
    else {
      return
    }
    progressAnimation.beginTime = 0
    layer.addWithOwnTiming(progressAnimation, forKey: Constants.progressKey)
  }

  /// The change from another path, while it's on its way.
  private var morph: SizedPathMorph? {
    guard let fromPath, let progressAnimation = layer?.animation(forKey: Constants.progressKey) as? CABasicAnimation else {
      return nil
    }
    return SizedPathMorph(fromPath: fromPath, toPath: sizedPath, progressAnimation: progressAnimation)
  }

  /// Returns the path that the layer shows now, for any size.
  private func shownPath() -> (CGSize) -> CGPath {
    guard let layer, let morph else {
      return sizedPath
    }
    let now = layer.currentTime
    let progress = morph.progress(at: now, commitTime: now)
    let pathOnScreen = layer.presentation()?.path
    return { size in morph.path(for: size, progress: progress) ?? pathOnScreen ?? morph.toPath(size) }
  }

  /// Sets the path for the layer's size, or for the size on screen while there are live frames.
  private func updatePath() {
    guard let layer else {
      return
    }
    if liveFrameToken == nil {
      setPath(sizedPath(layer.bounds.size))
    } else {
      setPath(shownPath()(layer.sizeOnScreen))
    }
  }

  private func setPath(_ path: CGPath) {
    guard let layer else {
      return
    }
    layer.disableActions(for: "path") {
      layer.path = path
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
    beginMorph(with: animations)
    let morph = morph
    // there is no path between two paths with different segments, so that change doesn't follow a resize
    let followsSize = morph.map { $0.path(for: layer.bounds.size, progress: 0) != nil } ?? true
    guard !animations.isEmpty, followsSize else {
      if let morph {
        layer.addWithOwnTiming(morph.pathAnimation(for: layer.bounds.size), forKey: Constants.animationKey)
      } else {
        removeAnimation()
      }
      stopLiveFrames()
      return
    }

    guard let animation = layer.sizedPathAnimation(of: animations, at: now, morph: morph, sizedPath: sizedPath) else {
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
        guard let self else {
          return
        }
        setPath(shownPath()(layer.isTransformed ? layer.sizeOnScreen : frame.size))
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
  }
}

private extension CAShapeLayer {

  /// The size that the layer has on screen.
  var sizeOnScreen: CGSize {
    let now = currentTime
    return animatedSize(at: now, animations: sizeAnimations(at: now), commitTime: now) ?? presentation()?.bounds.size ?? bounds.size
  }
}
