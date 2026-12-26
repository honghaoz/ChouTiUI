//
//  CALayer+BackgroundColor.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 3/24/22.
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

/**
 Extends `CALayer` to support unified background color.
 */

private enum AssociateKey {
  static let background = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  static let backgroundGradientLayer = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
}

public extension CALayer {

  /// The unified background color of this layer.
  ///
  /// Setting a solid color updates the layer's `backgroundColor`. Setting a gradient color installs a gradient layer
  /// at the bottom of the layer that tracks the layer's bounds.
  ///
  /// Setting another color ends a running `animateBackground(from:to:timing:)` that involves a gradient.
  ///
  /// - Note: Don't set the layer's `backgroundColor` directly when using this property: doing so leaves the stored
  ///   `background` value out of sync with the layer's actual background.
  var background: UnifiedColor? {
    get {
      getAssociatedObject(for: AssociateKey.background) as? UnifiedColor
    }
    set {
      if (newValue ?? .color(.clear)) == background, backgroundGradientLayer?.isAnimatingGradient == true {
        return // the animation is on its way to this color
      }
      setBackground(newValue)
    }
  }

  /// The gradient layer used as the background layer, `nil` when the background is neither a gradient nor animating from
  /// one.
  @_spi(Private)
  private(set) var backgroundGradientLayer: BaseCAGradientLayer? {
    get {
      getAssociatedObject(for: AssociateKey.backgroundGradientLayer) as? BaseCAGradientLayer
    }
    set {
      setAssociatedObject(newValue, for: AssociateKey.backgroundGradientLayer)
    }
  }

  /// Sets the background and ends a running animation that involves a gradient.
  ///
  /// - Parameter newBackground: The new background.
  private func setBackground(_ newBackground: UnifiedColor?) {
    setAssociatedObject(newBackground, for: AssociateKey.background)

    switch newBackground {
    case nil:
      removeBackgroundGradientLayer()
      backgroundColor = nil
      isOpaque = false
    case .color(let color):
      removeBackgroundGradientLayer()
      backgroundColor = color.cgColor
      isOpaque = color.isOpaque
    case .gradient(let gradient):
      // a solid color's animation would show behind the gradient
      removeAnimation(forKey: Constants.backgroundColorKeyPath)
      backgroundColor = nil
      isOpaque = false
      makeBackgroundGradientLayerIfNeeded().setGradient(gradient.gradientColor)
    }
  }

  private func makeBackgroundGradientLayerIfNeeded() -> BaseCAGradientLayer {
    if let backgroundGradientLayer {
      return backgroundGradientLayer
    }
    let gradientLayer = BaseCAGradientLayer()
    addBackgroundSublayer(gradientLayer, at: 0)
    backgroundGradientLayer = gradientLayer
    return gradientLayer
  }

  private func removeBackgroundGradientLayer() {
    guard let backgroundGradientLayer else {
      return
    }
    CATransaction.disableAnimations {
      backgroundGradientLayer.removeFromSuperlayer()
    }
    self.backgroundGradientLayer = nil
    // the animation that holds back the solid color while the gradient animates to it
    removeAnimation(forKey: Constants.backgroundColorKeyPath)
  }
}

public extension CALayer {

  /// Set layer's background color.
  /// - Parameter color: The color or nil (to clear the background color).
  @inlinable
  @inline(__always)
  func setBackgroundColor(_ color: Color?) {
    background = color?.unifiedColor
  }

  /// Set layer's background color to linear gradient color.
  /// - Parameter color: The linear gradient color.
  @inlinable
  @inline(__always)
  func setBackgroundColor(_ color: LinearGradientColor) {
    background = .linearGradient(color)
  }

  /// Set layer's background color to radial gradient color.
  /// - Parameter color: The radial gradient color.
  @inlinable
  @inline(__always)
  func setBackgroundColor(_ color: RadialGradientColor) {
    background = .radialGradient(color)
  }

  /// Set layer's background color to angular gradient color.
  /// - Parameter color: The angular gradient color.
  @inlinable
  @inline(__always)
  func setBackgroundColor(_ color: AngularGradientColor) {
    background = .angularGradient(color)
  }

  /// Remove layer's background color.
  func removeBackgroundColor() {
    background = nil
  }
}

// MARK: - Animations

public extension CALayer {

  /// Animate the background color of the layer.
  ///
  /// The layer's `background` property will be updated to the new color.
  ///
  /// - Note: Animating from one gradient to another requires both gradients to have the same type (e.g. linear -> linear).
  ///   For mismatched types (e.g. linear -> radial), the background is updated to the new value without animation.
  ///
  /// - Parameters:
  ///   - fromColor: The from color. If `nil`, the current background color will be used. Default is `nil`.
  ///   - toColor: The to color. If `nil`, the background color will be cleared.
  ///   - timing: The timing of the animation.
  func animateBackground(from fromColor: UnifiedColor? = nil, to toColor: UnifiedColor?, timing: AnimationTiming) {
    let fromColor = fromColor ?? backgroundOnScreen
    let toColor = toColor ?? .color(.clear)

    CATransaction.disableAnimations { // disable the implicit animation
      switch (fromColor, toColor) {
      case (.color(let fromSolidColor), .color(let toSolidColor)):
        setBackground(toColor)
        animate(
          keyPath: Constants.backgroundColorKeyPath,
          timing: timing,
          from: { _ in fromSolidColor.cgColor },
          to: { _ in toSolidColor.cgColor }
        )

      case (.color(let fromSolidColor), .gradient(let toGradientColor)):
        setBackground(toColor)
        let toGradient = Gradient(toGradientColor.gradientColor)
        makeBackgroundGradientLayerIfNeeded().animateGradient(from: toGradient.filled(with: fromSolidColor), to: toGradient, timing: timing)

      case (.gradient(let fromGradientColor), .color(let toSolidColor)):
        animateBackground(from: fromGradientColor.gradientColor, to: toSolidColor, timing: timing)

      case (.gradient(let fromGradientColor), .gradient(let toGradientColor)):
        setBackground(toColor)

        ChouTi.assert(fromGradientColor.gradientLayerType == toGradientColor.gradientLayerType, "mismatch gradient layer type")
        guard fromGradientColor.gradientLayerType == toGradientColor.gradientLayerType else {
          // can't animate between different gradient layer types
          return
        }
        makeBackgroundGradientLayerIfNeeded().animateGradient(
          from: Gradient(fromGradientColor.gradientColor),
          to: Gradient(toGradientColor.gradientColor),
          timing: timing
        )
      }
    }
  }

  /// Animates the background from a gradient to a solid color.
  ///
  /// The gradient layer animates to the solid color while the layer's own background color is held back, so that only one
  /// of them shows at any time. When the animations end, the gradient layer is clear and the background color shows.
  ///
  /// - Parameters:
  ///   - fromGradientColor: The gradient to animate from.
  ///   - toSolidColor: The solid color to animate to.
  ///   - timing: The timing of the animation.
  private func animateBackground(from fromGradientColor: GradientColorType, to toSolidColor: Color, timing: AnimationTiming) {
    setAssociatedObject(UnifiedColor.color(toSolidColor), for: AssociateKey.background)

    var beginTime: CFTimeInterval = 0
    animate(
      keyPath: Constants.backgroundColorKeyPath,
      timing: timing,
      from: { _ in Color.clear.cgColor },
      to: { _ in Color.clear.cgColor },
      model: { _ in toSolidColor.cgColor },
      updateAnimation: { beginTime = $0.beginTime }
    )
    isOpaque = toSolidColor.isOpaque

    let gradientLayer = makeBackgroundGradientLayerIfNeeded()
    gradientLayer.setGradient(fromGradientColor)
    let fromGradient = Gradient(fromGradientColor)
    gradientLayer.animateGradient(
      from: fromGradient,
      to: fromGradient.filled(with: toSolidColor),
      model: fromGradient.filled(with: .clear),
      timing: timing,
      beginTime: beginTime,
      completion: { [weak self, weak gradientLayer] in
        // another animation can have taken over the gradient layer
        guard let self, let gradientLayer, gradientLayer === backgroundGradientLayer, !gradientLayer.isAnimatingGradient else {
          return
        }
        if case .gradient = background {
          return
        }
        removeBackgroundGradientLayer()
      }
    )
    if !gradientLayer.isAnimatingGradient {
      removeBackgroundGradientLayer() // the timing has no duration
    }
  }

  /// The background color on screen, while an animation can run.
  private var backgroundOnScreen: UnifiedColor {
    if let backgroundGradientLayer, backgroundGradientLayer.isAnimatingGradient, let shownLayer = backgroundGradientLayer.presentation() {
      let gradient = Gradient(shownLayer)
      switch shownLayer.type {
      case .axial:
        return .linearGradient(LinearGradientColor(colors: gradient.colors, locations: gradient.locations, startPoint: gradient.startPoint, endPoint: gradient.endPoint))
      case .radial:
        return .radialGradient(RadialGradientColor(colors: gradient.colors, locations: gradient.locations, startPoint: gradient.startPoint, endPoint: gradient.endPoint))
      case .conic:
        return .angularGradient(AngularGradientColor(colors: gradient.colors, locations: gradient.locations, startPoint: gradient.startPoint, endPoint: gradient.endPoint))
      default:
        ChouTi.assertFailure("unsupported gradient type: \(shownLayer.type)")
      }
    }
    // a gradient layer that isn't on screen yet has no presentation layer, the layer's own color still shows
    let isAnimating = backgroundGradientLayer?.isAnimatingGradient == true || animation(forKey: Constants.backgroundColorKeyPath) != nil
    if isAnimating, let shownLayer = presentation() {
      return .color(Color.from(cgColor: shownLayer.backgroundColor ?? Color.clear.cgColor))
    }
    return background ?? .color(Color.from(cgColor: backgroundColor ?? Color.clear.cgColor))
  }
}

// MARK: - Gradient

/// The values of a gradient that animate.
private struct Gradient {

  var colors: [Color]
  var locations: [CGFloat]
  var startPoint: UnitPoint
  var endPoint: UnitPoint

  init(_ gradientColor: GradientColorType) {
    colors = gradientColor.colors
    locations = gradientColor.locationNSNumbers.map { CGFloat($0.doubleValue) }
    startPoint = gradientColor.startPoint
    endPoint = gradientColor.endPoint
  }

  init(_ layer: CAGradientLayer) {
    colors = (layer.colors ?? []).map { Color.from(cgColor: $0 as! CGColor) } // swiftlint:disable:this force_cast
    locations = (layer.locations ?? []).map { CGFloat($0.doubleValue) }
    startPoint = UnitPoint(x: layer.startPoint.x, y: layer.startPoint.y)
    endPoint = UnitPoint(x: layer.endPoint.x, y: layer.endPoint.y)
  }

  /// Returns the gradient that looks like a solid color.
  ///
  /// - Parameter solidColor: The solid color.
  /// - Returns: The gradient, with the same locations and points.
  func filled(with solidColor: Color) -> Gradient {
    var gradient = self
    // a clear color is black underneath, so an animation to or from it darkens the gradient. the gradient's own colors
    // only fade
    gradient.colors = solidColor.cgColor.alpha == 0
      ? colors.map { $0.withAlphaComponent(0) }
      : colors.map { _ in solidColor }
    return gradient
  }

  /// Whether some of the colors are nearly clear and others aren't.
  ///
  /// Mixed with its opacity, a nearly clear color becomes the other color at once. Next to a color that isn't clear, that
  /// shows as a jump, since a gradient's colors blend into each other without their opacity.
  var isPartlyClear: Bool {
    let nearlyClearCount = colors.filter { $0.cgColor.alpha < Constants.nearlyClearOpacity }.count
    return nearlyClearCount > 0 && nearlyClearCount < colors.count
  }

  /// Returns the gradient with more color stops, which looks the same.
  ///
  /// - Parameter count: The number of color stops to have.
  /// - Returns: The gradient.
  func padded(to count: Int) -> Gradient {
    var gradient = self
    gradient.colors = colors.padded(to: count)
    gradient.locations = locations.padded(to: count)
    return gradient
  }
}

private extension CAGradientLayer {

  /// Whether `animateGradient` is running.
  var isAnimatingGradient: Bool {
    animation(forKey: Constants.colorsKeyPath) != nil
  }

  /// Sets the gradient and ends a running animation of it.
  ///
  /// - Parameter gradientColor: The new gradient.
  func setGradient(_ gradientColor: GradientColorType) {
    removeGradientAnimations()
    setBackgroundGradientColor(gradientColor)
  }

  /// Animates the gradient.
  ///
  /// - Parameters:
  ///   - fromGradient: The gradient to animate from.
  ///   - toGradient: The gradient to animate to.
  ///   - model: The gradient to have when the animation ends. If `nil`, it's the gradient to animate to.
  ///   - timing: The timing of the animation.
  ///   - beginTime: The begin time of the animation. If `nil`, it begins as the timing says.
  ///   - completion: Called when the animation ends or is replaced.
  func animateGradient(from fromGradient: Gradient,
                       to toGradient: Gradient,
                       model: Gradient? = nil,
                       timing: AnimationTiming,
                       beginTime: CFTimeInterval? = nil,
                       completion: (() -> Void)? = nil)
  {
    removeGradientAnimations()

    // Core Animation can't interpolate arrays of different lengths (the animation jumps discretely), so pad the shorter
    // colors/locations to the same length. Repeating the last color/location adds zero-width gradient stops, which render
    // identically to the original gradient.
    let count = max(fromGradient.colors.count, toGradient.colors.count)
    let from = fromGradient.padded(to: count)
    let to = toGradient.padded(to: count)
    let model = model ?? toGradient

    var beginTime = beginTime
    func animate(_ keyPath: String, from: Any, to: Any, model: Any, completion: (() -> Void)? = nil) {
      self.animate(
        keyPath: keyPath,
        timing: timing,
        from: { _ in from },
        to: { _ in to },
        model: { _ in model },
        updateAnimation: { animation in
          // all of the animations begin at the same time
          animation.beginTime = beginTime ?? animation.beginTime
          beginTime = animation.beginTime
          if let completion {
            animation.delegate = AnimationDelegate(animationDidStop: { _, _ in completion() })
          }
        }
      )
    }

    animate(Constants.colorsKeyPath, from: from.colors.map(\.cgColor), to: to.colors.map(\.cgColor), model: model.colors.map(\.cgColor), completion: completion)
    if !from.isPartlyClear, !to.isPartlyClear {
      mixColorsPremultiplied(from: from.colors, to: to.colors, completion: completion)
    }
    if from.locations != to.locations || from.locations != model.locations { // as many locations as colors
      animate(Constants.locationsKeyPath, from: from.locations, to: to.locations, model: model.locations)
    }
    if from.startPoint != to.startPoint {
      animate(Constants.startPointKeyPath, from: from.startPoint.cgPoint, to: to.startPoint.cgPoint, model: model.startPoint.cgPoint)
    }
    if from.endPoint != to.endPoint {
      animate(Constants.endPointKeyPath, from: from.endPoint.cgPoint, to: to.endPoint.cgPoint, model: model.endPoint.cgPoint)
    }
  }

  /// Replaces the colors animation with keyframes that mix the colors with their opacity, as a layer's `backgroundColor`
  /// animates. Core Animation mixes the colors of a gradient without it, which looks the same unless both the color and
  /// the opacity change.
  ///
  /// - Parameters:
  ///   - fromColors: The colors that the animation starts with.
  ///   - toColors: The colors that the animation ends with.
  ///   - completion: Called when the keyframes end or are replaced.
  private func mixColorsPremultiplied(from fromColors: [Color], to toColors: [Color], completion: (() -> Void)?) {
    guard let animation = animation(forKey: Constants.colorsKeyPath) else {
      return // the timing has no duration
    }
    let duration = animation.duration / TimeInterval(animation.speed)
    guard duration <= Constants.maxKeyframesDuration else {
      return
    }
    // converted once, since each keyframe would convert a color in another color space again
    let from = fromColors.compactMap { $0.cgColor.converted(to: .extendedSRGB(), intent: .defaultIntent, options: nil) }
    let to = toColors.compactMap { $0.cgColor.converted(to: .extendedSRGB(), intent: .defaultIntent, options: nil) }
    guard from.count == fromColors.count, to.count == toColors.count else {
      return // one of the colors can't be mixed, such as a pattern
    }
    guard zip(from, to).contains(where: { $0.differsInColorAndOpacity(from: $1) }) else {
      return
    }
    let count = max(Int((duration * Constants.colorKeyframeRate).rounded()), 1)
    let curve = AnimationCurve(animation)

    let keyframes = CAKeyframeAnimation(keyPath: Constants.colorsKeyPath)
    keyframes.values = (0 ... count).map { index in
      let progress = CGFloat(curve.progress(atFraction: Double(index) / Double(count)))
      return zip(from, to).compactMap { $0.gradientMix(with: $1, progress: progress) }
    }
    keyframes.beginTime = animation.beginTime
    keyframes.duration = animation.duration
    keyframes.speed = animation.speed
    keyframes.fillMode = animation.fillMode
    if let completion {
      keyframes.delegate = AnimationDelegate(animationDidStop: { _, _ in completion() })
    }
    if #available(macOS 12.0, iOS 15.0, tvOS 15.0, *) {
      keyframes.preferredFrameRateRange = animation.preferredFrameRateRange
    }
    addWithOwnTiming(keyframes, forKey: Constants.colorsKeyPath)
  }

  private func removeGradientAnimations() {
    for keyPath in [Constants.colorsKeyPath, Constants.locationsKeyPath, Constants.startPointKeyPath, Constants.endPointKeyPath] {
      removeAnimation(forKey: keyPath)
    }
  }
}

private extension Array {

  /// Pad the array to the given count by repeating the last element.
  ///
  /// - Parameter count: The target element count.
  /// - Returns: The padded array, or the original array if it's empty or already has at least `count` elements.
  func padded(to count: Int) -> [Element] {
    guard self.count < count, let last else {
      return self
    }
    return self + Array(repeating: last, count: count - self.count)
  }
}

// MARK: - Constants

private enum Constants {
  static let backgroundColorKeyPath = "backgroundColor"
  static let colorsKeyPath = "colors"
  static let locationsKeyPath = "locations"
  static let startPointKeyPath = "startPoint"
  static let endPointKeyPath = "endPoint"

  /// How many keyframes a second of mixed colors has. Core Animation mixes the colors between them.
  static let colorKeyframeRate: TimeInterval = 60

  /// The longest animation that gets keyframes, in seconds. A spring without damping never ends.
  static let maxKeyframesDuration: TimeInterval = 60

  /// The opacity below which a color is nearly clear.
  static let nearlyClearOpacity: CGFloat = 0.1
}
