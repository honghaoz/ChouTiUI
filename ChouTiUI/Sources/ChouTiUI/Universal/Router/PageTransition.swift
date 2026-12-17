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
///
/// A swipe can catch a layer that moves, move it with the finger without animations, and let it go. The next slide or
/// fade of a caught layer starts from where the swipe let it go, as fast as the swipe moved it, and the slides that the
/// catch stopped end with that slide.
@MainActor
enum PageTransition {

  /// The duration of a slide, which runs until the spring settles so that it doesn't jump at the end.
  nonisolated static let slideDuration: TimeInterval = Constants.spring.settlingDuration()

  // MARK: - Slide

  /// Slides a layer to where it is. Slides add up, so a layer that turns around keeps its speed. A layer that was moved
  /// away comes back.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - offset: Where the slide begins, from where the layer is. A caught layer begins from where it was let go instead.
  ///   - key: The key of the animation.
  ///   - end: The block to call once the slide ends.
  static func slide(_ layer: CALayer, from offset: CGPoint, key: String = Constants.positionKeyPath, end: BlockVoid? = nil) {
    slide(layer, from: offset, restingAt: .zero, key: key, end: end)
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
    slide(layer, from: CGPoint(x: -offset.x, y: -offset.y), restingAt: offset, key: Constants.positionKeyPath, end: end)
    keepAway(layer, at: offset)
  }

  /// Keeps a layer away from where it is, until its next slide.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - offset: Where the layer shows, from where it is.
  private static func keepAway(_ layer: CALayer, at offset: CGPoint) {
    let animation = CABasicAnimation(keyPath: Constants.positionKeyPath)
    animation.fromValue = offset
    animation.toValue = offset
    animation.isAdditive = true
    animation.duration = .infinity
    animation.beginTime = Constants.beginTime
    layer.add(animation, forKey: Constants.awayKey)
  }

  /// Slides a layer to an offset from where it is, where it then rests.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - offset: Where the slide begins, from where the layer is, unless the layer was caught.
  ///   - rest: Where the layer rests once the slide ends, from where it is.
  ///   - key: The key of the animation, which is made unique.
  ///   - end: The block to call once the slide ends.
  private static func slide(_ layer: CALayer, from offset: CGPoint, restingAt rest: CGPoint, key: String, end: BlockVoid?) {
    layer.removeAnimation(forKey: Constants.awayKey)

    let state = state(of: layer)
    var from = offset
    var spring = Constants.spring
    var ends = end.map { [$0] } ?? []
    if let caught = state.positionCatch {
      // the layer goes on from where the swipe let it go, also when it was moved since
      state.positionCatch = nil
      let position = layer.position
      from = CGPoint(x: caught.position.x - position.x - rest.x, y: caught.position.y - position.y - rest.y)
      let distanceSquared = from.x * from.x + from.y * from.y
      // the spring's velocity is in its distances per second, toward where it ends
      let velocity = distanceSquared < Constants.minimumDistance * Constants.minimumDistance
        ? 0
        : -(caught.velocity.x * from.x + caught.velocity.y * from.y) / distanceSquared
      spring = releaseSpring(velocity: velocity)
      ends = caught.ends + ends
    }

    // the slide's ends go by an id of its own, since a removed animation reports its stop after another one takes its key
    state.slideCount += 1
    let slideId = state.slideCount
    if !ends.isEmpty {
      state.slideEnds[slideId] = ends
    }
    layer.animate(
      key: key,
      keyPath: Constants.positionKeyPath,
      timing: AnimationTiming(timing: .spring(spring, duration: duration(of: spring))),
      from: { _ in from },
      to: { _ in .zero },
      model: { $0.position },
      updateAnimation: {
        $0.isAdditive = true
        $0.beginTime = Constants.beginTime
        if !ends.isEmpty {
          $0.setValue(slideId, forKey: Constants.slideIdKey)
          $0.delegate = AnimationDelegate(animationDidStop: { _, _ in state.endSlide(slideId) })
        }
      }
    )
  }

  // MARK: - Fade

  /// Fades a layer. A caught layer fades from where the swipe let it go instead, with the spring of a slide, so it keeps
  /// the speed that the swipe moved it with.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - startOpacity: The opacity to start from, or `nil` for the one that the layer shows.
  ///   - endOpacity: The opacity to end with.
  ///   - delay: The time to wait before the fade.
  ///   - duration: The duration of the fade, without the delay.
  ///   - curve: The curve of the fade.
  static func fade(_ layer: CALayer,
                   from startOpacity: Float? = nil,
                   to endOpacity: Float,
                   delay: TimeInterval = 0,
                   duration: TimeInterval,
                   curve: CAMediaTimingFunctionName)
  {
    if releaseOpacity(layer, to: endOpacity) {
      return
    }

    let startOpacity = startOpacity ?? (layer.presentation() ?? layer).opacity
    layer.opacity = endOpacity

    // the delay is a part of the animation, since the begin time of a delayed one isn't when it's on screen
    let animation = CAKeyframeAnimation(keyPath: Constants.opacityKeyPath)
    animation.values = [startOpacity, startOpacity, endOpacity]
    animation.keyTimes = [0, NSNumber(value: delay / (delay + duration)), 1]
    animation.timingFunctions = [CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(name: curve)]
    animation.duration = delay + duration
    animation.beginTime = Constants.beginTime
    layer.add(animation, forKey: Constants.opacityKeyPath)
  }

  /// Stops the fade of a layer, also a caught one, so it shows the opacity that the fade ends with.
  ///
  /// A caught layer whose opacity was set since the swipe last showed it keeps that opacity.
  ///
  /// - Parameter layer: The layer.
  static func stopFade(_ layer: CALayer) {
    layer.removeAnimation(forKey: Constants.opacityKeyPath)
    guard let state = existingState(of: layer), let caught = state.opacityCatch else {
      return
    }
    state.opacityCatch = nil
    if layer.opacity == caught.opacity {
      layer.disableActions {
        layer.opacity = caught.endOpacity
      }
    }
  }

  /// Fades a caught layer from where the swipe let it go to an opacity, with the spring of a slide.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - endOpacity: The opacity to end with.
  /// - Returns: Whether the layer was caught.
  private static func releaseOpacity(_ layer: CALayer, to endOpacity: Float) -> Bool {
    guard let state = existingState(of: layer), let caught = state.opacityCatch else {
      return false
    }

    state.opacityCatch = nil
    let distance = endOpacity - caught.opacity
    let velocity = abs(distance) < Constants.minimumOpacityDistance ? 0 : CGFloat(caught.velocity / distance)
    let spring = releaseSpring(velocity: velocity)
    layer.animate(
      key: Constants.opacityKeyPath,
      keyPath: Constants.opacityKeyPath,
      timing: AnimationTiming(timing: .spring(spring, duration: duration(of: spring))),
      from: { _ in caught.opacity },
      to: { _ in endOpacity },
      model: nil,
      updateAnimation: { $0.beginTime = Constants.beginTime }
    )
    return true
  }

  // MARK: - Catch

  /// Catches a layer where it shows on screen, for a swipe: stops its slides, and shows it there without animations.
  ///
  /// The swipe then moves the layer with `show(_:at:)`, and lets go of it with `letGo(_:velocity:opacityVelocity:)`.
  /// The slides that the catch stops don't end until the layer slides again.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The position that the layer shows.
  static func catchPosition(_ layer: CALayer) -> CGPoint {
    // the position is computed from the animations at this moment: the presentation layer can be a run loop turn away
    // and has none of this turn's animations, and the animation clock is pinned at its first read in this turn, such as
    // by the pop that the swipe starts
    let time = layer.convertTime(CACurrentMediaTime(), from: nil)
    let position = layer.shownValue(forKeyPath: Constants.positionKeyPath, at: time) as? CGPoint ?? layer.position
    let state = state(of: layer)
    var rest = state.positionCatch?.rest ?? .zero
    var ends = state.positionCatch?.ends ?? []
    for key in layer.animationKeys() ?? [] {
      guard let animation = layer.animation(forKey: key) as? CAPropertyAnimation, animation.keyPath == Constants.positionKeyPath else {
        continue
      }
      if key == Constants.awayKey, let offset = (animation as? CABasicAnimation)?.toValue as? CGPoint {
        rest = offset
      }
      if let slideId = animation.value(forKey: Constants.slideIdKey) as? Int, let slideEnds = state.slideEnds.removeValue(forKey: slideId) {
        ends += slideEnds
      }
      layer.removeAnimation(forKey: key)
    }
    let home = state.positionCatch?.home ?? layer.position
    state.positionCatch = PositionCatch(home: home, rest: rest, ends: ends, position: position, velocity: .zero)
    layer.disableActions {
      layer.position = position
    }
    return position
  }

  /// Catches a layer's opacity where it shows on screen, for a swipe: stops its fade, and shows the opacity without
  /// animations.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The opacity that the layer shows.
  static func catchOpacity(_ layer: CALayer) -> Float {
    let opacity = shownOpacity(of: layer)
    layer.removeAnimation(forKey: Constants.opacityKeyPath)
    let state = state(of: layer)
    let endOpacity = state.opacityCatch?.endOpacity ?? layer.opacity
    state.opacityCatch = OpacityCatch(endOpacity: endOpacity, opacity: opacity, velocity: 0)
    layer.disableActions {
      layer.opacity = opacity
    }
    return opacity
  }

  /// Shows a layer at a position, which a caught layer's next slide starts from. The caller turns off the actions.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - position: The position.
  static func show(_ layer: CALayer, at position: CGPoint) {
    existingState(of: layer)?.positionCatch?.position = position
    layer.position = position
  }

  /// Shows a layer at an opacity, which a caught layer's next fade starts from. The caller turns off the actions.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - opacity: The opacity.
  static func show(_ layer: CALayer, opacity: Float) {
    existingState(of: layer)?.opacityCatch?.opacity = opacity
    layer.opacity = opacity
  }

  /// Takes where a caught layer is now as where its transition has it, such as after a layout moved it.
  ///
  /// - Parameter layer: The layer.
  static func moveHome(_ layer: CALayer) {
    existingState(of: layer)?.positionCatch?.home = layer.position
  }

  /// Lets go of a caught layer: puts it back where its transition has it, so its next slide or fade starts from where it
  /// shows now, as fast as the swipe moved it.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - velocity: How fast the layer moves, in points per second.
  ///   - opacityVelocity: How fast the opacity changes, per second.
  static func letGo(_ layer: CALayer, velocity: CGPoint, opacityVelocity: Float) {
    guard let state = existingState(of: layer) else {
      return
    }
    layer.disableActions {
      if let caught = state.positionCatch {
        state.positionCatch?.velocity = velocity
        layer.position = caught.home
      }
      if let caught = state.opacityCatch {
        state.opacityCatch?.velocity = opacityVelocity
        layer.opacity = caught.endOpacity
      }
    }
  }

  /// Slides and fades a layer that a swipe let go of on to where it rests, as fast as it was moved.
  ///
  /// A layer that isn't caught stays as it is.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - key: The key of the slide.
  static func release(_ layer: CALayer, key: String = Constants.positionKeyPath) {
    guard let state = existingState(of: layer) else {
      return
    }

    if let caught = state.positionCatch {
      if caught.rest == .zero {
        slide(layer, from: .zero, key: key)
      } else {
        slide(layer, from: .zero, restingAt: caught.rest, key: key, end: nil)
        keepAway(layer, at: caught.rest)
      }
    }
    _ = releaseOpacity(layer, to: layer.opacity)
  }

  /// Ends the catch of a layer's position without a slide, so the layer is where its transition has it, and ends the
  /// slides that the catch stopped.
  ///
  /// A layer that was moved since the swipe last showed it stays where it was moved to.
  ///
  /// - Parameter layer: The layer.
  static func endCatch(_ layer: CALayer) {
    guard let state = existingState(of: layer), let caught = state.positionCatch else {
      return
    }
    state.positionCatch = nil
    if layer.position == caught.position {
      layer.disableActions {
        layer.position = caught.home
      }
    }
    for end in caught.ends {
      end()
    }
  }

  // MARK: - Shown Values

  /// The opacity that a layer shows, or shows once its animations are on screen.
  ///
  /// A layer whose fades are all new this turn shows where they begin, since its presentation layer doesn't have them
  /// yet. A fade is a keyframe animation, which `shownValue(forKeyPath:)` doesn't evaluate.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The opacity.
  private static func shownOpacity(of layer: CALayer) -> Float {
    var opacity = layer.opacity
    for animation in animations(of: layer, keyPath: Constants.opacityKeyPath) {
      guard animation.beginTime == 0 else {
        return layer.presentation()?.opacity ?? opacity
      }
      let start = (animation as? CAKeyframeAnimation)?.values?.first ?? (animation as? CABasicAnimation)?.fromValue
      if let start = (start as? NSNumber)?.floatValue {
        opacity = start
      }
    }
    return opacity
  }

  /// The animations of a layer's key path, in the order that they apply.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - keyPath: The key path.
  /// - Returns: The animations.
  private static func animations(of layer: CALayer, keyPath: String) -> [CAPropertyAnimation] {
    (layer.animationKeys() ?? []).compactMap { layer.animation(forKey: $0) as? CAPropertyAnimation }.filter { $0.keyPath == keyPath }
  }

  // MARK: - Spring

  /// The spring of a slide that starts at a velocity.
  ///
  /// - Parameter velocity: The velocity toward where the slide ends, in its distances per second.
  /// - Returns: The spring.
  private static func releaseSpring(velocity: CGFloat) -> SpringDescriptor {
    let spring = Constants.spring
    // a faster start would carry the layer past where it ends, which shows what is under a page past its edge
    return SpringDescriptor(
      initialVelocity: min(velocity, Constants.fastestVelocity),
      mass: spring.mass,
      stiffness: spring.stiffness,
      damping: spring.damping
    )
  }

  /// The duration of a spring, which runs until it settles.
  ///
  /// - Parameter spring: The spring.
  /// - Returns: The duration.
  private static func duration(of spring: SpringDescriptor) -> TimeInterval {
    spring.initialVelocity == 0 ? slideDuration : spring.settlingDuration()
  }

  // MARK: - State

  /// What a layer that a swipe catches needs: the blocks to call once its slides end, and its catch.
  private final class LayerState {

    /// The number of slides so far, which gives each slide its own id.
    var slideCount = 0

    /// The blocks to call once a slide ends, by the slide's id.
    var slideEnds: [Int: [BlockVoid]] = [:]

    var positionCatch: PositionCatch?
    var opacityCatch: OpacityCatch?

    /// Ends a slide, unless a catch stopped it.
    ///
    /// - Parameter slideId: The id of the slide.
    func endSlide(_ slideId: Int) {
      for end in slideEnds.removeValue(forKey: slideId) ?? [] {
        end()
      }
    }
  }

  /// The catch of a layer's position.
  private struct PositionCatch {

    /// Where the layer's transition has it, which the swipe puts it back at when it lets go.
    var home: CGPoint

    /// Where the layer rests from where it is, such as away.
    let rest: CGPoint

    /// The blocks of the slides that the catch stopped.
    let ends: [BlockVoid]

    /// The position that the layer shows, where its next slide starts.
    var position: CGPoint

    /// How fast the layer moves, in points per second.
    var velocity: CGPoint
  }

  /// The catch of a layer's opacity.
  private struct OpacityCatch {

    /// The opacity that the layer's fade ends with, which the swipe puts back when it lets go.
    let endOpacity: Float

    /// The opacity that the layer shows, where its next fade starts.
    var opacity: Float

    /// How fast the opacity changes, per second.
    var velocity: Float
  }

  /// The state of a layer, which is made the first time.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The state.
  private static func state(of layer: CALayer) -> LayerState {
    if let state = existingState(of: layer) {
      return state
    }
    let state = LayerState()
    layer.setAssociatedObject(state, for: AssociateKey.state)
    return state
  }

  /// The state of a layer, if it has one.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The state.
  private static func existingState(of layer: CALayer) -> LayerState? {
    layer.getAssociatedObject(for: AssociateKey.state) as? LayerState
  }

  private enum AssociateKey {
    static let state = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  }

  // MARK: - Constants

  private enum Constants {

    /// Core Animation replaces 0 with the time that the animation gets on screen.
    static let beginTime: CFTimeInterval = 0

    static let positionKeyPath = "position"
    static let opacityKeyPath = "opacity"

    /// The key of the animation that keeps a layer away from where it is.
    static let awayKey = "page-transition-away"

    /// The key of a slide's id in its animation.
    static let slideIdKey = "page-transition-slide-id"

    /// The spring of a slide.
    static let spring = SpringDescriptor(mass: 3, stiffness: 1000, damping: 500)

    /// The fastest start of a slide that doesn't go past where it ends, in its distances per second. Core Animation damps
    /// a spring at most critically, and a critically damped spring passes its end once it starts faster than its natural
    /// frequency.
    static let fastestVelocity: CGFloat = (spring.stiffness / spring.mass).squareRoot()

    /// The distance, in points, under which a slide that starts from a caught layer starts at rest.
    static let minimumDistance: CGFloat = 0.5

    /// The change of opacity under which a fade that starts from a caught layer starts at rest.
    static let minimumOpacityDistance: Float = 0.001
  }
}
