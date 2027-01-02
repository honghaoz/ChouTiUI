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

      /// The moves that aren't on the layer yet, by their property.
      var moves: [String: Moves] = [:]
    }

    /// The moves of a property that are added to the layer together.
    private struct Moves {

      /// What the moves add up to so far. On the way back, a step can take an opacity past 0 or 1, and a later step returns.
      var end: AdditiveValue

      /// The changes, each with a distance to add. A change can come again with more distance.
      var changes: [(change: LayerChange, distance: AdditiveValue)] = []
    }

    private let playbackID = PlaybackID()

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
    /// - Returns: The changes made to the layer: a jump to where the change starts, if it doesn't start there, and the change.
    func animate(_ change: PropertyChange, on layer: CALayer, timing: AnimationTiming.Timing, at beginTime: TimeInterval) -> [LayerChange] {
      let layerTime = layerTime(beginTime, of: layer)

      guard addsUp(change, on: layer), var to = AdditiveValue(change.to) else {
        return [changeValue(of: change.keyPath, from: change.from, to: change.to, isOffset: change.isOffset, on: layer, timing: timing, at: layerTime)]
      }
      land(change.keyPath, on: layer, at: layerTime)
      let current = currentEnd(of: change.keyPath, on: layer, at: layerTime) ?? to.zero
      let isMoving = layer.timelineChanges.changes.contains { $0.keyPath == change.keyPath && $0.isRunning(at: layerTime) }
      // a full turn that is over can turn again
      let start = change.from.flatMap { AdditiveValue($0) } ?? (!isMoving && change.keyPath == Constants.rotation ? current.withinHalfATurn : current)
      var changes: [LayerChange] = []
      if !(start - current).isZero {
        changes = [move(change.keyPath, by: start - current, on: layer, timing: .hold(0), at: layerTime, isJump: true)]
      }
      if change.isOffset {
        to += start
      }
      return changes + [move(change.keyPath, by: Self.limited(to, of: change.keyPath) - start, on: layer, timing: timing, at: layerTime)]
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
        return move(change.keyPath, by: distance.zero - distance, on: layer, timing: change.timing, at: layerTime, isJump: change.isJump)
      case .value(let start, let end):
        return start.map {
          changeValue(of: change.keyPath, from: end, to: $0, on: layer, timing: change.shownTiming, at: layerTime)
        }
      }
    }

    /// Removes the playback's animations. The layers show their model values, which stay the same.
    func stop() {
      for layer in layerStates.values.compactMap(\.layer) {
        let changes = ownChanges(of: layer)
        changes.flatMap(\.animations).forEach { layer.removeAnimation(forKey: $0.key) }
        // the ones that ComposeUI added up
        for keyPath in Constants.rangedKeyPaths.intersection(changes.map(\.keyPath)) {
          layer.removeAnimations(forKeyPath: keyPath, ownedBy: playbackID)
        }
        layer.timelineChanges.changes.removeAll { $0.playbackID === playbackID }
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
      layer.timelineChanges.changes.filter { $0.playbackID === playbackID }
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

    /// The value that a property goes to with all of its moves.
    private func end(of keyPath: String, on layer: CALayer) -> AdditiveValue? {
      if let moves = layerStates[ObjectIdentifier(layer)]?.moves[keyPath] {
        return moves.end
      }
      let layerValue = layer.currentValue(forKeyPath: keyPath).flatMap { AdditiveValue($0) }
      // the layer gives an angle back within half a turn. Something else can have set another one since
      if keyPath == Constants.rotation, let end = layer.timelineChanges.rotationEnd, let layerValue, end.layerValue.isClose(to: layerValue) {
        return end.angle
      }
      return layerValue
    }

    /// The value that a property goes to, before a move that begins at a time.
    private func currentEnd(of keyPath: String, on layer: CALayer, at layerTime: TimeInterval) -> AdditiveValue? {
      // the passes of a loop are made after the changes that wait next to it
      layer.timelineChanges.changes.reduce(end(of: keyPath, on: layer)) { end, change in
        guard change.beginTime > layerTime + Constants.timeTolerance, change.keyPath == keyPath, change.playbackID === playbackID,
              case .move(let distance) = change.effect
        else {
          return end
        }
        return end.map { $0 - distance }
      }
    }

    /// Lets the playback's last move before a time end at a value that the layer can hold, if none of its moves runs then.
    private func land(_ keyPath: String, on layer: CALayer, at layerTime: TimeInterval = .infinity) {
      let changes = ownChanges(of: layer).filter { $0.keyPath == keyPath && $0.beginTime <= layerTime + Constants.timeTolerance }
      guard changes.allSatisfy({ $0.hasEnded(at: layerTime) }), let end = currentEnd(of: keyPath, on: layer, at: layerTime),
            let last = changes.max(by: { ($0.endTime, $0.timing.duration) < ($1.endTime, $1.timing.duration) })
      else {
        return
      }
      let correction = Self.limited(end, of: keyPath) - end
      if !correction.isZero {
        last.addDistance(correction)
        add(correction, to: last, of: layer)
      }
    }

    /// Moves a property by a distance. The layer gets the animation with `addMoves()`.
    ///
    /// - Parameters:
    ///   - keyPath: The key path of the property.
    ///   - distance: The distance.
    ///   - layer: The layer.
    ///   - timing: The timing of the move.
    ///   - layerTime: When the move begins.
    ///   - isJump: Whether it's a jump to where another move starts.
    /// - Returns: The change made to the layer.
    private func move(_ keyPath: String,
                      by distance: AdditiveValue,
                      on layer: CALayer,
                      timing: AnimationTiming.Timing,
                      at layerTime: TimeInterval,
                      isJump: Bool = false) -> LayerChange
    {
      let change = LayerChange(playbackID: playbackID, keyPath: keyPath, effect: .move(by: distance), timing: timing, beginTime: layerTime, isJump: isJump)
      layer.timelineChanges.changes.append(change)
      add(distance, to: change, of: layer)
      return change
    }

    /// Moves a change's property by a distance, as a part of the change.
    private func add(_ distance: AdditiveValue, to change: LayerChange, of layer: CALayer) {
      let id = ObjectIdentifier(layer), keyPath = change.keyPath
      let end = (end(of: keyPath, on: layer) ?? distance.zero) + distance
      layerStates[id]?.moves[keyPath, default: Moves(end: end)].end = end
      layerStates[id]?.moves[keyPath]?.changes.append((change, distance))

      if !Constants.rangedKeyPaths.contains(keyPath) {
        // a later change can depend on it, such as a frame on the anchor point
        layer.setModelValue(Self.limited(end, of: keyPath).value, forKeyPath: keyPath)
      }
    }

    /// Adds the moves made since the last time to their layers.
    func addMoves() {
      for (id, state) in layerStates {
        guard let layer = state.layer else {
          continue
        }
        for (keyPath, moves) in state.moves {
          // a round of a loop ends at a value that the layer can hold, and so does a change that waits next to the loop
          land(keyPath, on: layer, at: moves.changes.map(\.change.endTime).max() ?? .infinity)
          land(keyPath, on: layer)
        }
        let landedMoves = layerStates[id]?.moves ?? [:]
        layerStates[id]?.moves = [:]
        for (keyPath, moves) in landedMoves {
          if Constants.rangedKeyPaths.contains(keyPath) {
            animate(moves, ofRangedKeyPath: keyPath, on: layer)
          } else {
            for (change, distance) in moves.changes where change.timing.duration > 0 || change.beginTime > state.startTime {
              // the layer keeps its look until the move begins
              let animation = CABasicAnimation.makeAnimation(AnimationTiming(timing: change.timing))
              animation.keyPath = keyPath
              animation.fromValue = distance.scaled(by: keyPath == Constants.scale ? -Constants.almostOne : -1).value
              animation.toValue = distance.zero.value
              animation.beginTime = change.beginTime
              animation.isAdditive = true
              add(animation, to: change, of: layer)
            }
          }
          if keyPath == Constants.rotation, let layerValue = layer.currentValue(forKeyPath: keyPath).flatMap({ AdditiveValue($0) }) {
            layer.timelineChanges.rotationEnd = (moves.end, layerValue)
          }
        }
      }
    }

    /// Adds the moves of a number that Core Animation keeps in a range after each animation, such as the opacity. ComposeUI
    /// adds up the animations instead.
    private func animate(_ moves: Moves, ofRangedKeyPath keyPath: String, on layer: CALayer) {
      var end = layer.value(forKeyPath: keyPath) as? Double ?? 0
      for (index, (change, distance)) in moves.changes.enumerated() {
        end += distance.value as? Double ?? 0
        if index == moves.changes.count - 1 {
          // the layer holds a value past the range until the last move, which lands in it, without a rounding error
          end = moves.end.value as? Double ?? end
        }
        // a change without a duration needs a delay to get an animation, and the begin time can be in the past, unlike a delay
        let timing = AnimationTiming(timing: change.timing, delay: max(change.beginTime - layer.currentMediaTime, .leastNormalMagnitude))
        // a jump at the start is over when the layer first shows the playback
        let isJumpAtStart = change.timing.duration <= 0 && change.beginTime <= startTime(of: layer)
        let updateAnimation: (CABasicAnimation) -> Void = { [playbackID] in
          $0.beginTime = isJumpAtStart ? change.beginTime - Constants.jumpTime : change.beginTime
          $0.animationOwner = playbackID
        }
        if keyPath == Constants.cornerRadius {
          layer.animate(keyPath: keyPath, to: CGFloat(end), timing: timing, updateAnimation: updateAnimation)
        } else {
          layer.animate(keyPath: keyPath, to: Float(end), timing: timing, updateAnimation: updateAnimation)
        }
      }
    }

    /// The part of a value that a layer can hold: no size, width or radius below 0, and an opacity from 0 to 1.
    private static func limited(_ value: AdditiveValue, of keyPath: String) -> AdditiveValue {
      switch value.value {
      case let size as CGSize where keyPath == Constants.size:
        return AdditiveValue(CGSize(width: max(0, size.width), height: max(0, size.height))) ?? value
      case let number as Double where Constants.positiveKeyPaths.contains(keyPath):
        return AdditiveValue(max(0, number)) ?? value
      case let number as Double where Constants.rangedKeyPaths.contains(keyPath):
        return AdditiveValue(min(max(0, number), 1)) ?? value
      case 0 as Double where keyPath == Constants.scale:
        // a transform scaled to 0 loses its rotation
        return AdditiveValue(1 - Constants.almostOne) ?? value
      default:
        return value
      }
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
        to = Self.limited(startValue + offset, of: keyPath).value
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
                     at layerTime: TimeInterval)
    {
      let animation = CABasicAnimation.makeAnimation(AnimationTiming(timing: timing))
      animation.keyPath = change.keyPath
      animation.fromValue = from
      animation.toValue = to
      animation.beginTime = Self.nonzero(layerTime)
      animation.fillMode = .removed
      add(animation, to: change, of: layer)
    }

    private func add(_ animation: CABasicAnimation, to change: LayerChange, of layer: CALayer) {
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

      static let rotation = "transform.rotation.z"
      static let scale = "transform.scale"
      static let size = "bounds.size"
      static let cornerRadius = "cornerRadius"

      /// The numbers that can't be below 0.
      static let positiveKeyPaths: Set<String> = [cornerRadius, "borderWidth", "shadowRadius"]

      /// The numbers that Core Animation keeps in a range.
      static let rangedKeyPaths: Set<String> = ["opacity", "shadowOpacity", cornerRadius]

      /// How long before a change an animation begins, to be below it.
      static let momentBefore: TimeInterval = 1e-6

      /// More than the time that an animation without a duration takes.
      static let jumpTime: TimeInterval = 0.001

      /// How far apart times can be that are the same, for rounding errors.
      static let timeTolerance: TimeInterval = 1e-7
    }
  }
}

private extension AdditiveValue {

  /// The angle in radians that a layer gives back for the angle, from minus half a turn to half a turn.
  var withinHalfATurn: AdditiveValue {
    (value as? Double).flatMap { AdditiveValue($0.remainder(dividingBy: 2 * .pi)) } ?? self
  }

  /// Whether another number is the same except for the rounding errors of a transform.
  func isClose(to other: AdditiveValue) -> Bool {
    ((self - other).value as? Double).map { abs($0) < 1e-6 } ?? false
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
