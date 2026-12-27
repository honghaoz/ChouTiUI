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
  /// The animations of a position or size are all additive, also for a change that isn't: it ends the playback's earlier
  /// moves where it begins. So the layer shows its model value without what is left of each move, and the animations of
  /// other playbacks still add to it.
  ///
  /// Any other property shows the last of its animations that began, since Core Animation applies them in the order they
  /// begin, and in the order they're added when they begin together. So an animation that holds a value after a change begins
  /// with the change, below it. If it began when the change ends, it would hide the changes that begin in between.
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

    /// Removes the animations that changes replace and that aren't the playback's.
    ///
    /// Call it once with all changes before the first one is animated, since the changes start from what it leaves.
    ///
    /// - Parameter changes: The changes, each with the layer to change.
    func takeOver(_ changes: [(layer: CALayer, change: PropertyChange)]) {
      let properties = changes.compactMap { layer, change in change.replacedKeyPath.map { (layer: layer, keyPath: $0) } }
      // the whole comes before its parts, since what it shows includes them
      for property in properties.sorted(by: { $0.keyPath < $1.keyPath }) {
        takeOver(property.keyPath, of: property.layer)
      }
    }

    /// Animates a change.
    ///
    /// - Parameters:
    ///   - change: The change.
    ///   - layer: The layer to change.
    ///   - timing: The timing of the change.
    ///   - beginTime: When the change begins, in the playback's time.
    /// - Returns: The changes made to the layer: the jump to an explicit start, if there is one, and then the change.
    func animate(_ change: PropertyChange, on layer: CALayer, timing: AnimationTiming.Timing, at beginTime: TimeInterval) -> [LayerChange] {
      let layerTime = layerTime(beginTime, of: layer)
      var changes: [LayerChange] = []

      switch change {
      case .geometry(let property, let from, let to, let isAdditive):
        if !isAdditive {
          endMoves(of: property, on: layer, at: layerTime)
        }
        if let from {
          changes.append(move(property, to: from, isToFixedValue: true, isJump: true, on: layer, timing: .hold(0), at: layerTime))
        }
        switch to {
        case .value(let end):
          changes.append(move(property, to: end, isToFixedValue: true, on: layer, timing: timing, at: layerTime))
        case .offset(let offset):
          changes.append(move(property, to: property.value(of: layer) + offset, on: layer, timing: timing, at: layerTime))
        }

      case .value(let keyPath, let from, let to):
        if let from {
          changes.append(changeValue(of: keyPath, to: from, isJump: true, on: layer, timing: .hold(0), at: layerTime))
        }
        changes.append(changeValue(of: keyPath, from: from, to: to, on: layer, timing: timing, at: layerTime))
      }
      return changes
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

      let undoingChange: LayerChange?
      switch change.effect {
      case .move(let property, let distance, _):
        undoingChange = move(property, to: property.value(of: layer) - distance, isJump: change.isJump, on: layer, timing: change.shownTiming, at: layerTime)
      case .value(let start, let end):
        undoingChange = start.map {
          changeValue(of: change.keyPath, to: $0, undoing: end, isJump: change.isJump, on: layer, timing: change.shownTiming, at: layerTime)
        }
      }
      undoingChange?.undoneChange = change
      return undoingChange
    }

    /// Removes the playback's animations and leaves the layers as they look now.
    func stop() {
      let mediaTime = CACurrentMediaTime()
      for layer in layerStates.values.compactMap(\.layer) {
        stop(layer, at: layer.convertTime(mediaTime, from: nil))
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

    private func stop(_ layer: CALayer, at layerTime: TimeInterval) {
      removeEndedChanges(of: layer, at: layerTime)
      let changes = ownChanges(of: layer)
      let animations = changes.flatMap(\.animations)

      // a part's value, such as the scale, isn't enough to restore a transform
      let keyPaths = Set(changes.filter { !$0.isMove && $0.coveredTime > layerTime }.map { $0.keyPath.root == "transform" ? "transform" : $0.keyPath })
      // other animations can still add to the property, so the value leaves them out
      let values = keyPaths.map { ($0, shownValue(of: $0, on: layer, with: animations.map(\.animation), at: layerTime)) }

      animations.forEach { layer.removeAnimation(forKey: $0.key) }
      GeometryProperty.allCases.forEach { stopMoves(of: $0, on: layer, at: layerTime) }
      layer.timelineChanges.changes.removeAll { $0.playbackID == playbackID }

      for case (let keyPath, let value?) in values {
        layer.setModelValue(value, forKeyPath: keyPath)
        // other playbacks can still change its parts
        for change in layer.timelineChanges.changes where change.keyPath.isPart(of: keyPath) {
          if case .value(_, let end) = change.effect {
            layer.setModelValue(end, forKeyPath: change.keyPath)
          }
        }
      }
    }

    // MARK: - Position and Size

    /// Moves the position or size, with an additive animation that counts down to zero at the final value.
    private func move(_ property: GeometryProperty,
                      to end: CGVector,
                      isToFixedValue: Bool = false,
                      isJump: Bool = false,
                      on layer: CALayer,
                      timing: AnimationTiming.Timing,
                      at layerTime: TimeInterval) -> LayerChange
    {
      let distance = end - property.value(of: layer)
      let effect = LayerChange.Effect.move(property, by: distance, isToFixedValue: isToFixedValue)
      let change = LayerChange(playbackID: playbackID, keyPath: property.rawValue, effect: effect, isJump: isJump, timing: timing, beginTime: layerTime)
      addAnimation(of: change, moving: property, by: distance, on: layer, holdingFrom: startTime(of: layer))
      layer.timelineChanges.changes.append(change)
      layer.setModelValue(property.boxed(end), forKeyPath: property.rawValue)
      return change
    }

    /// Adds the animation of a move. The layer keeps its look until the move begins.
    ///
    /// - Parameters:
    ///   - change: The move.
    ///   - property: The property that it moves.
    ///   - distance: The distance that it moves it by.
    ///   - layer: The layer.
    ///   - holdTime: The time from when on the layer keeps its look.
    private func addAnimation(of change: LayerChange, moving property: GeometryProperty, by distance: CGVector, on layer: CALayer, holdingFrom holdTime: TimeInterval) {
      let start = property.boxed(.zero - distance)
      if change.timing.duration > 0 {
        add(to: change, of: layer, from: start, to: property.boxed(.zero), timing: change.timing, at: change.beginTime) {
          $0.isAdditive = true
          $0.fillMode = .backwards
        }
      } else if change.beginTime > holdTime {
        add(to: change, of: layer, from: start, to: start, timing: .hold(change.beginTime - holdTime), at: holdTime) {
          $0.isAdditive = true
        }
      }
    }

    /// Ends the playback's moves that run at a time. The layer looks the same until then.
    private func endMoves(of property: GeometryProperty, on layer: CALayer, at layerTime: TimeInterval) {
      // the passes of a timeline that repeats forever are added ahead of time, so there can be later moves, which go on
      for change in ownChanges(of: layer) where change.isMove && change.keyPath == property.rawValue && change.isRunning(at: layerTime) {
        let remainingDistance = change.remainingDistance(at: layerTime)
        change.end(at: layerTime)
        layer.setModelValue(property.boxed(property.value(of: layer) - remainingDistance), forKeyPath: property.rawValue)

        for (key, animation) in change.animations {
          guard case .move(_, let distance, _) = change.effect, !change.isHidden, let shortAnimation = animation.copy() as? CABasicAnimation else {
            layer.removeAnimation(forKey: key)
            continue
          }
          shortAnimation.fromValue = property.boxed(.zero - distance)
          shortAnimation.toValue = property.boxed(remainingDistance)
          // unlike a shorter duration, it doesn't change the motion
          shortAnimation.repeatDuration = change.shownDuration
          layer.addWithOwnTiming(shortAnimation, forKey: key)
        }
      }
    }

    /// Takes back what is left of the playback's moves.
    ///
    /// A later move of another playback to a fixed value still ends there, so it moves the rest too, and the way back undoes it.
    private func stopMoves(of property: GeometryProperty, on layer: CALayer, at layerTime: TimeInterval) {
      var remainingDistance = CGVector.zero
      // the distances that moves of other playbacks take over
      var addedDistances: [ObjectIdentifier: CGVector] = [:]
      for change in layer.timelineChanges.changes where change.keyPath == property.rawValue && !change.hasEnded(at: layerTime) {
        guard change.playbackID != playbackID else {
          remainingDistance += change.remainingDistance(at: layerTime)
          continue
        }
        guard case .move(_, _, let isToFixedValue) = change.effect else {
          continue
        }
        let undoneDistance = change.undoneChange.flatMap { addedDistances[ObjectIdentifier($0)] } ?? .zero
        let distance = isToFixedValue ? remainingDistance : .zero - undoneDistance
        guard distance != .zero else {
          continue
        }
        let rest = change.makeMove(property, by: distance, isToFixedValue: isToFixedValue, at: layerTime)
        addAnimation(of: rest, moving: property, by: distance, on: layer, holdingFrom: layerTime)
        layer.timelineChanges.insert(rest, after: change)
        addedDistances[ObjectIdentifier(change)] = distance
        remainingDistance -= distance
      }
      if remainingDistance != .zero {
        layer.setModelValue(property.boxed(property.value(of: layer) - remainingDistance), forKeyPath: property.rawValue)
      }
    }

    // MARK: - Other Properties

    /// Animates any other property.
    ///
    /// The model value is already the final one, so the playback's animations cover the property without a gap from the
    /// start of the playback until its last change ends. Where no change runs, an animation holds the value.
    ///
    /// A change that undoes another one starts from where that one ended, if the layer still shows it.
    private func changeValue(of keyPath: String,
                             from: Any? = nil,
                             to: Any,
                             undoing undoneEnd: Any? = nil,
                             isJump: Bool = false,
                             on layer: CALayer,
                             timing: AnimationTiming.Timing,
                             at layerTime: TimeInterval) -> LayerChange
    {
      let earlierChanges = ownChanges(of: layer).filter { $0.keyPath.changesSameProperty(as: keyPath) }
      let coveredTime = earlierChanges.map(\.coveredTime).max() ?? startTime(of: layer)

      let current = layer.currentValue(forKeyPath: keyPath) ?? CALayer.transparentColor(like: to)
      var shown = current
      if layerTime < coveredTime {
        // an earlier change can still run then
        let animations = earlierChanges.flatMap(\.animations).map(\.animation)
        shown = shownValue(of: keyPath, on: layer, with: animations, at: layerTime) ?? current
        for change in earlierChanges where !change.isMove && !keyPath.isPart(of: change.keyPath) && change.isRunning(at: layerTime) {
          change.end(at: layerTime, showing: change.keyPath == keyPath ? shown : shownValue(of: change.keyPath, on: layer, with: animations, at: layerTime))
        }
      }
      let start = from ?? (keyPath.hasPrefix("transform.rotation") ? Self.angle(shown, withTurnsOf: undoneEnd) : shown)

      let change = LayerChange(playbackID: playbackID, keyPath: keyPath, effect: .value(from: start, to: to), isJump: isJump, timing: timing, beginTime: layerTime)

      // the changes of the property's parts show on top of the hold, so it begins with the last change of the whole, below it
      let hasParts = earlierChanges.contains { $0.keyPath.isPart(of: keyPath) }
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

    /// Adds full turns to an angle that a layer shows, since a transform's matrix doesn't keep them.
    ///
    /// - Parameters:
    ///   - angle: The angle.
    ///   - endAngle: The angle that a rotation ended at.
    /// - Returns: The end angle if both look the same, or the angle.
    private static func angle(_ angle: Any?, withTurnsOf endAngle: Any?) -> Any? {
      guard let shown = (angle as? NSNumber)?.doubleValue, let end = (endAngle as? NSNumber)?.doubleValue, abs((end - shown).remainder(dividingBy: 2 * .pi)) < 1e-6 else {
        return angle
      }
      return endAngle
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
        animatedKeyPath.changesSameProperty(as: keyPath) && (!keyPath.isPart(of: animatedKeyPath) || GeometryProperty(rawValue: keyPath) != nil)
      }

      let layerTime = layer.currentMediaTime
      let animations = layer.propertyAnimations.filter { $0.keyPath.changesSameProperty(as: keyPath) }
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
        let hold = LayerChange(playbackID: playbackID, keyPath: keyPath, effect: .value(from: value, to: value), isJump: false, timing: .hold(wholeEndTime - startTime), beginTime: startTime)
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

      /// How long before a change an animation begins, to be below it.
      static let momentBefore: TimeInterval = 1e-6

      /// How far apart times can be that are the same, for rounding errors.
      static let timeTolerance: TimeInterval = 1e-7
    }
  }
}

private extension String {

  /// The first part of a key path, such as `transform` of `transform.scale`.
  var root: String {
    String(prefix { $0 != "." })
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
