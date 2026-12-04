//
//  PageTransition.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/3/26.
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

import Foundation
import QuartzCore

import ChouTi
@_spi(Private) import ComposeUI

/// The animations of a page transition, such as a push.
///
/// They all begin once they are on screen, so they begin together, and nothing runs ahead of a page that is slow to lay
/// out.
@MainActor
enum PageTransition {

  /// The duration of a slide, which runs until the spring settles so that it doesn't jump at the end.
  nonisolated static let slideDuration: TimeInterval = Constants.spring.settlingDuration()

  /// Slides a layer to where it is. Slides add up, so a layer that turns around keeps its speed. A layer that was moved
  /// away comes back.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - offset: Where the slide begins, from where the layer is.
  ///   - key: The key of the animation.
  ///   - end: The block to call once the slide ends.
  static func slide(_ layer: CALayer, from offset: CGPoint, key: String = Constants.positionKeyPath, end: BlockVoid? = nil) {
    layer.removeAnimation(forKey: Constants.awayKey)
    layer.animate(
      key: key,
      keyPath: Constants.positionKeyPath,
      timing: AnimationTiming(timing: .spring(Constants.spring, duration: slideDuration)),
      from: { _ in offset },
      to: { _ in .zero },
      model: { $0.position },
      updateAnimation: {
        $0.isAdditive = true
        $0.beginTime = Constants.beginTime
        if let end {
          $0.delegate = AnimationDelegate(animationDidStop: { _, _ in end() })
        }
      }
    )
  }

  /// Moves a layer away from where it is, and slides it there.
  ///
  /// Only animations move the layer, so it stays where it is for the layout, and AppKit, which lets go of what a view
  /// outside the window drew, keeps the drawing.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - offset: Where the layer goes, from where it is.
  ///   - end: The block to call once the slide ends.
  static func slideAway(_ layer: CALayer, to offset: CGPoint, end: BlockVoid? = nil) {
    slide(layer, from: CGPoint(x: -offset.x, y: -offset.y), end: end)

    let animation = CABasicAnimation(keyPath: Constants.positionKeyPath)
    animation.fromValue = offset
    animation.toValue = offset
    animation.isAdditive = true
    animation.duration = .infinity
    animation.beginTime = Constants.beginTime
    layer.add(animation, forKey: Constants.awayKey)
  }

  /// Fades a layer.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - opacity: The opacity to fade, such as the shadow's.
  ///   - startOpacity: The opacity to start from, or `nil` for the one that the layer shows.
  ///   - endOpacity: The opacity to end with.
  ///   - delay: The time to wait before the fade.
  ///   - duration: The duration of the fade, without the delay.
  ///   - curve: The curve of the fade.
  static func fade(_ layer: CALayer,
                   opacity: ReferenceWritableKeyPath<CALayer, Float> = \.opacity,
                   from startOpacity: Float? = nil,
                   to endOpacity: Float,
                   delay: TimeInterval = 0,
                   duration: TimeInterval,
                   curve: CAMediaTimingFunctionName)
  {
    let startOpacity = startOpacity ?? (layer.presentation() ?? layer)[keyPath: opacity]
    layer[keyPath: opacity] = endOpacity

    // the delay is a part of the animation, since the begin time of a delayed one isn't when it's on screen
    let keyPath = keyPath(of: opacity)
    let animation = CAKeyframeAnimation(keyPath: keyPath)
    animation.values = [startOpacity, startOpacity, endOpacity]
    animation.keyTimes = [0, NSNumber(value: delay / (delay + duration)), 1]
    animation.timingFunctions = [CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(name: curve)]
    animation.duration = delay + duration
    animation.beginTime = Constants.beginTime
    layer.add(animation, forKey: keyPath)
  }

  /// Stops the fade of a layer, so it shows the opacity that the fade ends with.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - opacity: The opacity that fades.
  static func stopFade(_ layer: CALayer, opacity: ReferenceWritableKeyPath<CALayer, Float> = \.opacity) {
    layer.removeAnimation(forKey: keyPath(of: opacity))
  }

  /// The key path of an opacity, for Core Animation.
  ///
  /// - Parameter opacity: The opacity.
  /// - Returns: The key path.
  private static func keyPath(of opacity: ReferenceWritableKeyPath<CALayer, Float>) -> String {
    NSExpression(forKeyPath: opacity).keyPath
  }

  // MARK: - Constants

  private enum Constants {

    /// Core Animation replaces 0 with the time that the animation gets on screen.
    static let beginTime: CFTimeInterval = 0

    static let positionKeyPath = "position"

    /// The key of the animation that keeps a layer away from where it is.
    static let awayKey = "page-transition-away"

    /// The spring of a slide.
    static let spring = SpringDescriptor(mass: 3, stiffness: 1000, damping: 500)
  }
}
