//
//  CALayer+LiveFrameChange.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/1/25.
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

private extension CALayer {

  private enum AssociateKey {
    static let animationsToken = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let positionToken = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let boundsToken = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let frameChangeBlocks = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let displayLayer = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let firstTickTime = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let tickCount = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let lastFrame = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let lastNotifiedFrames = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  }

  /// The token for the animations change listener.
  private var animationsToken: CancellableToken? {
    get { getAssociatedObject(for: AssociateKey.animationsToken) as? CancellableToken }
    set { setAssociatedObject(newValue, for: AssociateKey.animationsToken) }
  }

  /// The token for the position change listener.
  private var positionToken: CancellableToken? {
    get { getAssociatedObject(for: AssociateKey.positionToken) as? CancellableToken }
    set { setAssociatedObject(newValue, for: AssociateKey.positionToken) }
  }

  /// The token for the bounds change listener.
  private var boundsToken: CancellableToken? {
    get { getAssociatedObject(for: AssociateKey.boundsToken) as? CancellableToken }
    set { setAssociatedObject(newValue, for: AssociateKey.boundsToken) }
  }

  /// The token for the frame change blocks.
  private var frameChangeBlocks: OrderedDictionary<ObjectIdentifier, ValueCancellableToken<(CALayer, CGRect) -> Void>> {
    get {
      getAssociatedObject(for: AssociateKey.frameChangeBlocks) as? OrderedDictionary<ObjectIdentifier, ValueCancellableToken<(CALayer, CGRect) -> Void>> ?? OrderedDictionary<ObjectIdentifier, ValueCancellableToken<(CALayer, CGRect) -> Void>>()
    }
    set {
      setAssociatedObject(newValue, for: AssociateKey.frameChangeBlocks)
    }
  }

  /// The layer that can trigger display calls.
  private var displayLayer: DisplayLayer? {
    get { getAssociatedObject(for: AssociateKey.displayLayer) as? DisplayLayer }
    set { setAssociatedObject(newValue, for: AssociateKey.displayLayer) }
  }

  /// The first tick time.
  private var firstTickTime: TimeInterval {
    get { getAssociatedObject(for: AssociateKey.firstTickTime) as? TimeInterval ?? 0 }
    set { setAssociatedObject(newValue, for: AssociateKey.firstTickTime) }
  }

  /// The tick counter.
  private var tickCount: Int {
    get { getAssociatedObject(for: AssociateKey.tickCount) as? Int ?? 0 }
    set { setAssociatedObject(newValue, for: AssociateKey.tickCount) }
  }

  /// The last frame used for frame change blocks.
  private var lastFrame: CGRect {
    get { getAssociatedObject(for: AssociateKey.lastFrame) as? CGRect ?? CGRect.zero }
    set { setAssociatedObject(newValue, for: AssociateKey.lastFrame) }
  }

  /// The last notified frames for each block.
  private var lastNotifiedFrames: [ObjectIdentifier: CGRect] {
    get { getAssociatedObject(for: AssociateKey.lastNotifiedFrames) as? [ObjectIdentifier: CGRect] ?? [:] }
    set { setAssociatedObject(newValue, for: AssociateKey.lastNotifiedFrames) }
  }
}

public extension CALayer {

  /// Adds a block to be called when the layer's frame changes with animations in near real time.
  ///
  /// This method supports live frame update when the layer's frame is changed by Core Animation, specifically for key paths "position", "position.x", "position.y", "bounds", "bounds.size", "bounds.size.width", and "bounds.size.height" changes.
  ///
  /// This method should be called on the main thread.
  ///
  /// - Parameters:
  ///   - block: The block to be called when the frame changes. It will be called with the layer and the new frame.
  /// - Returns: A cancellable token that can be used to remove the block.
  @discardableResult
  func onLiveFrameChange<LayerType: CALayer>(_ block: @escaping (LayerType, CGRect) -> Void) -> CancellableToken {
    _onLiveFrameChange { layer, frame in
      guard let layer = layer as? LayerType else {
        ChouTi.assertFailure("expect layer type \(LayerType.self), got \(type(of: layer))")
        return
      }
      block(layer, frame)
    }
  }

  private func _onLiveFrameChange(_ block: @escaping (CALayer, CGRect) -> Void) -> CancellableToken {
    lastFrame = frame // set initial last frame

    let token = ValueCancellableToken(value: block) { [weak self] token in
      guard let self else {
        return
      }
      token.remove(from: &self.frameChangeBlocks)
      self.lastNotifiedFrames.removeValue(forKey: ObjectIdentifier(token))

      // stop frame observation if there's no callbacks
      if frameChangeBlocks.isEmpty {
        self.tearDownFrameObservation()
        self.tearDownDisplayLayer()
      }
    }
    token.store(in: &frameChangeBlocks)

    lastNotifiedFrames[ObjectIdentifier(token)] = frame // set initial last notified frame

    setUpFrameObservation()
    setUpDisplayLayer()

    return token
  }

  private func setUpFrameObservation() {
    if animationsToken == nil {
      // an animation can change without a frame change, such as when a paused animation is scrubbed or resumed
      animationsToken = onAnimationsChange { [weak self] _ in
        RunLoop.main.perform(inModes: [.common]) {
          self?.onFrameAnimationsChange()
        }
      }
    }

    if positionToken == nil {
      positionToken = onPositionChange { [weak self] layer, old, new in
        // schedule to the next run loop to make sure the animation added after the position change can be found
        // layer's implicit animation will be added to the next run loop
        //
        // schedule in the common run loop modes, otherwise the block won't run during event tracking run loop modes
        // (e.g. macOS window live resizing, iOS scrolling) and live frame updates would stall until tracking ends.
        RunLoop.main.perform(inModes: [.common]) {
          self?.onPositionChange(oldPosition: old, newPosition: new)
        }
      }
    }

    if boundsToken == nil {
      boundsToken = onBoundsChange { [weak self] layer, old, new in
        // schedule to the next run loop to make sure the animation added after the bounds change can be found
        // layer's implicit animation will be added to the next run loop
        //
        // schedule in the common run loop modes, otherwise the block won't run during event tracking run loop modes
        // (e.g. macOS window live resizing, iOS scrolling) and live frame updates would stall until tracking ends.
        RunLoop.main.perform(inModes: [.common]) {
          self?.onBoundsChange(oldBounds: old, newBounds: new)
        }
      }
    }
  }

  private func tearDownFrameObservation() {
    animationsToken?.cancel()
    animationsToken = nil
    positionToken?.cancel()
    positionToken = nil
    boundsToken?.cancel()
    boundsToken = nil
  }

  private func setUpDisplayLayer() {
    guard displayLayer == nil else {
      return
    }

    let displayLayer = DisplayLayer()
    insertSublayer(displayLayer, at: 0)
    self.displayLayer = displayLayer
  }

  private func tearDownDisplayLayer() {
    displayLayer?.removeFromSuperlayer()
    displayLayer = nil

    firstTickTime = 0
    tickCount = 0
  }

  private func onFrameAnimationsChange() {
    let maxDuration = getMaxAnimationDuration(keyPaths: Constants.positionKeyPaths + Constants.boundsKeyPaths)
    if maxDuration > 0, !frameChangeBlocks.isEmpty {
      startDisplayRun(for: maxDuration)
    }
  }

  private func onPositionChange(oldPosition: CGPoint, newPosition: CGPoint) {
    let maxDuration = getMaxAnimationDuration(keyPaths: Constants.positionKeyPaths)
    guard maxDuration > 0 else {
      // no position animation, use model value
      notifyFrameChangeBlocks(with: self.frame)
      return
    }

    startDisplayRun(for: maxDuration)
  }

  private func onBoundsChange(oldBounds: CGRect, newBounds: CGRect) {
    let maxDuration = getMaxAnimationDuration(keyPaths: Constants.boundsKeyPaths)
    guard maxDuration > 0 else {
      // no bounds animation, use model value
      notifyFrameChangeBlocks(with: self.frame)
      return
    }

    startDisplayRun(for: maxDuration)
  }

  /// Start (or extend) a display run so that `tick()` is called while the animation is in flight.
  ///
  /// - Parameter maxAnimationDuration: The max duration of the in-flight animations.
  private func startDisplayRun(for maxAnimationDuration: TimeInterval) {
    setUpDisplayLayer()
    guard let displayLayer else {
      ChouTi.assertFailure("missing display layer") // impossible, `setUpDisplayLayer()` ensures it
      return
    }

    if !displayLayer.isRunning {
      // reset the tick statistics so that the average tick duration reflects only this session's ticks.
      //
      // the reset in `tearDownDisplayLayer()` is not enough, an unrelated long-lived animation (e.g. opacity) can keep
      // the layer's animations non-empty so that the tick-based teardown never runs, leaving stale statistics that
      // would poison the next session's lookahead.
      firstTickTime = 0
      tickCount = 0
    }

    displayLayer.run(for: maxAnimationDuration * 1.5) { [weak self] in
      self?.tick()
    }
  }

  private func getMaxAnimationDuration(keyPaths: [String]) -> TimeInterval {
    animations()
      .filter { $0.animates(keyPaths: keyPaths) }
      .map(\.duration)
      .max() ?? 0
  }

  private func tick(now: TimeInterval = CACurrentMediaTime()) {
    if self.animationKeys() == nil {
      // no animation, meaning the animations are finished, notify with the model value to finalize the frame
      notifyFrameChangeBlocks(with: self.frame)
      tearDownDisplayLayer()
      return
    }

    // Tick Average Duration Calculation
    let tickTime = now

    if firstTickTime == 0 {
      firstTickTime = tickTime
    }

    let averageTickDuration: TimeInterval
    if tickCount == 0 {
      averageTickDuration = 0.016 // use 16ms as the average tick duration for the first tick
    } else {
      averageTickDuration = (tickTime - firstTickTime) / Double(tickCount)
    }

    tickCount += 1

    // Frame Calculation
    var xBase: CGFloat = self.position.x
    var yBase: CGFloat = self.position.y
    var xDelta: CGFloat = 0
    var yDelta: CGFloat = 0

    var widthBase: CGFloat = self.bounds.size.width
    var heightBase: CGFloat = self.bounds.size.height
    var widthDelta: CGFloat = 0
    var heightDelta: CGFloat = 0

    let frameKeyPaths = Constants.positionKeyPaths + Constants.boundsKeyPaths
    for animation in self.animations() where animation.animates(keyPaths: frameKeyPaths) {
      guard let animation = animation as? CABasicAnimation else {
        // the progress of other animations can't be computed ahead, so use the frame on screen
        notifyFrameChangeBlocks(with: presentation()?.frame ?? self.frame)
        return
      }

      guard animation.hasResolvedBeginTime() else {
        // skip the animation if it's not added in the render tree (begin time is negative)
        // use the last frame for the frame change blocks
        notifyFrameChangeBlocks(with: lastFrame)
        return
      }

      guard animation.speed == 1, animation.timeOffset == 0 else {
        // paused or scrubbed, use the frame on screen
        notifyFrameChangeBlocks(with: presentation()?.frame ?? self.frame)
        return
      }

      let beginTime = animation.beginTime
      let timeProgress = ((tickTime - beginTime + averageTickDuration) / animation.duration).clamped(to: 0 ... 1)
      let progress: Double = Double(animation.progress(for: Float(timeProgress)) ?? 1)

      switch animation.keyPath {
      case "position":
        let fromValue = (animation.fromValue as? CGPoint) ?? self.position
        let toValue = (animation.toValue as? CGPoint) ?? self.position

        if animation.isAdditive {
          xDelta += (fromValue.x - toValue.x) * (1 - progress)
          yDelta += (fromValue.y - toValue.y) * (1 - progress)
        } else {
          xBase = fromValue.x + (toValue.x - fromValue.x) * progress
          yBase = fromValue.y + (toValue.y - fromValue.y) * progress
        }
      case "position.x":
        let fromValue = (animation.fromValue as? CGFloat) ?? self.position.x
        let toValue = (animation.toValue as? CGFloat) ?? self.position.x

        if animation.isAdditive {
          xDelta += (fromValue - toValue) * (1 - progress)
        } else {
          xBase = fromValue + (toValue - fromValue) * progress
        }
      case "position.y":
        let fromValue = (animation.fromValue as? CGFloat) ?? self.position.y
        let toValue = (animation.toValue as? CGFloat) ?? self.position.y

        if animation.isAdditive {
          yDelta += (fromValue - toValue) * (1 - progress)
        } else {
          yBase = fromValue + (toValue - fromValue) * progress
        }
      case "bounds":
        let fromValue = (animation.fromValue as? CGRect) ?? self.bounds
        let toValue = (animation.toValue as? CGRect) ?? self.bounds

        // must use `size.width`/`size.height` instead of `width`/`height`
        // additive animations use negative values for the from/to deltas, and `CGRect.width`/`CGRect.height` return
        // normalized (absolute) values, which would flip the delta's sign.
        if animation.isAdditive {
          widthDelta += (fromValue.size.width - toValue.size.width) * (1 - progress)
          heightDelta += (fromValue.size.height - toValue.size.height) * (1 - progress)
        } else {
          widthBase = fromValue.size.width + (toValue.size.width - fromValue.size.width) * progress
          heightBase = fromValue.size.height + (toValue.size.height - fromValue.size.height) * progress
        }
      case "bounds.size":
        let fromValue = (animation.fromValue as? CGSize) ?? self.bounds.size
        let toValue = (animation.toValue as? CGSize) ?? self.bounds.size

        if animation.isAdditive {
          widthDelta += (fromValue.width - toValue.width) * (1 - progress)
          heightDelta += (fromValue.height - toValue.height) * (1 - progress)
        } else {
          widthBase = fromValue.width + (toValue.width - fromValue.width) * progress
          heightBase = fromValue.height + (toValue.height - fromValue.height) * progress
        }
      case "bounds.size.width":
        let fromValue = (animation.fromValue as? CGFloat) ?? self.bounds.size.width
        let toValue = (animation.toValue as? CGFloat) ?? self.bounds.size.width

        if animation.isAdditive {
          widthDelta += (fromValue - toValue) * (1 - progress)
        } else {
          widthBase = fromValue + (toValue - fromValue) * progress
        }
      case "bounds.size.height":
        let fromValue = (animation.fromValue as? CGFloat) ?? self.bounds.size.height
        let toValue = (animation.toValue as? CGFloat) ?? self.bounds.size.height

        if animation.isAdditive {
          heightDelta += (fromValue - toValue) * (1 - progress)
        } else {
          heightBase = fromValue + (toValue - fromValue) * progress
        }
      default:
        break
      }
    }

    let x = xBase + xDelta
    let y = yBase + yDelta

    let width = widthBase + widthDelta
    let height = heightBase + heightDelta

    let frameX = x - anchorPoint.x * width
    let frameY = y - anchorPoint.y * height

    let frame = CGRect(x: frameX, y: frameY, width: width, height: height)

    // Notify the frame change blocks
    notifyFrameChangeBlocks(with: frame)
  }

  private func notifyFrameChangeBlocks(with frame: CGRect) {
    for token in frameChangeBlocks.values {
      let tokenIdentifier = ObjectIdentifier(token)
      if let lastNotifiedFrame = lastNotifiedFrames[tokenIdentifier], lastNotifiedFrame == frame {
        continue
      }
      lastNotifiedFrames[tokenIdentifier] = frame
      token.value(self, frame)
    }

    lastFrame = frame
  }
}

// MARK: - Constants

private enum Constants {
  static let positionKeyPaths = ["position", "position.x", "position.y"]
  static let boundsKeyPaths = ["bounds", "bounds.size", "bounds.size.width", "bounds.size.height"]
}

// MARK: - Testing

#if DEBUG

extension CALayer.Test {

  var liveFrameChangeBlocksCount: Int {
    host.frameChangeBlocks.count
  }

  var liveFrameLastNotifiedFramesCount: Int {
    host.lastNotifiedFrames.count
  }

  /// Drives a live frame tick manually, as if the display layer ticked at the given time.
  ///
  /// - Parameter now: The tick time, in the same time space as the animation's resolved `beginTime`.
  func tick(now: TimeInterval) {
    host.tick(now: now)
  }

  /// Removes the display layer so that real render-driven ticks stop.
  func removeLiveFrameDisplayLayer() {
    host.tearDownDisplayLayer()
  }

  var liveFrameFirstTickTime: TimeInterval {
    host.firstTickTime
  }

  var liveFrameTickCount: Int {
    host.tickCount
  }
}

#endif

private extension CAAnimation {

  /// Returns whether the animation, or an animation in the group, animates one of the key paths.
  func animates(keyPaths: [String]) -> Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains { $0.animates(keyPaths: keyPaths) }
    }
    return (self as? CAPropertyAnimation)?.keyPath.map { keyPaths.contains($0) } ?? false
  }

  private static let beginTimeModeKey = String("emiTnigeb".reversed() + "Mode") // beginTimeMode

  func hasResolvedBeginTime() -> Bool {
    // non-zero: the begin time is used as set. it's zero when just added to the layer, until it's resolved at commit,
    //           or positive when set when added, as ComposeUI's animations do
    // absolute: the begin time is resolved to a positive time at commit
    // relative: the begin time is an offset from the commit, as UIKit sets when it pauses an animation

    guard let beginTimeMode = value(forKey: Self.beginTimeModeKey) as? String else {
      ChouTi.assertFailure("beginTimeMode is not set")
      return false
    }

    switch beginTimeMode {
    case "absolute",
         "non-zero":
      return beginTime > 0
    case "relative":
      return false
    default:
      ChouTi.assertFailure("unknown beginTimeMode: \(beginTimeMode)")
      return false
    }
  }
}
