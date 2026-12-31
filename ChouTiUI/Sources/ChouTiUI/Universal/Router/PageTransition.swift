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

  /// The duration of a slide over a distance, which runs until less than half a point of it is left, so that it doesn't
  /// jump at the end, and ends as soon as it shows at rest.
  ///
  /// - Parameters:
  ///   - distance: The distance, in points.
  ///   - velocity: The velocity toward where the slide ends, in its distances per second.
  /// - Returns: The duration.
  static func slideDuration(distance: CGFloat, velocity: CGFloat = 0) -> TimeInterval {
    duration(of: releaseSpring(velocity: velocity), distance: distance, restingDistance: Constants.minimumDistance)
  }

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
    animation.setValue(true, forKey: Constants.transitionKey)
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
    let distance = (from.x * from.x + from.y * from.y).squareRoot()
    layer.animate(
      key: key,
      keyPath: Constants.positionKeyPath,
      timing: AnimationTiming(timing: .spring(spring, duration: duration(of: spring, distance: distance, restingDistance: Constants.minimumDistance))),
      from: { _ in from },
      to: { _ in .zero },
      model: { $0.position },
      updateAnimation: {
        $0.isAdditive = true
        $0.beginTime = Constants.beginTime
        $0.setValue(true, forKey: Constants.transitionKey)
        if !ends.isEmpty {
          $0.setValue(slideId, forKey: Constants.slideIdKey)
          $0.delegate = AnimationDelegate(animationDidStop: { _, _ in state.endSlide(slideId) })
        }
      }
    )
  }

  // MARK: - Fade

  /// Fades a layer from the opacity that it shows, so a layer that turns around goes on from where it is. A caught layer
  /// fades from where the swipe let it go instead, with the spring of a slide, so it keeps the speed that the swipe moved
  /// it with.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - endOpacity: The opacity to end with.
  ///   - delay: The time to wait before the fade.
  ///   - duration: The duration of the fade, without the delay.
  ///   - curve: The curve of the fade.
  static func fade(_ layer: CALayer, to endOpacity: Float, delay: TimeInterval = 0, duration: TimeInterval, curve: CAMediaTimingFunctionName) {
    if releaseOpacity(layer, to: endOpacity) {
      return
    }

    let startOpacity = shownOpacity(of: layer)
    layer.opacity = endOpacity

    // the delay is a part of the animation, since the begin time of a delayed one isn't when it's on screen
    let animation = CAKeyframeAnimation(keyPath: Constants.opacityKeyPath)
    animation.values = [startOpacity, startOpacity, endOpacity]
    animation.keyTimes = [0, NSNumber(value: delay / (delay + duration)), 1]
    animation.timingFunctions = [CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(name: curve)]
    animation.duration = delay + duration
    animation.beginTime = Constants.beginTime
    layer.addWithOwnTiming(animation, forKey: Constants.opacityKeyPath)
  }

  /// Stops the fade of a layer, and ends its catch, so it shows its opacity: where the fade ends, or where a swipe that
  /// let go of it put it.
  ///
  /// - Parameter layer: The layer.
  static func stopFade(_ layer: CALayer) {
    layer.removeAnimation(forKey: Constants.opacityKeyPath)
    existingState(of: layer)?.opacityCatch = nil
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
      timing: AnimationTiming(timing: .spring(spring, duration: duration(of: spring, distance: CGFloat(abs(distance)), restingDistance: CGFloat(Constants.minimumOpacityDistance)))),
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
  /// The swipe then moves the layer by its position, and lets go of it with `letGo(_:at:velocity:)`. The slides that the
  /// catch stops don't end until the layer slides again.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The position that the layer shows.
  static func catchPosition(_ layer: CALayer) -> CGPoint {
    let slides = transitionSlides(of: layer)
    let position = shownPosition(of: layer, with: slides)
    let state = state(of: layer)
    var ends = state.positionCatch?.ends ?? []
    for (key, slide) in slides {
      if let slideId = slide.value(forKey: Constants.slideIdKey) as? Int, let slideEnds = state.slideEnds.removeValue(forKey: slideId) {
        ends += slideEnds
      }
      layer.removeAnimation(forKey: key)
    }
    state.positionCatch = PositionCatch(ends: ends, position: position, velocity: .zero)
    layer.disableActions {
      layer.position = position
    }
    return position
  }

  /// Catches a layer's opacity where it shows on screen, for a swipe: stops its fade, and shows the opacity without
  /// animations.
  ///
  /// The swipe then changes the layer's opacity, and lets go of it with `letGo(_:opacity:velocity:)`.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The opacity that the layer shows.
  static func catchOpacity(_ layer: CALayer) -> Float {
    let opacity = shownOpacity(of: layer)
    layer.removeAnimation(forKey: Constants.opacityKeyPath)
    state(of: layer).opacityCatch = OpacityCatch(opacity: opacity, velocity: 0)
    layer.disableActions {
      layer.opacity = opacity
    }
    return opacity
  }

  /// Lets go of a caught layer: puts it where its transition has it, so its next slide starts from where it shows now,
  /// as fast as the swipe moved it.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - home: Where the layer's transition has it, from the layout that placed it.
  ///   - velocity: How fast the layer moves, in points per second.
  static func letGo(_ layer: CALayer, at home: CGPoint, velocity: CGPoint) {
    guard let state = existingState(of: layer), state.positionCatch != nil else {
      return
    }
    state.positionCatch?.position = layer.position
    state.positionCatch?.velocity = velocity
    layer.disableActions {
      layer.position = home
    }
  }

  /// Lets go of a caught layer's opacity: puts it where its transition has it, so its next fade starts from where it
  /// shows now, as fast as the swipe changed it.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - endOpacity: The opacity that the layer's transition ends with.
  ///   - velocity: How fast the opacity changes, per second.
  static func letGo(_ layer: CALayer, opacity endOpacity: Float, velocity: Float) {
    guard let state = existingState(of: layer), state.opacityCatch != nil else {
      return
    }
    state.opacityCatch?.opacity = layer.opacity
    state.opacityCatch?.velocity = velocity
    layer.disableActions {
      layer.opacity = endOpacity
    }
  }

  /// Slides and fades a layer that a swipe let go of on to where it rests, as fast as it was moved.
  ///
  /// A layer that isn't caught stays as it is.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - rest: Where the layer rests from where it is, such as away for a layer that leaves, from the layout that placed
  ///     it.
  ///   - key: The key of the slide.
  static func release(_ layer: CALayer, restingAt rest: CGPoint = .zero, key: String = Constants.positionKeyPath) {
    guard let state = existingState(of: layer) else {
      return
    }

    if state.positionCatch != nil {
      if rest == .zero {
        slide(layer, from: .zero, key: key)
      } else {
        slide(layer, from: .zero, restingAt: rest, key: key, end: nil)
        keepAway(layer, at: rest)
      }
    }
    _ = releaseOpacity(layer, to: layer.opacity)
  }

  /// Ends the catch of a layer's position without a slide, and ends the slides that the catch stopped. The layer stays at
  /// its position: where a swipe that let go of it put it, or where it was moved to since.
  ///
  /// - Parameter layer: The layer.
  static func endCatch(_ layer: CALayer) {
    guard let state = existingState(of: layer), let caught = state.positionCatch else {
      return
    }
    state.positionCatch = nil
    for end in caught.ends {
      end()
    }
  }

  // MARK: - Shown Values

  /// The position that a layer shows on screen with its transition's slides, where a catch would catch it.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The position.
  static func shownPosition(of layer: CALayer) -> CGPoint {
    shownPosition(of: layer, with: transitionSlides(of: layer))
  }

  #if canImport(UIKit)
  /// Returns the point of a layer that a touch lands on, from where the layer shows while a transition slides it in.
  ///
  /// The point is where the touch would be with the layer in its place, as hit testing goes by the views' frames, which
  /// are where the transition ends. A layer that is still far from its place takes no touch, since a button tracks a
  /// press by its frame, so it would drop the tap as it ends.
  ///
  /// - Parameters:
  ///   - point: Where the touch is, in the superlayer of the layer.
  ///   - layer: The layer.
  /// - Returns: The point, in the superlayer of the layer, or `nil` if the layer is still far from its place.
  static func touchPoint(_ point: CGPoint, on layer: CALayer) -> CGPoint? {
    let shownPosition = shownPosition(of: layer)
    let offset = CGPoint(x: shownPosition.x - layer.position.x, y: shownPosition.y - layer.position.y)
    guard abs(offset.x) <= Constants.maximumTouchableOffset else {
      return nil
    }
    return CGPoint(x: point.x - offset.x, y: point.y - offset.y)
  }
  #endif

  /// Returns the position that a layer shows with its transition's slides as they are now, at the moment that it's
  /// called, also once a catch took the slides away.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The block that returns the position.
  static func slidingPosition(of layer: CALayer) -> () -> CGPoint {
    let position = layer.position
    // the slides are read once, so a slide that a catch takes away before its commit counts as beginning now, and slides on
    let slidingPosition = AnimatedValue(
      keyPath: Constants.positionKeyPath,
      modelValue: position,
      animations: transitionSlides(of: layer).map(\.animation),
      commitTime: layer.currentMediaTime
    )
    return { [weak layer] in
      guard let layer, case .value(let shownPosition as CGPoint) = slidingPosition.value(at: layer.currentMediaTime) else {
        return position
      }
      return shownPosition
    }
  }

  /// The keys and the animations of a layer's transition slides.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The keys and the slides.
  private static func transitionSlides(of layer: CALayer) -> [(key: String, animation: CAPropertyAnimation)] {
    (layer.animationKeys() ?? []).compactMap { key in
      (layer.animation(forKey: key) as? CAPropertyAnimation).flatMap { $0.value(forKey: Constants.transitionKey) == nil ? nil : (key, $0) }
    }
  }

  /// The position that a layer shows with its model value and a transition's slides, at this moment. The layer's other
  /// animations, which a catch leaves running, aren't a part of it.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - slides: The keys and the animations of the transition's slides.
  /// - Returns: The position.
  private static func shownPosition(of layer: CALayer, with slides: [(key: String, animation: CAPropertyAnimation)]) -> CGPoint {
    // a catch needs this moment: the animation clock is pinned at its first read in this turn, such as by the pop that a
    // swipe starts, and the presentation layer has none of this turn's animations
    shownValue(forKeyPath: Constants.positionKeyPath, model: layer.position, with: slides.map(\.animation), at: layer.currentMediaTime)
  }

  /// The opacity that a layer shows with its fade, at this moment, which is the layer's opacity without a fade. The
  /// layer's other animations, which a catch leaves running, aren't a part of it.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The opacity.
  static func shownOpacity(of layer: CALayer) -> Float {
    guard let fade = layer.animation(forKey: Constants.opacityKeyPath) as? CAPropertyAnimation else {
      return layer.opacity
    }
    return shownValue(forKeyPath: Constants.opacityKeyPath, model: layer.opacity, with: [fade], at: layer.currentMediaTime)
  }

  /// The value that a model value and a transition's animations show at a time, without the layer's other animations.
  ///
  /// - Parameters:
  ///   - keyPath: The key path of the value.
  ///   - model: The model value.
  ///   - animations: The transition's animations.
  ///   - time: The time in the layer's timeline.
  /// - Returns: The value.
  private static func shownValue<Value>(forKeyPath keyPath: String, model: Value, with animations: [CAAnimation], at time: CFTimeInterval) -> Value {
    let animatedValue = AnimatedValue(keyPath: keyPath, modelValue: model, animations: animations, commitTime: time)
    guard case .value(let value as Value) = animatedValue.value(at: time) else {
      return model
    }
    return value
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

  /// The duration of a slide's spring over a distance, which runs until less than a resting distance of it is left.
  ///
  /// The spring is damped critically, as Core Animation damps a spring at most critically, and doesn't start faster
  /// than `Constants.fastestVelocity`, so what is left of the distance only gets smaller.
  ///
  /// - Parameters:
  ///   - spring: The spring.
  ///   - distance: The distance.
  ///   - restingDistance: The distance under which the spring shows at rest.
  /// - Returns: The duration.
  private static func duration(of spring: SpringDescriptor, distance: CGFloat, restingDistance: CGFloat) -> TimeInterval {
    // what is left of the distance with a critically damped spring, see `AnimationCurve`
    let frequency = Double((spring.stiffness / spring.mass).squareRoot())
    let velocity = Double(spring.initialVelocity)
    let fraction = Double(restingDistance / distance)
    func left(at time: Double) -> Double {
      exp(-frequency * time) * (1 + (frequency - velocity) * time)
    }

    guard fraction < 1 else {
      return Constants.shortestDuration
    }
    var shortest = 0.0
    var longest = 1.0
    while left(at: longest) >= fraction {
      shortest = longest
      longest *= 2
    }
    for _ in 0 ..< 30 {
      let time = (shortest + longest) / 2
      if left(at: time) < fraction {
        longest = time
      } else {
        shortest = time
      }
    }
    return max(longest, Constants.shortestDuration)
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

    /// The blocks of the slides that the catch stopped.
    let ends: [BlockVoid]

    /// Where the layer's next slide starts: where the swipe caught it, or let go of it.
    var position: CGPoint

    /// How fast the layer moves, in points per second.
    var velocity: CGPoint
  }

  /// The catch of a layer's opacity.
  private struct OpacityCatch {

    /// Where the layer's next fade starts: where the swipe caught it, or let go of it.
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

    /// The key that marks the animations of a transition's slides, which a catch stops, and no other animation.
    static let transitionKey = "page-transition"

    /// The spring of a slide.
    static let spring = SpringDescriptor(mass: 3, stiffness: 1000, damping: 500)

    /// The fastest start of a slide that doesn't go past where it ends, in its distances per second. Core Animation damps
    /// a spring at most critically, and a critically damped spring passes its end once it starts faster than its natural
    /// frequency.
    static let fastestVelocity: CGFloat = (spring.stiffness / spring.mass).squareRoot()

    /// The distance, in points, under which a layer shows at rest: a slide ends once less of it is left, and a slide
    /// from a caught layer that close starts at rest.
    static let minimumDistance: CGFloat = 0.5

    #if canImport(UIKit)
    /// The distance from its place beyond which a layer that slides in doesn't take touches yet, well inside how far past
    /// its frame a button keeps a press.
    static let maximumTouchableOffset: CGFloat = 30
    #endif

    /// The change of opacity under which a layer shows at rest: a fade from a caught layer ends once less of it is left,
    /// and starts at rest when it's that close.
    static let minimumOpacityDistance: Float = 0.001

    /// The duration of a slide or a fade that shows at rest from its start, which is short, as a zero duration is Core
    /// Animation's default one.
    static let shortestDuration: TimeInterval = 0.001
  }
}
