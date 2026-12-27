//
//  AnimationTimeline+LayerAnimator.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/25/23.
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

extension AnimationTimeline {

  /// Adds the Core Animation animations of a playback.
  ///
  /// The changes of a property are added in the order they begin, and each one sets the model value to where it ends, so
  /// the model value is always where the next change starts from.
  ///
  /// The animations of a position or size are all additive, also for a change that isn't: it ends the playback's earlier
  /// animations where it begins. So the layer shows its model value plus what is left of each change, and the animations of
  /// other playbacks still add to it.
  ///
  /// Any other property shows the last of its animations that began, since Core Animation applies them in the order they
  /// begin, and in the order they're added when they begin together. So an animation that holds a value after a change begins
  /// with the change, below it. If it began when the change ends, it would hide the changes that begin in between.
  ///
  /// The times are in seconds since the start of the playback.
  final class LayerAnimator {

    /// When the changes of a property that isn't a position or size run.
    private struct ValueTimes {

      /// When the last change begins.
      var beginTime: TimeInterval = 0

      /// When the last animation ends.
      var endTime: TimeInterval = 0
    }

    /// The state of an animated layer.
    private struct LayerState {

      /// The layer.
      weak var layer: CALayer?

      /// The start of the playback in the layer's time space.
      ///
      /// It's read once, so the layer's changes stay in step when the layer's time is paused or scaled later.
      let startTime: TimeInterval

      /// The times of the animated properties other than the position and the size, by key path.
      var valueTimes: [String: ValueTimes] = [:]
    }

    /// The media time of the start of the playback.
    private let startTime: TimeInterval

    /// The prefix of the keys of the playback's animations.
    private let keyPrefix: String

    private var layerStates: [ObjectIdentifier: LayerState] = [:]

    private var animationCount = 0

    /// Creates an animator.
    ///
    /// - Parameter startTime: The media time of the start of the playback.
    init(startTime: TimeInterval) {
      self.startTime = startTime
      self.keyPrefix = "io.chouti.ui.AnimationTimeline-\(UUID().uuidString)-"
    }

    /// Removes the animations that changes replace and that aren't the playback's.
    ///
    /// Call it once with all changes before the first one is animated, since the changes start from what it leaves.
    ///
    /// - Parameter changes: The changes, each with the layer to change.
    func takeOver(_ changes: [(layer: CALayer, change: PropertyChange)]) {
      let properties = changes.compactMap { layer, change in change.replacedKeyPath.map { (layer: layer, keyPath: $0) } }
      // the whole comes before its parts, since what it shows includes them
      for property in properties.sorted(by: { $0.keyPath < $1.keyPath }) {
        addStateIfNeeded(for: property.layer)
        takeOver(property.keyPath, of: property.layer)
      }
    }

    /// Animates a change.
    ///
    /// - Parameters:
    ///   - change: The change.
    ///   - layer: The layer to change.
    ///   - timing: The timing of the change.
    ///   - beginTime: When the change begins.
    /// - Returns: The change back to where the change starts, or `nil` when it starts from no value.
    func animate(_ change: PropertyChange, on layer: CALayer, timing: AnimationTiming.Timing, at beginTime: TimeInterval) -> PropertyChange? {
      addStateIfNeeded(for: layer)

      switch change {
      case .geometry(let property, let from, let to, let isAdditive):
        return animate(property, from: from, to: to, isAdditive: isAdditive, on: layer, timing: timing, at: beginTime)
      case .value(let keyPath, let from, let to, let lastAngle):
        return animate(keyPath: keyPath, from: from, to: to, lastAngle: lastAngle, on: layer, timing: timing, at: beginTime)
      }
    }

    /// Removes the playback's animations and leaves the layers as they look now.
    func stop() {
      let mediaTime = CACurrentMediaTime()

      for state in layerStates.values {
        guard let layer = state.layer else {
          continue
        }

        let layerTime = layer.convertTime(mediaTime, from: nil)
        // a part's value, such as the scale, isn't enough to restore a transform
        let animations = Dictionary(grouping: playbackAnimations(of: layer)) { $0.keyPath.root == "transform" ? "transform" : $0.keyPath }
        for (keyPath, animations) in animations {
          // other animations can still add to the property, so the model value leaves them out
          let shownValue = shownValue(of: keyPath, on: layer, with: animations.map(\.animation), at: layerTime)
          remove(animations.map(\.key), of: keyPath, from: layer, leaving: shownValue)
        }
      }

      layerStates = [:]
    }

    // MARK: - Private

    private func addStateIfNeeded(for layer: CALayer) {
      let id = ObjectIdentifier(layer)
      // a new layer can have the address of a layer that's gone
      if layerStates[id]?.layer !== layer {
        layerStates[id] = LayerState(layer: layer, startTime: layer.convertTime(startTime, from: nil))
      }
    }

    /// Animates a position or size, with an additive animation that counts down to zero at the final value.
    private func animate(_ property: GeometryProperty,
                         from: CGVector?,
                         to: PropertyChange.Target,
                         isAdditive: Bool,
                         on layer: CALayer,
                         timing: AnimationTiming.Timing,
                         at beginTime: TimeInterval) -> PropertyChange?
    {
      let keyPath = property.rawValue
      let current = property.value(of: layer)
      let shown = isAdditive ? nil : endAnimations(of: property, on: layer, at: beginTime)
      let start = from ?? shown ?? current
      let end: CGVector
      switch to {
      case .value(let value):
        end = value
      case .offset(let offset):
        end = start + offset
      }

      // the layer keeps its look until the change begins, by the animation's fill if the change starts from the model value
      let needsHold = start != current || timing.duration <= 0
      if needsHold, beginTime > 0 {
        let distance = property.boxed(current - end)
        add(keyPath, from: distance, to: distance, timing: .hold(beginTime), at: 0, on: layer) {
          $0.isAdditive = true
        }
      }
      if timing.duration > 0 {
        add(keyPath, from: property.boxed(start - end), to: property.boxed(.zero), timing: timing, at: beginTime, on: layer) {
          $0.isAdditive = true
          $0.fillMode = needsHold ? .removed : .backwards
        }
      }
      layer.setModelValue(property.boxed(end), forKeyPath: keyPath)

      let origin = from ?? current
      return .geometry(property, from: nil, to: isAdditive ? .offset(origin - end) : .value(origin), isAdditive: isAdditive)
    }

    /// Ends the playback's animations of a position or size that begin by a time.
    ///
    /// - Parameters:
    ///   - property: The property.
    ///   - layer: The layer.
    ///   - time: The time.
    /// - Returns: The value that the animations show at the time.
    private func endAnimations(of property: GeometryProperty, on layer: CALayer, at time: TimeInterval) -> CGVector? {
      let layerTime = layerTime(time, of: layer)
      // the passes of a timeline that repeats forever are added ahead of time, so there can be later animations, which go on
      let animations = playbackAnimations(of: layer).filter { $0.keyPath == property.rawValue && $0.animation.beginTime <= layerTime }
      let shownValue = shownValue(of: property.rawValue, on: layer, with: animations.map(\.animation), at: layerTime)
      for (key, _, animation) in animations where animation.lastChangeTime(ifUncommitted: layerTime) > layerTime {
        guard let shortAnimation = animation.copy() as? CAAnimation else {
          continue
        }
        // unlike a shorter duration, it doesn't change the motion. An animation that begins at the time keeps its fill
        shortAnimation.repeatDuration = max(layerTime - animation.beginTime, Constants.shortestDuration)
        layer.addWithOwnTiming(shortAnimation, forKey: key)
      }
      return property.unboxed(shownValue)
    }

    /// Animates any other property.
    ///
    /// The model value is already the final one, so the playback's animations cover the property without a gap from the
    /// start of the playback until its last change ends. Where no change runs, an animation holds the value.
    ///
    /// A change back from a rotation has the last angle, which is used if the layer still has that rotation.
    private func animate(keyPath: String,
                         from: Any?,
                         to: Any,
                         lastAngle: Double?,
                         on layer: CALayer,
                         timing: AnimationTiming.Timing,
                         at beginTime: TimeInterval) -> PropertyChange?
    {
      let id = ObjectIdentifier(layer)
      let valueTimes = (layerStates[id]?.valueTimes ?? [:]).filter { $0.key.changesSameProperty(as: keyPath) }
      let coveredTime = valueTimes.values.map(\.endTime).max() ?? 0

      func withFullTurns(_ value: Any?) -> Any? {
        guard let lastAngle, let angle = (value as? NSNumber)?.doubleValue, abs((lastAngle - angle).remainder(dividingBy: 2 * .pi)) < 1e-6 else {
          return value
        }
        return lastAngle
      }

      let current = withFullTurns(layer.currentValue(forKeyPath: keyPath) ?? CALayer.transparentColor(like: to))
      let start: Any?
      if let from {
        start = from
      } else if beginTime < coveredTime {
        // an earlier change is still running then
        start = withFullTurns(shownValue(of: keyPath, on: layer, at: layerTime(beginTime, of: layer))) ?? current
      } else {
        start = current
      }

      // the changes of the property's parts show on top of the hold, so it begins with the last change of the whole, below it
      let hasParts = valueTimes.keys.contains { $0.isPart(of: keyPath) }
      let holdTime = hasParts ? (valueTimes[keyPath]?.beginTime ?? 0) - Constants.momentBefore : coveredTime
      if beginTime > holdTime {
        add(keyPath, from: current, to: current, timing: .hold(beginTime - holdTime), at: holdTime, on: layer)
      }
      let duration = timing.duration
      let endTime = beginTime + duration
      if endTime < coveredTime {
        // the earlier change would show again when this one ends
        add(keyPath, from: to, to: to, timing: .hold(coveredTime - beginTime), at: beginTime, on: layer)
      }
      if duration > 0 {
        add(keyPath, from: start, to: to, timing: timing, at: beginTime, on: layer)
      }

      layer.setModelValue(to, forKeyPath: keyPath)
      layerStates[id]?.valueTimes[keyPath] = ValueTimes(beginTime: beginTime, endTime: max(coveredTime, endTime))

      let angle = keyPath.hasPrefix("transform.rotation") ? (to as? NSNumber)?.doubleValue : nil
      return start.map { .value(keyPath: keyPath, from: nil, to: $0, lastAngle: angle) }
    }

    /// Removes the animations of a property that aren't the playback's, and leaves the property as it looks now.
    ///
    /// An animation of a whole that the property is a part of stays, since it changes other parts too. An animation of the
    /// property hides it until it ends.
    ///
    /// - Parameters:
    ///   - keyPath: The key path of the property.
    ///   - layer: The layer.
    private func takeOver(_ keyPath: String, of layer: CALayer) {
      let id = ObjectIdentifier(layer)
      guard let startTime = layerStates[id]?.startTime, layerStates[id]?.valueTimes[keyPath] == nil else {
        return
      }

      let layerTime = layer.currentMediaTime
      var keys: [String] = []
      var wholeEndTime: TimeInterval = 0
      for (key, animatedKeyPath, animation) in layer.propertyAnimations where animatedKeyPath.changesSameProperty(as: keyPath) {
        if keyPath.isPart(of: animatedKeyPath), GeometryProperty(rawValue: keyPath) == nil {
          let endTime = animation.lastChangeTime(ifUncommitted: layerTime) - startTime
          // holding the property over an endless animation would never end
          wholeEndTime = max(wholeEndTime, endTime.isFinite ? endTime : 0)
        } else {
          keys.append(key)
        }
      }
      guard !keys.isEmpty || wholeEndTime > 0 else {
        return
      }

      let shownValue = shownValue(of: keyPath, on: layer, at: layerTime)
      remove(keys, of: keyPath, from: layer, leaving: shownValue)
      if wholeEndTime > 0 {
        add(keyPath, from: shownValue, to: shownValue, timing: .hold(wholeEndTime), at: 0, on: layer)
        layerStates[id]?.valueTimes[keyPath] = ValueTimes(endTime: wholeEndTime)
      }
    }

    /// The playback's animations of a layer.
    private func playbackAnimations(of layer: CALayer) -> [KeyedAnimation] {
      layer.propertyAnimations.filter { $0.key.hasPrefix(keyPrefix) }
    }

    /// The value that a property shows at a time.
    ///
    /// - Parameters:
    ///   - keyPath: The key path of the property.
    ///   - layer: The layer.
    ///   - animations: The only animations to take into account, all of the layer's animations by default.
    ///   - layerTime: The time in the layer's time space.
    /// - Returns: The value.
    private func shownValue(of keyPath: String, on layer: CALayer, with animations: [CAAnimation]? = nil, at layerTime: TimeInterval) -> Any? {
      let layerTime = Self.nonzero(layerTime)
      let animations = (animations ?? Array(layer.animations())).filter {
        // an animation that ends at the time has ended, though a rounding error can put its end after it
        let remainingTime = $0.lastChangeTime(ifUncommitted: layerTime) - layerTime
        return remainingTime <= 0 || remainingTime > Constants.timeTolerance
      }

      let animatedValue = AnimatedValue(keyPath: keyPath, modelValue: layer.currentValue(forKeyPath: keyPath), animations: animations, commitTime: layerTime)
      if case .value(let value) = animatedValue.value(at: layerTime) {
        return value
      }
      return shownPartValue(of: keyPath, on: layer, with: animations, at: layerTime) ?? layer.presentation()?.currentValue(forKeyPath: keyPath)
    }

    /// The value that a property shows at a time when animations change both a whole and its parts, such as `transform` and
    /// `transform.scale`.
    ///
    /// - Parameters:
    ///   - keyPath: The key path of the property.
    ///   - layer: The layer.
    ///   - animations: The animations to take into account.
    ///   - layerTime: The time in the layer's time space.
    /// - Returns: The value, or `nil` if an animation can't be evaluated, such as one along a path.
    private func shownPartValue(of keyPath: String, on layer: CALayer, with animations: [CAAnimation], at layerTime: TimeInterval) -> Any? {
      // an object, such as the sublayers of `sublayers.name.opacity`, would leave the layer for the copy
      guard let whole = layer.value(forKeyPath: keyPath.root) as? NSValue else {
        return nil
      }

      // the animations change a copy one by one, in the order that Core Animation applies them
      let copy = CALayer()
      copy.setValue(whole, forKeyPath: keyPath.root)
      for case let animation as CAPropertyAnimation in animations.sorted(by: { $0.beginTime(ifUncommitted: layerTime) < $1.beginTime(ifUncommitted: layerTime) }) {
        guard let animatedKeyPath = animation.keyPath, animatedKeyPath.changesSameProperty(as: keyPath) else {
          continue
        }
        let animatedValue = AnimatedValue(keyPath: animatedKeyPath, modelValue: copy.currentValue(forKeyPath: animatedKeyPath), animations: [animation], commitTime: layerTime)
        guard case .value(let value?) = animatedValue.value(at: layerTime) else {
          return nil
        }
        copy.setValue(value, forKeyPath: animatedKeyPath)
      }
      return copy.currentValue(forKeyPath: keyPath)
    }

    /// Removes animations of a property, and sets its model value if there is one.
    private func remove(_ keys: [String], of keyPath: String, from layer: CALayer, leaving value: Any?) {
      keys.forEach(layer.removeAnimation(forKey:))
      if let value {
        layer.setModelValue(value, forKeyPath: keyPath)
      }
    }

    /// Adds an animation, without a fill by default.
    private func add(_ keyPath: String,
                     from: Any?,
                     to: Any?,
                     timing: AnimationTiming.Timing,
                     at beginTime: TimeInterval,
                     on layer: CALayer,
                     update: (CABasicAnimation) -> Void = { _ in })
    {
      let animation = CABasicAnimation.makeAnimation(AnimationTiming(timing: timing))
      animation.keyPath = keyPath
      animation.fromValue = from
      animation.toValue = to
      animation.beginTime = layerTime(beginTime, of: layer)
      animation.fillMode = .removed
      update(animation)

      animationCount += 1
      layer.addWithOwnTiming(animation, forKey: "\(keyPrefix)\(animationCount)")
    }

    /// Converts a time of the playback to the layer's time space.
    private func layerTime(_ time: TimeInterval, of layer: CALayer) -> TimeInterval {
      Self.nonzero((layerStates[ObjectIdentifier(layer)]?.startTime ?? 0) + time)
    }

    /// Moves a time of zero, which Core Animation takes as an unset begin time, by the least amount.
    private static func nonzero(_ layerTime: TimeInterval) -> TimeInterval {
      layerTime == 0 ? .leastNormalMagnitude : layerTime
    }

    // MARK: - Constants

    private enum Constants {

      /// How long before a change an animation begins, to be below it.
      static let momentBefore: TimeInterval = 1e-6

      /// The shortest time to run an animation for. Core Animation ignores a repeat duration below 1e-6.
      static let shortestDuration: TimeInterval = 5e-6

      /// How long before its end an animation counts as ended. It's more than the shortest animation and rounding errors.
      static let timeTolerance: TimeInterval = 1e-5
    }
  }
}

private extension String {

  /// The first part of a key path, such as `transform` of `transform.scale`.
  var root: String {
    String(prefix { $0 != "." })
  }

  /// Whether a key path is a part of another one, such as `transform.scale` of `transform`.
  func isPart(of keyPath: String) -> Bool {
    hasPrefix(keyPath + ".")
  }

  /// Whether a change of a key path changes another one.
  func changesSameProperty(as keyPath: String) -> Bool {
    self == keyPath || isPart(of: keyPath) || keyPath.isPart(of: self)
  }
}

private extension AnimationTiming.Timing {

  /// A timing for an animation that holds a value.
  static func hold(_ duration: TimeInterval) -> AnimationTiming.Timing {
    .timingFunction(duration, CAMediaTimingFunction(name: .linear))
  }
}

/// An animation of a key path, with its key.
private typealias KeyedAnimation = (key: String, keyPath: String, animation: CAPropertyAnimation)

private extension CALayer {

  /// The layer's animations of key paths.
  var propertyAnimations: [KeyedAnimation] {
    (animationKeys() ?? []).compactMap { key in
      guard let animation = animation(forKey: key) as? CAPropertyAnimation, let keyPath = animation.keyPath else {
        return nil
      }
      return (key, keyPath, animation)
    }
  }

  /// Reads a model value.
  ///
  /// The scale of a transform is the one along the x axis. Core Animation gives the average of the three axes, which
  /// isn't what a layer that is only scaled in 2D shows.
  func currentValue(forKeyPath keyPath: String) -> Any? {
    value(forKeyPath: keyPath == "transform.scale" ? "transform.scale.x" : keyPath)
  }

  /// Sets a model value without an implicit animation. For a view's layer, it updates the view too.
  func setModelValue(_ value: Any, forKeyPath keyPath: String) {
    animate(keyPath: keyPath, timing: .linear(duration: 0), from: { _ in value }, to: { _ in value })
  }

  /// The transparent version of a color, for a property without a color to fade in from.
  ///
  /// - Parameter value: The value the property changes to.
  /// - Returns: The color, or `nil` when the value isn't a color.
  static func transparentColor(like value: Any) -> Any? {
    let object = value as AnyObject
    guard CFGetTypeID(object) == CGColor.typeID else {
      return nil
    }
    return unsafeDowncast(object, to: CGColor.self).copy(alpha: 0)
  }
}
