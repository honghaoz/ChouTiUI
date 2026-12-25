//
//  FrameTicker.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi
@_spi(Private) import ComposeUI

/// Ticks for the frames that the screen shows, with the time that each frame is shown at.
///
/// A display link ticks for every frame, with the exact time. It isn't available before macOS 14 or for a layer without a
/// view, and it doesn't tick in a window that isn't visible. Core Animation's redraws of a layer tick instead then, for
/// fewer frames and with an estimated time.
final class FrameTicker {

  /// Whether the ticker ticks.
  var isRunning: Bool {
    // the system can drop the animation
    displayLayer?.animation(forKey: Constants.displayKey) != nil
  }

  private weak var layer: CALayer?
  private let onTick: (TimeInterval) -> Void

  /// Stops the display link, whose type isn't available before macOS 14.
  private var invalidateDisplayLink: (() -> Void)?
  private var lastDisplayLinkTickTime: TimeInterval = -.infinity

  /// Waits for the middle of a frame.
  private var displayLinkTimer: Timer?

  /// The layer that Core Animation redraws.
  private var displayLayer: DisplayLayer?
  private var firstDisplayTime: TimeInterval?
  private var displayCount = 0

  /// Initialize a ticker.
  ///
  /// - Parameters:
  ///   - layer: The layer to tick for. The ticker doesn't keep it alive.
  ///   - onTick: The block to call on a tick, with the time that the frame is shown at, in the layer's time space.
  init(layer: CALayer, onTick: @escaping (TimeInterval) -> Void) {
    self.layer = layer
    self.onTick = onTick
  }

  deinit {
    // the run loop retains the display link and the timer. the display layer goes away with its superlayer
    invalidateDisplayLink?()
    displayLinkTimer?.invalidate()
  }

  /// Starts to tick, until `stop()`.
  func start() {
    guard !isRunning else {
      return
    }
    stop()
    startDisplayLayer()
    startDisplayLink()
  }

  /// Stops ticking.
  func stop() {
    invalidateDisplayLink?()
    invalidateDisplayLink = nil
    lastDisplayLinkTickTime = -.infinity
    displayLinkTimer?.invalidate()
    displayLinkTimer = nil

    if let displayLayer {
      CATransaction.disableAnimations {
        displayLayer.removeFromSuperlayer()
      }
    }
    displayLayer = nil
    firstDisplayTime = nil
    displayCount = 0
  }

  // MARK: - Display Link

  private func startDisplayLink() {
    guard #available(macOS 14.0, *) else {
      return
    }

    let target = DisplayLinkTarget(ticker: self)
    let selector = #selector(DisplayLinkTarget.step(_:))
    #if canImport(AppKit)
    // the display link follows the screen of the view's window
    guard let displayLink = layer?.presentingView?.displayLink(target: target, selector: selector) else {
      return
    }
    #else
    let displayLink = CADisplayLink(target: target, selector: selector)
    #endif
    if #available(iOS 15.0, tvOS 15.0, *) {
      displayLink.preferredFrameRateRange = Animations.preferredFrameRateRange
    }
    displayLink.add(to: .main, forMode: .common)
    invalidateDisplayLink = { displayLink.invalidate() }
  }

  /// Handles a tick of the display link, by ticking in the middle of its frame.
  ///
  /// A change has to be committed before a refresh of the screen, and is shown at the one after it. The middle of a frame is
  /// the furthest from both refreshes, so the blocks can take a while and still be in time.
  ///
  /// - Parameters:
  ///   - targetTime: The time of the next refresh.
  ///   - frameDuration: The duration of a frame.
  func onDisplayLinkTick(targetTime: TimeInterval, frameDuration: TimeInterval) {
    let now = CACurrentMediaTime()
    lastDisplayLinkTickTime = now

    guard displayLinkTimer == nil else {
      return // the main thread is busy, and the timer is about to fire
    }
    let timer = Timer(timeInterval: max(targetTime - frameDuration / 2 - now, 0), repeats: false) { [weak self] _ in
      self?.displayLinkTimer = nil
      self?.tick(at: Self.shownTime(ofChangeAt: CACurrentMediaTime(), refreshTime: targetTime, frameDuration: frameDuration))
    }
    displayLinkTimer = timer
    RunLoop.main.add(timer, forMode: .common)
  }

  /// Returns the time at which the screen shows a change, the second refresh after it.
  ///
  /// - Parameters:
  ///   - time: The time of the change.
  ///   - refreshTime: The time of any refresh of the screen.
  ///   - frameDuration: The time between two refreshes.
  /// - Returns: The time of the refresh that shows the change.
  static func shownTime(ofChangeAt time: TimeInterval, refreshTime: TimeInterval, frameDuration: TimeInterval) -> TimeInterval {
    guard frameDuration > 0 else {
      return max(time, refreshTime)
    }
    return refreshTime + (((time - refreshTime) / frameDuration).rounded(.down) + 2) * frameDuration
  }

  // MARK: - Display Layer

  private func startDisplayLayer() {
    let displayLayer = DisplayLayer()
    displayLayer.onDisplay = { [weak self] _ in
      self?.onDisplayLayerTick()
    }
    CATransaction.disableAnimations {
      layer?.insertSublayer(displayLayer, at: 0)
    }
    self.displayLayer = displayLayer

    let animation = CABasicAnimation(keyPath: Constants.displayKey)
    animation.fromValue = 0
    animation.toValue = 1
    animation.duration = 1
    animation.repeatCount = .infinity
    animation.isRemovedOnCompletion = false // stay when the app goes to the background, to tick after it
    displayLayer.add(animation, forKey: Constants.displayKey)
  }

  private func onDisplayLayerTick() {
    let now = CACurrentMediaTime()
    let firstDisplayTime = firstDisplayTime ?? now
    self.firstDisplayTime = firstDisplayTime
    let averageDuration = displayCount > 0 ? (now - firstDisplayTime) / Double(displayCount) : Constants.defaultFrameDuration
    displayCount += 1

    guard now - lastDisplayLinkTickTime > Constants.displayLinkTimeout else {
      return // the display link ticks
    }
    // the average is long after a pause, such as in a window that was hidden
    tick(at: now + min(averageDuration, Constants.displayLinkTimeout))
  }

  /// Reports a tick in the layer's time space.
  ///
  /// - Parameter time: The time that the frame is shown at, in the time space of `CACurrentMediaTime()`.
  private func tick(at time: TimeInterval) {
    guard let layer else {
      return
    }
    onTick(layer.convertTime(time, from: nil))
  }

  // MARK: - Constants

  private enum Constants {

    /// The key path and the key of the display layer's animation.
    static let displayKey = "value"

    /// The duration of a frame before there are two to measure.
    static let defaultFrameDuration: TimeInterval = 0.016

    /// How long the display link can take to tick before the display layer ticks instead.
    static let displayLinkTimeout: TimeInterval = 0.1
  }
}

/// The target of a ticker's display link, which retains its target.
@available(macOS 14.0, *)
private final class DisplayLinkTarget: NSObject {

  private weak var ticker: FrameTicker?

  /// Initialize a target.
  ///
  /// - Parameter ticker: The ticker that the display link ticks for.
  init(ticker: FrameTicker) {
    self.ticker = ticker
  }

  @objc func step(_ displayLink: CADisplayLink) {
    ticker?.onDisplayLinkTick(targetTime: displayLink.targetTimestamp, frameDuration: displayLink.targetTimestamp - displayLink.timestamp)
  }
}
