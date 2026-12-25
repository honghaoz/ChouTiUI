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
    static let ticker = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
    static let restTickCount = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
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

  /// The ticker that runs while the frame animates.
  private var ticker: FrameTicker? {
    get { getAssociatedObject(for: AssociateKey.ticker) as? FrameTicker }
    set { setAssociatedObject(newValue, for: AssociateKey.ticker) }
  }

  /// The number of ticks since the frame's animations came to rest, see `isAtRest(at:)`.
  private var restTickCount: Int {
    get { getAssociatedObject(for: AssociateKey.restTickCount) as? Int ?? 0 }
    set { setAssociatedObject(newValue, for: AssociateKey.restTickCount) }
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
  /// The block gets the frame that the layer has when the screen shows the block's changes. It has about half a screen frame
  /// of time, 4 ms at 120 Hz. When it takes longer, or the main thread is busy, its changes show late.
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

  /// Adds a block for live frames, see `onLiveFrameChange(_:)`, which checks the layer's type.
  ///
  /// - Parameter block: The block to be called with the layer and its new frame.
  /// - Returns: A cancellable token that can be used to remove the block.
  private func _onLiveFrameChange(_ block: @escaping (CALayer, CGRect) -> Void) -> CancellableToken {
    let token = ValueCancellableToken(value: block) { [weak self] token in
      guard let self else {
        return
      }
      token.remove(from: &self.frameChangeBlocks)
      self.lastNotifiedFrames.removeValue(forKey: ObjectIdentifier(token))

      // stop frame observation if there's no callbacks
      if frameChangeBlocks.isEmpty {
        self.tearDownFrameObservation()
        self.stopTicker()
      }
    }
    token.store(in: &frameChangeBlocks)

    setUpFrameObservation()

    if frameAnimations(at: currentTime).isEmpty {
      lastNotifiedFrames[ObjectIdentifier(token)] = frame // set initial last notified frame
    } else {
      // the frame already animates
      startTicker()
    }

    return token
  }

  private func setUpFrameObservation() {
    guard animationsToken == nil else {
      return
    }

    // update in the next run loop to make sure the animation added after a frame change can be found, also an implicit one.
    //
    // schedule in the common run loop modes, otherwise the block won't run during event tracking run loop modes
    // (e.g. macOS window live resizing, iOS scrolling) and live frame updates would stall until tracking ends.
    func scheduleUpdate(_ layer: CALayer) {
      RunLoop.main.perform(inModes: [.common]) { [weak layer] in
        layer?.updateTicker()
      }
    }

    animationsToken = onAnimationsChange { layer in scheduleUpdate(layer) }
    positionToken = onPositionChange { layer, _, _ in scheduleUpdate(layer) }
    boundsToken = onBoundsChange { layer, _, _ in scheduleUpdate(layer) }
  }

  private func tearDownFrameObservation() {
    animationsToken?.cancel()
    animationsToken = nil
    positionToken?.cancel()
    positionToken = nil
    boundsToken?.cancel()
    boundsToken = nil
  }

  /// Reports the frame on every tick while it animates, or once when it doesn't.
  private func updateTicker() {
    guard !frameChangeBlocks.isEmpty else {
      return
    }

    if frameAnimations(at: currentTime).isEmpty {
      notifyFrameChangeBlocks(with: self.frame)
      stopTicker()
    } else {
      restTickCount = 0
      startTicker()
    }
  }

  private func startTicker() {
    let ticker = ticker ?? FrameTicker(layer: self) { [weak self] time in
      self?.tick(at: time)
    }
    self.ticker = ticker
    ticker.start()
  }

  private func stopTicker() {
    ticker?.stop()
    ticker = nil
    restTickCount = 0
  }

  /// Reports the frame that's shown at a time.
  ///
  /// - Parameter time: The time, in the layer's time space.
  private func tick(at time: TimeInterval) {
    let now = currentTime
    let frameAnimations = frameAnimations(at: now)
    guard !frameAnimations.isEmpty else {
      // the animations are finished
      updateTicker()
      return
    }

    // the presentation layer has the frame on screen, which is late when the change shows
    let frame = animatedFrame(at: time, animations: frameAnimations, commitTime: now)
    notifyFrameChangeBlocks(with: frame ?? presentation()?.frame ?? self.frame)

    guard frameAnimations.allSatisfy({ $0.isAtRest(at: time) }) else {
      restTickCount = 0
      return
    }

    // the animations can stay forever. they're on screen after a few ticks
    restTickCount += 1
    if restTickCount >= Constants.maximumRestTickCount {
      stopTicker()
    }
  }

  /// Calls the blocks that haven't been called with the frame yet.
  ///
  /// - Parameter frame: The frame to report.
  private func notifyFrameChangeBlocks(with frame: CGRect) {
    for token in frameChangeBlocks.values {
      let tokenIdentifier = ObjectIdentifier(token)
      if let lastNotifiedFrame = lastNotifiedFrames[tokenIdentifier], lastNotifiedFrame == frame {
        continue
      }
      lastNotifiedFrames[tokenIdentifier] = frame
      token.value(self, frame)
    }
  }
}

// MARK: - Constants

private enum Constants {

  /// The number of ticks after which an animation at rest is on screen.
  static let maximumRestTickCount = 3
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

  /// Reports the frame that's shown at a time, as on a tick.
  ///
  /// - Parameter time: The time, in the layer's time space.
  func tickLiveFrame(at time: TimeInterval) {
    host.tick(at: time)
  }

  /// Stops the live frame ticks, until the layer's animations change.
  func stopLiveFrameTicks() {
    host.stopTicker()
  }

  /// Whether the live frames tick.
  var isLiveFrameTicking: Bool {
    host.ticker != nil
  }
}

#endif
