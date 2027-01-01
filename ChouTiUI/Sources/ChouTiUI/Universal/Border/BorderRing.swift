//
//  BorderRing.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/31/26.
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

/// A ring that a layer draws along the inside of its edge, with its native border or the stroke of its path.
struct BorderRing {

  private enum Style {

    /// The layer's `borderWidth` and `borderColor`.
    case nativeBorder

    /// The layer's `lineWidth` and `strokeColor`. The line is centered on the path, and its outer half is cut off.
    case stroke
  }

  /// The layer that draws the ring.
  let layer: CALayer

  private let style: Style

  /// Makes the ring of a layer's native border.
  init(nativeBorderOf layer: CALayer) {
    self.layer = layer
    self.style = .nativeBorder
  }

  /// Makes the ring of a shape layer's stroke. Something else has to cut off the stroke's outer half.
  init(strokeOf layer: CAShapeLayer) {
    self.layer = layer
    self.style = .stroke
  }

  /// Sets the width and the color without an animation. Running animations go on.
  func set(width: CGFloat, color: CGColor?) {
    layer.disableActions(for: widthKeyPath, colorKeyPath) {
      layer.setValue(width * widthScale, forKeyPath: widthKeyPath)
      layer.setValue(color, forKeyPath: colorKeyPath)
    }
  }

  // MARK: - Animations

  /// Whether the width is animating. Every border animation has a width animation, also when the width stays the same.
  var isAnimating: Bool {
    (layer.animationKeys() ?? []).contains { propertyAnimation(forKey: $0)?.keyPath == widthKeyPath }
  }

  /// The color on screen while the color is animating, otherwise `nil`.
  var animatingColor: Color? {
    guard let animation = propertyAnimation(forKey: colorKeyPath) as? CABasicAnimation else {
      return nil
    }
    // a layer that isn't on screen yet has no presentation layer, its animation is at the start
    guard let color = layer.presentation()?.value(forKeyPath: colorKeyPath) ?? animation.fromValue else {
      return nil
    }
    return Color.from(cgColor: color as! CGColor) // swiftlint:disable:this force_cast
  }

  /// Animates the width from the one on screen. The animation adds to the running ones.
  ///
  /// - Parameters:
  ///   - width: The width to animate to.
  ///   - timing: The timing of the animation.
  ///   - completion: Called when the animation ends or is removed.
  func animateWidth(to width: CGFloat, timing: AnimationTiming, completion: @escaping () -> Void) {
    layer.animate(keyPath: widthKeyPath, to: width * widthScale, timing: timing) {
      $0.delegate = delegate(completion)
    }
  }

  /// Animates the color. The animation replaces the running one.
  ///
  /// - Parameters:
  ///   - fromColor: The color to animate from.
  ///   - toColor: The color to animate to.
  ///   - timing: The timing of the animation.
  func animateColor(from fromColor: Color, to toColor: Color, timing: AnimationTiming) {
    layer.removeAnimation(forKey: colorKeyPath) // a timing without a duration adds no animation that replaces it
    layer.animate(keyPath: colorKeyPath, timing: timing, from: { _ in fromColor.cgColor }, to: { _ in toColor.cgColor })
  }

  /// Moves the running animations of another ring to this ring, so that they go on when this ring takes its place.
  ///
  /// - Parameters:
  ///   - ring: The ring that this ring takes the place of.
  ///   - includesColor: Whether to move the color animation too. Otherwise, it's removed.
  ///   - completion: Called when a width animation ends or is removed.
  func takeOverAnimations(from ring: BorderRing, includesColor: Bool, completion: @escaping () -> Void) {
    for key in ring.layer.animationKeys() ?? [] {
      guard let animation = ring.propertyAnimation(forKey: key)?.copy() as? CABasicAnimation else {
        continue
      }
      switch animation.keyPath {
      case ring.widthKeyPath:
        let scale = widthScale / ring.widthScale
        animation.keyPath = widthKeyPath
        animation.fromValue = (animation.fromValue as? CGFloat).map { $0 * scale }
        animation.toValue = (animation.toValue as? CGFloat).map { $0 * scale }
        animation.delegate = delegate(completion) // a delegate is for one animation
        layer.addWithOwnTiming(animation, forKey: layer.uniqueAnimationKey(key: widthKeyPath))
      case ring.colorKeyPath:
        if includesColor {
          animation.keyPath = colorKeyPath
          layer.addWithOwnTiming(animation, forKey: colorKeyPath)
        }
      default:
        continue
      }
      ring.layer.removeAnimation(forKey: key)
    }
  }

  /// Removes the running animations, the ring has the width and the color that were set.
  func removeAnimations() {
    for key in layer.animationKeys() ?? [] {
      if let keyPath = propertyAnimation(forKey: key)?.keyPath, keyPath == widthKeyPath || keyPath == colorKeyPath {
        layer.removeAnimation(forKey: key)
      }
    }
  }

  // MARK: - Helpers

  private var widthKeyPath: String {
    switch style {
    case .nativeBorder:
      return "borderWidth"
    case .stroke:
      return "lineWidth"
    }
  }

  private var colorKeyPath: String {
    switch style {
    case .nativeBorder:
      return "borderColor"
    case .stroke:
      return "strokeColor"
    }
  }

  /// How much of the layer's width the ring's width is.
  private var widthScale: CGFloat {
    switch style {
    case .nativeBorder:
      return 1
    case .stroke:
      return 2
    }
  }

  private func delegate(_ completion: @escaping () -> Void) -> AnimationDelegate {
    AnimationDelegate(animationDidStop: { _, _ in completion() })
  }

  private func propertyAnimation(forKey key: String) -> CAPropertyAnimation? {
    layer.animation(forKey: key) as? CAPropertyAnimation
  }
}
