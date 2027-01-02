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

  /// Adds the Core Animation animations of a playback, and keeps the changes that they show.
  ///
  /// The changes of a property are added in the order they begin, and each one sets the model value to where it ends.
  ///
  /// A move changes a number, a point or a size by a distance with an additive animation, so the moves of all playbacks add
  /// up. When a change replaces the property's other animations, none of the playback's changes of the property are moves.
  ///
  /// Any other property, such as a color, shows the last of its animations that began, since Core Animation applies them in
  /// the order they begin, and in the order they're added when they begin together. So an animation that holds a value after
  /// a change begins with the change, below it. If it began when the change ends, it would hide the changes that begin in
  /// between.
  ///
  /// - Note: When changes of the whole `transform` and of its parts, such as the scale, overlap, a part shows on top of the
  ///   whole and stays when the whole ends. Undoing them doesn't return to the first transform.
  ///
  /// The playback's times are in seconds since its start, the others in the layer's time space.
  final class LayerAnimator {

    /// An animated layer.
    private struct LayerState {

      weak var layer: CALayer?

      /// The start of the playback in the layer's time space.
      ///
      /// It's read once, so the layer's changes stay in step when the layer's time is paused or scaled later.
      let startTime: TimeInterval

      /// The properties that a change of the playback replaces. None of the playback's changes of them or their parts add up.
      var replacedKeyPaths: Set<String> = []

      /// What the moves of a property add up to, minus the part that the layer can hold. On the way back, a step can take an
      /// opacity past 0 or 1, and a later step returns.
      var excesses: [String: AdditiveValue] = [:]
    }

    private let playbackID = UUID()

    /// The media time of the start of the playback.
    private let startTime: TimeInterval

    private var layerStates: [ObjectIdentifier: LayerState] = [:]

    /// Creates an animator.
    ///
    /// - Parameter startTime: The media time of the start of the playback.
    init(startTime: TimeInterval) {
      self.startTime = startTime
    }

    /// Removes the animations that aren't the playback's and that changes replace or can't add to.
    ///
    /// Call it once with all changes before the first one is animated, since the changes start from what it leaves.
    ///
    /// - Parameter changes: The changes, each with the layer to change.
    func takeOver(_ changes: [(layer: CALayer, change: PropertyChange)]) {
      for (layer, change) in changes {
        // also makes the layer's state
        removeEndedChanges(of: layer, at: startTime(of: layer))
        // an animation of the whole transform stays and hides the parts
        if !change.isAdditive || change.keyPath.isSubKeyPath(of: Constants.transform) && layer.propertyAnimations.contains(where: { $0.keyPath == Constants.transform }) {
          layerStates[ObjectIdentifier(layer)]?.replacedKeyPaths.insert(change.keyPath)
        }
      }
      // the whole comes before its parts, since what it shows includes them
      for (layer, change) in changes.sorted(by: { $0.change.keyPath < $1.change.keyPath }) {
        if !addsUp(change, on: layer) || layer.propertyAnimations.contains(where: { $0.keyPath.overlapsKeyPath(change.keyPath) && !$0.animation.isAdditive }) {
          takeOver(change.keyPath, of: layer)
        }
      }
    }

    /// Animates a change.
    ///
    /// - Parameters:
    ///   - change: The change.
    ///   - layer: The layer to change.
    ///   - timing: The timing of the change.
    ///   - beginTime: When the change begins, in the playback's time.
    /// - Returns: The change made to the layer, without the jump to an explicit start.
    func animate(_ change: PropertyChange, on layer: CALayer, timing: AnimationTiming.Timing, at beginTime: TimeInterval) -> LayerChange {
      let layerTime = layerTime(beginTime, of: layer)

      guard addsUp(change, on: layer), let to = AdditiveValue(change.to) else {
        return changeValue(of: change.keyPath, from: change.from, to: change.to, isOffset: change.isOffset, on: layer, timing: timing, at: layerTime)
      }
      let current = sum(of: change.keyPath, on: layer) ?? to.zero
      let from = change.from.flatMap { AdditiveValue($0) }
      if let from {
        jump(change.keyPath, by: from - current, on: layer, at: layerTime)
      }
      return move(change.keyPath, by: change.isOffset ? to : to - (from ?? current), on: layer, timing: timing, at: layerTime)
    }

    /// Undoes the part of a change that the layer showed.
    ///
    /// - Parameters:
    ///   - change: The change.
    ///   - layer: The layer.
    ///   - beginTime: When the change back begins, in the playback's time.
    /// - Returns: The change back, or `nil` when the change started from no value.
    func undo(_ change: LayerChange, on layer: CALayer, at beginTime: TimeInterval) -> LayerChange? {
      let layerTime = layerTime(beginTime, of: layer)

      switch change.effect {
      case .move(let distance):
        // other moves can add to it, so it starts from a distance and not from a fixed value
        if let nextJump = change.nextJump {
          jump(change.keyPath, by: nextJump.zero - nextJump, on: layer, at: layerTime)
        }
        return move(change.keyPath, by: distance.zero - distance, on: layer, timing: change.timing, at: layerTime)
      case .value(let start, let end):
        return start.map {
          changeValue(of: change.keyPath, from: end, to: $0, on: layer, timing: change.shownTiming, at: layerTime)
        }
      }
    }

    /// Removes the playback's animations. The layers show their model values, which stay the same.
    func stop() {
      for layer in layerStates.values.compactMap(\.layer) {
        for change in ownChanges(of: layer) {
          change.animations.forEach { layer.removeAnimation(forKey: $0.key) }
          // the animations that ComposeUI made for the change
          layer.removeAnimations(forKeyPath: change.keyPath, ownedBy: change)
        }
        layer.timelineChanges.changes.removeAll { $0.playbackID == playbackID }
      }
      layerStates = [:]
    }

    /// Forgets the changes of the playback's layers that have ended or that something else replaced.
    func removeEndedChanges() {
      for layer in layerStates.values.compactMap(\.layer) {
        removeEndedChanges(of: layer, at: layer.currentMediaTime)
      }
    }

    // MARK: - Layers

    /// The start of the playback in a layer's time space.
    private func startTime(of layer: CALayer) -> TimeInterval {
      let id = ObjectIdentifier(layer)
      // a new layer can have the address of a layer that's gone
      if let state = layerStates[id], state.layer === layer {
        return state.startTime
      }
      let layerStartTime = Self.nonzero(layer.convertTime(startTime, from: nil))
      layerStates[id] = LayerState(layer: layer, startTime: layerStartTime)
      removeEndedChanges(of: layer, at: layerStartTime)
      return layerStartTime
    }

    /// Converts a time of the playback to the layer's time space.
    private func layerTime(_ time: TimeInterval, of layer: CALayer) -> TimeInterval {
      Self.nonzero(startTime(of: layer) + time)
    }

    /// Moves a time of zero, which Core Animation takes as an unset begin time, by the least amount.
    private static func nonzero(_ layerTime: TimeInterval) -> TimeInterval {
      layerTime == 0 ? .leastNormalMagnitude : layerTime
    }

    /// The playback's changes of a layer, in the order they were made.
    private func ownChanges(of layer: CALayer) -> [LayerChange] {
      layer.timelineChanges.changes.filter { $0.playbackID == playbackID }
    }

    private func removeEndedChanges(of layer: CALayer, at layerTime: TimeInterval) {
      layer.timelineChanges.changes.removeAll { change in
        // other code can remove the animations, for example to animate the property itself. A change without a duration can
        // have none
        let isReplaced = !change.animations.isEmpty && change.animations.allSatisfy { layer.animation(forKey: $0.key) == nil }
        guard change.coveredTime <= layerTime || isReplaced else {
          return false
        }
        // Core Animation keeps them when the layer isn't on screen
        change.animations.forEach { layer.removeAnimation(forKey: $0.key) }
        return true
      }
    }

    // MARK: - Moves

    /// Whether a change adds to the playback's other changes of its property.
    private func addsUp(_ change: PropertyChange, on layer: CALayer) -> Bool {
      change.isAdditive && layerStates[ObjectIdentifier(layer)]?.replacedKeyPaths.contains { $0.overlapsKeyPath(change.keyPath) } != true
    }

    /// What the moves of a property add up to, which the layer can't always hold, see `LayerState.excesses`.
    private func sum(of keyPath: String, on layer: CALayer) -> AdditiveValue? {
      guard let value = layer.currentValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }) else {
        return nil
      }
      return value + (layerStates[ObjectIdentifier(layer)]?.excesses[keyPath] ?? value.zero)
    }

    /// Moves a property by a distance.
    ///
    /// - Parameters:
    ///   - keyPath: The key path of the property.
    ///   - distance: The distance.
    ///   - layer: The layer.
    ///   - timing: The timing of the move.
    ///   - layerTime: When the move begins.
    /// - Returns: The change made to the layer.
    @discardableResult
    private func move(_ keyPath: String,
                      by distance: AdditiveValue,
                      on layer: CALayer,
                      timing: AnimationTiming.Timing,
                      at layerTime: TimeInterval) -> LayerChange
    {
      let change = LayerChange(playbackID: playbackID, keyPath: keyPath, effect: .move(by: distance), timing: timing, beginTime: layerTime)

      // the layer moves as far as it can, and the rest is kept for the next move
      var layerDistance = distance
      if let current = layer.currentValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }), let sum = sum(of: keyPath, on: layer) {
        let end = Self.limited(sum + distance, of: keyPath)
        layerStates[ObjectIdentifier(layer)]?.excesses[keyPath] = sum + distance - end
        layerDistance = end - current
      }

      guard !Constants.rangedKeyPaths.contains(keyPath) else {
        moveInRange(change, by: layerDistance, on: layer, at: layerTime)
        return change
      }

      // the layer keeps its look until the move begins
      let start = layerDistance.scaled(by: keyPath == "transform.scale" ? -Constants.almostOne : -1).value
      let holdTime = startTime(of: layer)
      if timing.duration > 0 {
        add(to: change, of: layer, from: start, to: distance.zero.value, timing: timing, at: layerTime) {
          $0.isAdditive = true
          $0.fillMode = .backwards
        }
      } else if layerTime > holdTime {
        add(to: change, of: layer, from: start, to: start, timing: .hold(layerTime - holdTime), at: holdTime) {
          $0.isAdditive = true
        }
      }

      layer.timelineChanges.changes.append(change)
      if let current = layer.currentValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }) {
        layer.setModelValue((current + layerDistance).value, forKeyPath: keyPath)
      }
      return change
    }

    /// The part of a value that a layer can hold: no size or corner radius below 0, and an opacity from 0 to 1.
    private static func limited(_ value: AdditiveValue, of keyPath: String) -> AdditiveValue {
      switch value.value {
      case let size as CGSize where keyPath == Constants.size:
        return AdditiveValue(CGSize(width: max(0, size.width), height: max(0, size.height))) ?? value
      case let number as Double where Constants.rangedKeyPaths.contains(keyPath):
        return AdditiveValue(max(0, keyPath == Constants.cornerRadius ? number : min(number, 1))) ?? value
      default:
        return value
      }
    }

    /// Moves a number that Core Animation keeps in a range after each animation, such as the opacity. ComposeUI adds up the
    /// animations instead.
    private func moveInRange(_ change: LayerChange, by distance: AdditiveValue, on layer: CALayer, at layerTime: TimeInterval) {
      let keyPath = change.keyPath
      let end = (layer.value(forKeyPath: keyPath) as? Double ?? 0) + (distance.value as? Double ?? 0)
      let delayedTiming = AnimationTiming(timing: change.timing, delay: layerTime - layer.currentMediaTime)
      let updateAnimation: (CABasicAnimation) -> Void = {
        // the time can be in the past, unlike a delay
        $0.beginTime = layerTime
        $0.animationOwner = change
      }
      if keyPath == Constants.cornerRadius {
        layer.animate(keyPath: keyPath, to: CGFloat(end), timing: delayedTiming, updateAnimation: updateAnimation)
      } else {
        layer.animate(keyPath: keyPath, to: Float(end), timing: delayedTiming, updateAnimation: updateAnimation)
      }
      layer.timelineChanges.changes.append(change)
    }

    /// Jumps to the start of a move, and lets the playback's change before it jump back when it's undone.
    private func jump(_ keyPath: String, by distance: AdditiveValue, on layer: CALayer, at layerTime: TimeInterval) {
      ownChanges(of: layer).last { $0.keyPath == keyPath }?.nextJump = distance
      move(keyPath, by: distance, on: layer, timing: .hold(0), at: layerTime)
    }

    // MARK: - Other Properties

    /// Animates any other property.
    ///
    /// The model value is already the final one, so the playback's animations cover the property without a gap from the
    /// start of the playback until its last change ends. Where no change runs, an animation holds the value.
    private func changeValue(of keyPath: String,
                             from: Any? = nil,
                             to: Any,
                             isOffset: Bool = false,
                             on layer: CALayer,
                             timing: AnimationTiming.Timing,
                             at layerTime: TimeInterval) -> LayerChange
    {
      let earlierChanges = ownChanges(of: layer).filter { $0.keyPath.overlapsKeyPath(keyPath) }
      let coveredTime = earlierChanges.map(\.coveredTime).max() ?? startTime(of: layer)

      let current = layer.currentValue(forKeyPath: keyPath) ?? CALayer.transparentColor(like: to)
      var shown = current
      if layerTime < coveredTime {
        // an earlier change can still run then
        let animations = earlierChanges.flatMap(\.animations).map(\.animation)
        shown = shownValue(of: keyPath, on: layer, with: animations, at: layerTime) ?? current
        for change in earlierChanges where !keyPath.isSubKeyPath(of: change.keyPath) && change.isRunning(at: layerTime) {
          change.end(at: layerTime, showing: change.keyPath == keyPath ? shown : shownValue(of: change.keyPath, on: layer, with: animations, at: layerTime))
        }
      }
      let start = from ?? shown
      var to = to
      if isOffset, let startValue = start.flatMap({ AdditiveValue($0) }), let offset = AdditiveValue(to) {
        to = (startValue + offset).value
      }

      let change = LayerChange(playbackID: playbackID, keyPath: keyPath, effect: .value(from: start, to: to), timing: timing, beginTime: layerTime)

      // the changes of the property's parts show on top of the hold, so it begins with the last change of the whole, below it
      let hasParts = earlierChanges.contains { $0.keyPath.isSubKeyPath(of: keyPath) }
      let holdTime = hasParts ? (earlierChanges.last { $0.keyPath == keyPath }?.beginTime ?? startTime(of: layer)) - Constants.momentBefore : coveredTime
      if layerTime - holdTime > Constants.timeTolerance {
        add(to: change, of: layer, from: current, to: current, timing: .hold(layerTime - holdTime), at: holdTime)
      }
      if coveredTime - change.endTime > Constants.timeTolerance {
        // the earlier change would show again when this one ends
        add(to: change, of: layer, from: to, to: to, timing: .hold(coveredTime - layerTime), at: layerTime)
        change.coveredTime = coveredTime
      }
      if timing.duration > 0 {
        add(to: change, of: layer, from: start, to: to, timing: timing, at: layerTime)
      }

      layer.timelineChanges.changes.append(change)
      layer.setModelValue(to, forKeyPath: keyPath)
      return change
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
      let startTime = startTime(of: layer)
      guard !ownChanges(of: layer).contains(where: { $0.keyPath == keyPath }) else {
        return
      }

      func isReplaced(_ animatedKeyPath: String) -> Bool {
        animatedKeyPath.overlapsKeyPath(keyPath) && (!keyPath.isSubKeyPath(of: animatedKeyPath) || keyPath == Constants.size)
      }

      let layerTime = layer.currentMediaTime
      let animations = layer.propertyAnimations.filter { $0.keyPath.overlapsKeyPath(keyPath) }
      let replacedKeys = animations.filter { isReplaced($0.keyPath) }.map(\.key)
      // holding the property over an endless animation would never end
      let wholeEndTime = animations.filter { !isReplaced($0.keyPath) }.map { $0.animation.lastChangeTime(ifUncommitted: layerTime) }.filter(\.isFinite).max() ?? startTime
      guard !replacedKeys.isEmpty || wholeEndTime > startTime else {
        return
      }

      let value = shownValue(of: keyPath, on: layer, with: Array(layer.animations()), at: layerTime)
      replacedKeys.forEach(layer.removeAnimation(forKey:))
      layer.timelineChanges.changes.removeAll { isReplaced($0.keyPath) }
      guard let value else {
        return
      }
      layer.setModelValue(value, forKeyPath: keyPath)
      if wholeEndTime > startTime {
        let hold = LayerChange(playbackID: playbackID, keyPath: keyPath, effect: .value(from: value, to: value), timing: .hold(wholeEndTime - startTime), beginTime: startTime)
        add(to: hold, of: layer, from: value, to: value, timing: hold.timing, at: startTime)
        layer.timelineChanges.changes.append(hold)
      }
    }

    /// The value that a property shows at a time.
    ///
    /// - Parameters:
    ///   - keyPath: The key path of the property.
    ///   - layer: The layer.
    ///   - animations: The animations to take into account.
    ///   - layerTime: The time.
    /// - Returns: The value.
    private func shownValue(of keyPath: String, on layer: CALayer, with animations: [CAAnimation], at layerTime: TimeInterval) -> Any? {
      let layerTime = Self.nonzero(layerTime)
      let animations = animations.filter {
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
      guard let whole = layer.value(forKeyPath: keyPath.rootKeyPath) as? NSValue else {
        return nil
      }

      // the animations change a copy one by one, in the order that Core Animation applies them
      let copy = CALayer()
      copy.setValue(whole, forKeyPath: keyPath.rootKeyPath)
      for case let animation as CAPropertyAnimation in animations.sorted(by: { $0.beginTime(ifUncommitted: layerTime) < $1.beginTime(ifUncommitted: layerTime) }) {
        guard let animatedKeyPath = animation.keyPath, animatedKeyPath.overlapsKeyPath(keyPath) else {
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

    // MARK: - Animations

    /// Adds an animation to a change and its layer, without a fill by default.
    private func add(to change: LayerChange,
                     of layer: CALayer,
                     from: Any?,
                     to: Any?,
                     timing: AnimationTiming.Timing,
                     at layerTime: TimeInterval,
                     update: (CABasicAnimation) -> Void = { _ in })
    {
      let animation = CABasicAnimation.makeAnimation(AnimationTiming(timing: timing))
      animation.keyPath = change.keyPath
      animation.fromValue = from
      animation.toValue = to
      animation.beginTime = Self.nonzero(layerTime)
      animation.fillMode = .removed
      update(animation)

      let key = layer.timelineChanges.makeKey()
      layer.addWithOwnTiming(animation, forKey: key)
      change.animations.append((key, animation))
    }

    // MARK: - Constants

    private enum Constants {

      static let transform = "transform"

      /// How much of a scale's distance to begin with. The whole distance can take the scale to 0 while another change waits,
      /// such as from 1 to 2 and back, and a transform scaled to 0 loses its rotation.
      static let almostOne = 1 - 1e-5

      static let size = "bounds.size"
      static let cornerRadius = "cornerRadius"

      /// The numbers that Core Animation keeps in a range.
      static let rangedKeyPaths: Set<String> = ["opacity", "shadowOpacity", cornerRadius]

      /// How long before a change an animation begins, to be below it.
      static let momentBefore: TimeInterval = 1e-6

      /// How far apart times can be that are the same, for rounding errors.
      static let timeTolerance: TimeInterval = 1e-7
    }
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
    // ComposeUI sets the opacity of a view only from the property's own type
    let value = keyPath == "opacity" ? (value as? NSNumber)?.floatValue ?? value : value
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
