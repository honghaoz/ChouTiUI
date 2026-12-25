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

    /// When animations that aren't additive replace the model value. The ranges don't overlap.
    var replacedRanges: [Range<TimeInterval>] = []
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

    /// The time until which the playback's animations cover each property that they replace.
    var coveredTimes: [String: TimeInterval] = [:]

    /// The times of the playback's animations of the position and the size.
    var geometryTimes: [LayerGeometryProperty: GeometryTimes] = [:]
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
    case .value(let keyPath, let from, let to):
      return animate(keyPath: keyPath, from: from, to: to, on: layer, timing: timing, at: beginTime)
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

      for (keyPath, keys) in keysByKeyPath {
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
      takeOver(keyPath, animatedBy: property.animatedKeyPaths, of: layer)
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

    // the new model value doesn't show while it's replaced, so its change is added there
    for range in times.replacedRanges {
      hold(property, adding: end - current, during: range, on: layer)
    }

    if isAdditive {
      // without a duration, the layer jumps to the end
      let animationStart = duration > 0 ? start : end
      // the layer keeps its current value until it jumps to where the animation starts
      hold(property, adding: current - animationStart, during: 0 ..< beginTime, on: layer)
      if animationStart != end {
        add(keyPath, from: property.boxed(animationStart - end), to: property.boxed(.zero), timing: timing, at: beginTime, on: layer) {
          $0.isAdditive = true
          $0.fillMode = .backwards
        }
      }
      times.endTime = max(times.endTime, endTime)
    } else {
      hold(property, adding: current - end, during: 0 ..< beginTime, on: layer)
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
    let elapsedTime = layer.convertTime(CACurrentMediaTime(), from: nil) - (layerStates[id]?.startTime ?? 0)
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
  private func animate(keyPath: String,
                       from: Any?,
                       to: Any,
                       on layer: CALayer,
                       timing: AnimationTiming.Timing,
                       at beginTime: TimeInterval) -> LayerPropertyChange?
  {
    let id = ObjectIdentifier(layer)
    let coveredTime = layerStates[id]?.coveredTimes[keyPath] ?? 0
    takeOver(keyPath, animatedBy: [keyPath], of: layer)

    let current = layer.value(forKeyPath: keyPath) ?? CALayer.transparentColor(like: to)
    let start: Any?
    if let from {
      start = from
    } else if beginTime < coveredTime {
      // an earlier change is still running then
      start = layer.shownValue(forKeyPath: keyPath, at: layerTime(beginTime, of: layer)) ?? current
    } else {
      start = current
    }

    if beginTime > coveredTime {
      add(keyPath, from: current, to: current, timing: .hold(beginTime - coveredTime), at: coveredTime, on: layer)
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
    layerStates[id]?.coveredTimes[keyPath] = max(coveredTime, endTime)

    return start.map { .value(keyPath: keyPath, from: nil, to: $0) }
  }

  /// Removes the animations of a property that aren't the playback's, the first time that it's called for the property.
  ///
  /// - Parameters:
  ///   - keyPath: The key path of the property.
  ///   - animatedKeyPaths: The key paths whose animations change the property.
  ///   - layer: The layer.
  private func takeOver(_ keyPath: String, animatedBy animatedKeyPaths: Set<String>, of layer: CALayer) {
    guard layerStates[ObjectIdentifier(layer)]?.takenOverKeyPaths.insert(keyPath).inserted == true else {
      return
    }

    let keys = (layer.animationKeys() ?? []).filter { key in
      guard !key.hasPrefix(keyPrefix), let animatedKeyPath = (layer.animation(forKey: key) as? CAPropertyAnimation)?.keyPath else {
        return false
      }
      return animatedKeyPaths.contains(animatedKeyPath)
    }
    if !keys.isEmpty {
      remove(keys, of: keyPath, from: layer, at: layer.convertTime(CACurrentMediaTime(), from: nil))
    }
  }

  /// Removes animations of a property, and leaves the property as it looks now.
  ///
  /// - Parameters:
  ///   - keys: The keys of the animations.
  ///   - keyPath: The key path of the property.
  ///   - layer: The layer.
  ///   - layerTime: The current time of the layer.
  private func remove(_ keys: [String], of keyPath: String, from layer: CALayer, at layerTime: TimeInterval) {
    let shownValue = layer.shownValue(forKeyPath: keyPath, at: layerTime)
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
    layer.add(animation, forKey: "\(keyPrefix)\(animationCount)")
  }

  /// Converts a time of the playback to the layer's time space.
  private func layerTime(_ time: TimeInterval, of layer: CALayer) -> TimeInterval {
    let layerTime = (layerStates[ObjectIdentifier(layer)]?.startTime ?? 0) + time
    // Core Animation takes a begin time of zero as unset
    return layerTime == 0 ? .leastNormalMagnitude : layerTime
  }
}

private extension AnimationTiming.Timing {

  /// A timing for an animation that holds a value.
  static func hold(_ duration: TimeInterval) -> AnimationTiming.Timing {
    .timingFunction(duration, CAMediaTimingFunction(name: .linear))
  }
}

private extension CALayer {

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
