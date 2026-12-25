//
//  LayerChangeAnimator.swift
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

/// Adds the Core Animation animations of a playback.
///
/// The changes of a property are added in the order they begin, and each one sets the model value to where it ends, so
/// the model value is always where the next change starts from.
///
/// A layer shows its model value plus its additive animations, except while an animation that isn't additive replaces the
/// model value and the animations before it.
///
/// Core Animation applies the animations in the order they begin, and in the order they're added when they begin together.
/// So an animation that holds a value after a change begins with the change, below it. If it began when the change ends,
/// it would hide the changes that begin in between.
///
/// The times are in seconds since the start of the playback.
final class LayerChangeAnimator {

  /// When the animations of a position or size run.
  private struct GeometryTimes {

    /// When the last animation ends.
    var endTime: TimeInterval = 0

    /// When animations that aren't additive replace the model value. The ranges are in order and don't overlap.
    var replacedRanges: [Range<TimeInterval>] = []

    /// The times before a time when the model value shows.
    ///
    /// - Parameter time: The time.
    /// - Returns: The ranges between the replaced ones.
    func modelValueRanges(before time: TimeInterval) -> [Range<TimeInterval>] {
      var ranges: [Range<TimeInterval>] = []
      var startTime: TimeInterval = 0
      for range in replacedRanges where range.lowerBound < time {
        if startTime < range.lowerBound {
          ranges.append(startTime ..< range.lowerBound)
        }
        startTime = range.upperBound
      }
      if startTime < time {
        ranges.append(startTime ..< time)
      }
      return ranges
    }
  }

  /// When the changes of any other property run.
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

    /// The key paths whose other animations the playback has removed.
    var takenOverKeyPaths: Set<String> = []

    /// The times of the playback's animations of the position and the size.
    var geometryTimes: [LayerGeometryProperty: GeometryTimes] = [:]

    /// The times of the other animated properties, by key path.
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

  /// Animates a change.
  ///
  /// - Parameters:
  ///   - change: The change.
  ///   - layer: The layer to change.
  ///   - timing: The timing of the change.
  ///   - beginTime: When the change begins.
  /// - Returns: The change back to where the change starts, or `nil` when it starts from no value.
  func animate(_ change: LayerPropertyChange, on layer: CALayer, timing: AnimationTiming.Timing, at beginTime: TimeInterval) -> LayerPropertyChange? {
    let id = ObjectIdentifier(layer)
    // a new layer can have the address of a layer that's gone
    if layerStates[id]?.layer !== layer {
      layerStates[id] = LayerState(layer: layer, startTime: layer.convertTime(startTime, from: nil))
    }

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
      let keys = (layer.animationKeys() ?? []).filter { $0.hasPrefix(keyPrefix) }
      let keysByKeyPath = Dictionary(grouping: keys) { (layer.animation(forKey: $0) as? CAPropertyAnimation)?.keyPath ?? "" }

      // the whole comes before its parts, whose animations show on top of it
      for (keyPath, keys) in keysByKeyPath.sorted(by: { $0.key < $1.key }) {
        remove(keys, of: keyPath, from: layer, at: layerTime)
      }
    }

    layerStates = [:]
  }

  // MARK: - Private

  /// Animates a position or size.
  ///
  /// An additive animation counts down to zero at the final value, on top of the animations that are running. Any other
  /// animation replaces them, until the last of them ends so that none shows again.
  private func animate(_ property: LayerGeometryProperty,
                       from: CGVector?,
                       to: LayerPropertyChange.Target,
                       isAdditive: Bool,
                       on layer: CALayer,
                       timing: AnimationTiming.Timing,
                       at beginTime: TimeInterval) -> LayerPropertyChange?
  {
    let id = ObjectIdentifier(layer)
    let keyPath = property.rawValue
    if !isAdditive {
      takeOver(keyPath, of: layer)
    }

    let current = property.value(of: layer)
    let shown = isAdditive ? nil : property.unboxed(layer.shownValue(forKeyPath: keyPath, at: layerTime(beginTime, of: layer)))
    let start = from ?? shown ?? current
    let end: CGVector
    switch to {
    case .value(let value):
      end = value
    case .offset(let offset):
      end = start + offset
    }

    let duration = timing.animationDuration
    let endTime = beginTime + duration
    var times = layerStates[id]?.geometryTimes[property] ?? GeometryTimes()

    // the layer keeps its look until the change begins. A hold can't span a replaced range: an animation that begins later
    // and isn't additive hides it, so each range has its own.
    if isAdditive {
      // without a duration, the layer jumps to the end
      let animationStart = duration > 0 ? start : end
      for range in times.modelValueRanges(before: beginTime) + times.replacedRanges.map({ $0.clamped(to: 0 ..< beginTime) }) {
        hold(property, adding: current - animationStart, during: range, on: layer)
      }
      // the new model value doesn't show while it's replaced, so its change is added there
      for range in times.replacedRanges {
        hold(property, adding: end - current, during: range, on: layer)
      }
      if animationStart != end {
        add(keyPath, from: property.boxed(animationStart - end), to: property.boxed(.zero), timing: timing, at: beginTime, on: layer) {
          $0.isAdditive = true
          $0.fillMode = .backwards
        }
      }
      times.endTime = max(times.endTime, endTime)
    } else {
      for range in times.modelValueRanges(before: beginTime) {
        hold(property, adding: current - end, during: range, on: layer)
      }
      if endTime < times.endTime {
        // the earlier animations would show again when this one ends
        add(keyPath, from: property.boxed(end), to: property.boxed(end), timing: .hold(times.endTime - beginTime), at: beginTime, on: layer)
      }
      if duration > 0 {
        add(keyPath, from: property.boxed(start), to: property.boxed(end), timing: timing, at: beginTime, on: layer)
      }
      times.endTime = max(times.endTime, endTime)
      times.replacedRanges = times.replacedRanges.map { $0.clamped(to: 0 ..< beginTime) } + [beginTime ..< times.endTime]
    }

    // a timeline that repeats forever would keep adding ranges
    let elapsedTime = layer.currentTime - (layerStates[id]?.startTime ?? 0)
    times.replacedRanges.removeAll { $0.isEmpty || $0.upperBound < elapsedTime }
    layerStates[id]?.geometryTimes[property] = times

    layer.setModelValue(property.boxed(end), forKeyPath: keyPath)

    let origin = from ?? current
    return .geometry(property, from: nil, to: isAdditive ? .offset(origin - end) : .value(origin), isAdditive: isAdditive)
  }

  /// Adds a constant to a position or size for a while.
  private func hold(_ property: LayerGeometryProperty, adding vector: CGVector, during range: Range<TimeInterval>, on layer: CALayer) {
    guard vector != .zero, !range.isEmpty else {
      return
    }
    add(property.rawValue, from: property.boxed(vector), to: property.boxed(vector), timing: .hold(range.upperBound - range.lowerBound), at: range.lowerBound, on: layer) {
      $0.isAdditive = true
    }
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
                       at beginTime: TimeInterval) -> LayerPropertyChange?
  {
    let id = ObjectIdentifier(layer)
    takeOver(keyPath, of: layer)
    let valueTimes = (layerStates[id]?.valueTimes ?? [:]).filter { $0.key.changesSameProperty(as: keyPath) }
    let coveredTime = valueTimes.values.map(\.endTime).max() ?? 0

    var current = layer.currentValue(forKeyPath: keyPath) ?? CALayer.transparentColor(like: to)
    if let lastAngle, let angle = (current as? NSNumber)?.doubleValue, abs((lastAngle - angle).remainder(dividingBy: 2 * .pi)) < 1e-6 {
      current = lastAngle
    }
    let start: Any?
    if let from {
      start = from
    } else if beginTime < coveredTime {
      // an earlier change is still running then
      start = shownValue(of: keyPath, on: layer, at: layerTime(beginTime, of: layer)) ?? current
    } else {
      start = current
    }

    // the changes of the property's parts show on top of the hold, so it begins with the last change of the whole, below it
    let hasParts = valueTimes.keys.contains { $0.isPart(of: keyPath) }
    let holdTime = hasParts ? (valueTimes[keyPath]?.beginTime ?? 0) - Constants.momentBefore : coveredTime
    if beginTime > holdTime {
      add(keyPath, from: current, to: current, timing: .hold(beginTime - holdTime), at: holdTime, on: layer)
    }
    let duration = timing.animationDuration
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

  /// Removes the animations of a property that aren't the playback's, the first time that it's called for the property.
  ///
  /// - Parameters:
  ///   - keyPath: The key path of the property.
  ///   - layer: The layer.
  private func takeOver(_ keyPath: String, of layer: CALayer) {
    let id = ObjectIdentifier(layer)
    guard let startTime = layerStates[id]?.startTime, layerStates[id]?.takenOverKeyPaths.insert(keyPath).inserted == true else {
      return
    }

    let layerTime = layer.currentTime
    var keys: [String] = []
    for key in layer.animationKeys() ?? [] where !key.hasPrefix(keyPrefix) {
      guard let animation = layer.animation(forKey: key) as? CAPropertyAnimation,
            let animatedKeyPath = animation.keyPath,
            animatedKeyPath.changesSameProperty(as: keyPath)
      else {
        continue
      }
      if keyPath.isPart(of: animatedKeyPath), LayerGeometryProperty(rawValue: keyPath) == nil {
        // it changes other parts too, so it stays, and this part's animations cover it until it ends
        let endTime = animation.lastChangeTime(ifUncommitted: layerTime) - startTime
        if endTime.isFinite {
          layerStates[id]?.valueTimes[animatedKeyPath] = ValueTimes(endTime: endTime)
        }
      } else {
        keys.append(key)
      }
    }
    if !keys.isEmpty {
      remove(keys, of: keyPath, from: layer, at: layerTime)
    }
  }

  /// The value that a property shows at a time.
  ///
  /// - Parameters:
  ///   - keyPath: The key path of the property.
  ///   - layer: The layer.
  ///   - layerTime: The time in the layer's time space.
  /// - Returns: The value.
  private func shownValue(of keyPath: String, on layer: CALayer, at layerTime: TimeInterval) -> Any? {
    let root = keyPath.root
    let animations = (layer.animationKeys() ?? [])
      .compactMap { layer.animation(forKey: $0) as? CAPropertyAnimation }
      .filter { $0.keyPath?.changesSameProperty(as: keyPath) == true }
    if keyPath == root, animations.allSatisfy({ $0.keyPath == root }) {
      return layer.shownValue(forKeyPath: keyPath, at: layerTime)
    }

    // the animations of the whole and of its parts change a copy one by one, in the order that Core Animation applies them
    let copy = CALayer()
    copy.setValue(layer.value(forKeyPath: root), forKeyPath: root)
    for animation in animations.sorted(by: { $0.beginTime < $1.beginTime }) {
      guard let animatedKeyPath = animation.keyPath else {
        continue
      }
      // an animation that doesn't show at the time leaves the current value
      copy.setValue(copy.currentValue(forKeyPath: animatedKeyPath), forKeyPath: animatedKeyPath)
      copy.add(animation, forKey: "animation")
      guard let value = copy.shownValue(forKeyPath: animatedKeyPath, at: layerTime) else {
        // an animation that can't be computed, such as one that repeats
        return layer.presentation()?.currentValue(forKeyPath: keyPath)
      }
      copy.removeAllAnimations()
      copy.setValue(value, forKeyPath: animatedKeyPath)
    }
    return copy.currentValue(forKeyPath: keyPath)
  }

  /// Removes animations of a property, and leaves the property as it looks now.
  ///
  /// - Parameters:
  ///   - keys: The keys of the animations.
  ///   - keyPath: The key path of the property.
  ///   - layer: The layer.
  ///   - layerTime: The current time of the layer.
  private func remove(_ keys: [String], of keyPath: String, from layer: CALayer, at layerTime: TimeInterval) {
    let layerTime = Self.nonzero(layerTime)
    let shownValue = shownValue(of: keyPath, on: layer, at: layerTime)
    keys.forEach(layer.removeAnimation(forKey:))

    if let property = LayerGeometryProperty(rawValue: keyPath) {
      // the remaining animations can still add to the property, so the model value takes only what the removed ones added
      if let before = property.unboxed(shownValue), let after = property.unboxed(layer.shownValue(forKeyPath: keyPath, at: layerTime)) {
        layer.setModelValue(property.boxed(property.value(of: layer) + (before - after)), forKeyPath: keyPath)
      }
    } else if let shownValue {
      layer.setModelValue(shownValue, forKeyPath: keyPath)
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

private extension CALayer {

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
