//
//  AnimatedGeometry.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/25/26.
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

/// The frame that a layer's animations give it over time.
///
/// The layer and the animations are read once, so make a new one when they change.
struct AnimatedGeometry {

  private let modelGeometry: FrameGeometry
  private let anchorPoint: CGPoint
  private let animations: [GeometryAnimation]
  private let commitTime: TimeInterval

  /// Read a layer and its animations.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - animations: The layer's animations, in the order that Core Animation applies them.
  ///   - keyPaths: The key paths to evaluate. The other animations in a group are left out.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet.
  init(layer: CALayer, animations: [CAAnimation], keyPaths: Set<String>, commitTime: TimeInterval) {
    modelGeometry = FrameGeometry(position: layer.position, size: layer.bounds.size)
    anchorPoint = layer.anchorPoint
    self.animations = animations.map { GeometryAnimation($0, keyPaths: keyPaths) }
    self.commitTime = commitTime
  }

  /// Returns the frame at a time.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: The frame, or `nil` if an animation can't be evaluated.
  func frame(at time: TimeInterval) -> CGRect? {
    geometry(at: time).map { geometry in
      CGRect(
        x: geometry.x - anchorPoint.x * geometry.width,
        y: geometry.y - anchorPoint.y * geometry.height,
        width: geometry.width,
        height: geometry.height
      )
    }
  }

  /// Returns the size at a time.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - allowsNegativeSize: Whether an animation can give a negative size, which Core Animation shows as a positive one.
  /// - Returns: The size, or `nil` if an animation can't be evaluated, or gives a negative size that isn't allowed.
  func size(at time: TimeInterval, allowsNegativeSize: Bool = true) -> CGSize? {
    guard let geometry = geometry(at: time), allowsNegativeSize || !geometry.hadNegativeSize else {
      return nil
    }
    return CGSize(width: geometry.width, height: geometry.height)
  }

  private func geometry(at time: TimeInterval) -> FrameGeometry? {
    var geometry = modelGeometry
    for animation in animations {
      let elapsedTime = animation.clock.elapsedTime(at: time, ifUncommitted: commitTime)
      if animation.clock.isRemovedOnCompletion, animation.clock.isFinished(elapsedTime: elapsedTime) {
        continue
      }
      guard animation.apply(to: &geometry, modelGeometry: modelGeometry, elapsedTime: elapsedTime) else {
        return nil
      }
    }
    return geometry
  }
}

/// An animation of a layer's geometry, read once.
private struct GeometryAnimation {

  /// What the animation does to the geometry.
  private enum Effect {

    case group([GeometryAnimation])
    case basic([WritableKeyPath<FrameGeometry, CGFloat>], BasicValues, isAdditive: Bool)
    case keyframes([WritableKeyPath<FrameGeometry, CGFloat>], KeyframeValues, isAdditive: Bool)

    /// It animates something else.
    case none

    /// It can't be evaluated.
    case unsupported
  }

  let clock: AnimationClock
  private let effect: Effect

  /// Read an animation.
  ///
  /// - Parameters:
  ///   - animation: The animation.
  ///   - keyPaths: The key paths to evaluate.
  init(_ animation: CAAnimation, keyPaths: Set<String>) {
    clock = AnimationClock(animation)
    effect = Self.effect(of: animation, keyPaths: keyPaths)
  }

  private static func effect(of animation: CAAnimation, keyPaths: Set<String>) -> Effect {
    if let group = animation as? CAAnimationGroup {
      return .group((group.animations ?? []).filter { $0.animates(keyPaths) }.map { GeometryAnimation($0, keyPaths: keyPaths) })
    }
    guard let animation = animation as? CAPropertyAnimation,
          let keyPath = animation.keyPath,
          keyPaths.contains(keyPath),
          let parts = FrameGeometry.keyPaths[keyPath]
    else {
      return .none
    }
    guard !animation.isCumulative else {
      return .unsupported
    }
    switch animation {
    case let animation as CABasicAnimation:
      return BasicValues(animation, count: parts.count).map { .basic(parts, $0, isAdditive: animation.isAdditive) } ?? .unsupported
    case let animation as CAKeyframeAnimation:
      return KeyframeValues(animation, count: parts.count).map { .keyframes(parts, $0, isAdditive: animation.isAdditive) } ?? .unsupported
    default:
      return .unsupported
    }
  }

  /// Applies the animation's value to a layer's geometry.
  ///
  /// - Parameters:
  ///   - geometry: The geometry that the animations before this one give the layer.
  ///   - modelGeometry: The layer's geometry without animations.
  ///   - elapsedTime: The time since the animation began.
  /// - Returns: Whether the animation can be evaluated.
  func apply(to geometry: inout FrameGeometry, modelGeometry: FrameGeometry, elapsedTime: TimeInterval) -> Bool {
    guard clock.isSupported else {
      return false
    }

    switch effect {
    case .group(let animations):
      guard let groupTime = clock.groupTime(elapsedTime: elapsedTime) else {
        return true
      }
      return animations.allSatisfy {
        $0.apply(to: &geometry, modelGeometry: modelGeometry, elapsedTime: groupTime - $0.clock.beginTime)
      }
    case .basic(let parts, let values, let isAdditive):
      guard let progress = clock.progress(elapsedTime: elapsedTime) else {
        return true
      }
      for (index, part) in parts.enumerated() {
        let currentValue = geometry[keyPath: part]
        let value = values.value(index, at: progress, currentValue: currentValue, modelValue: modelGeometry[keyPath: part])
        geometry[keyPath: part] = isAdditive ? currentValue + value : value
      }
    case .keyframes(let parts, let values, let isAdditive):
      guard let progress = clock.progress(elapsedTime: elapsedTime) else {
        return true
      }
      let keyframe = values.keyframe(at: progress)
      for (index, part) in parts.enumerated() {
        let value = values.value(index, at: keyframe)
        geometry[keyPath: part] = isAdditive ? geometry[keyPath: part] + value : value
      }
    case .none:
      return true
    case .unsupported:
      return clock.progress(elapsedTime: elapsedTime) == nil
    }

    // Core Animation turns a negative size positive
    geometry.hadNegativeSize = geometry.hadNegativeSize || geometry.width < 0 || geometry.height < 0
    geometry.width = abs(geometry.width)
    geometry.height = abs(geometry.height)
    return true
  }
}

/// The values of a basic animation, by the parts of the geometry that it animates.
private struct BasicValues {

  private let from: [CGFloat]?
  private let to: [CGFloat]?
  private let by: [CGFloat]?

  /// Read the values of an animation.
  ///
  /// - Parameters:
  ///   - animation: The animation.
  ///   - count: The number of parts that the animation's key path has.
  /// - Returns: `nil` if a value has another number of parts.
  init?(_ animation: CABasicAnimation, count: Int) {
    from = FrameGeometry.components(of: animation.fromValue)
    to = FrameGeometry.components(of: animation.toValue)
    by = from != nil && to != nil ? nil : FrameGeometry.components(of: animation.byValue)
    guard [from, to, by].allSatisfy({ $0 == nil || $0?.count == count }) else {
      return nil
    }
  }

  /// Returns the animation's value for a part.
  ///
  /// - Parameters:
  ///   - index: The index of the part.
  ///   - progress: The progress from the from value to the to value.
  ///   - currentValue: The value that the animations before this one give, which it goes from without a from value.
  ///   - modelValue: The layer's own value, which it goes to without a to value.
  /// - Returns: The value.
  func value(_ index: Int, at progress: CGFloat, currentValue: CGFloat, modelValue: CGFloat) -> CGFloat {
    let to = to?[index]
    let by = by?[index]
    let start = from?[index] ?? to.flatMap { to in by.map { to - $0 } } ?? currentValue
    let end = to ?? by.map { start + $0 } ?? modelValue
    return start + (end - start) * progress
  }
}

/// The values of a keyframe animation, by the parts of the geometry that it animates.
private struct KeyframeValues {

  /// A place in the keyframes.
  struct Keyframe {

    /// The index of the keyframe before it.
    let index: Int

    /// How far it is to the next keyframe, `nil` when the value stays until then.
    let progress: CGFloat?
  }

  private let values: [[CGFloat]]
  private let timingFunctions: [CAMediaTimingFunction]
  private let isDiscrete: Bool

  /// When the keyframes show, from 0 to 1. A discrete value has a duration, so there is one more, the end of the last value.
  private let keyTimes: [CGFloat]

  /// Read the values of an animation.
  ///
  /// - Parameters:
  ///   - animation: The animation.
  ///   - count: The number of parts that the animation's key path has.
  /// - Returns: `nil` for keyframes along a path or a curve, or if the values or the key times don't fit.
  init?(_ animation: CAKeyframeAnimation, count: Int) {
    guard animation.path == nil, animation.calculationMode == .linear || animation.calculationMode == .discrete else {
      return nil
    }
    values = (animation.values ?? []).compactMap { FrameGeometry.components(of: $0) }
    guard values.count > 1, values.count == animation.values?.count, values.allSatisfy({ $0.count == count }) else {
      return nil
    }
    isDiscrete = animation.calculationMode == .discrete
    let segmentCount = isDiscrete ? values.count : values.count - 1
    // without key times, the keyframes are evenly spread
    keyTimes = animation.keyTimes?.map { CGFloat($0.doubleValue) } ?? (0 ... segmentCount).map { CGFloat($0) / CGFloat(segmentCount) }
    guard keyTimes.count == segmentCount + 1 else {
      return nil
    }
    timingFunctions = animation.timingFunctions ?? []
  }

  /// Returns the place in the keyframes for a progress.
  ///
  /// - Parameter progress: The progress through the key times.
  /// - Returns: The place.
  func keyframe(at progress: CGFloat) -> Keyframe {
    // a timing function can go past the ends, where the first or the last value shows
    let progress = progress.clamped(to: 0 ... 1)
    let index = keyTimes.dropLast().lastIndex { $0 <= progress } ?? 0
    guard !isDiscrete else {
      return Keyframe(index: index, progress: nil)
    }
    let segmentDuration = keyTimes[index + 1] - keyTimes[index]
    var segmentProgress = segmentDuration > 0 ? ((progress - keyTimes[index]) / segmentDuration).clamped(to: 0 ... 1) : 1
    if index < timingFunctions.count {
      segmentProgress = timingFunctions[index].solveForInput(Float(segmentProgress)).map { CGFloat($0) } ?? segmentProgress
    }
    return Keyframe(index: index, progress: segmentProgress)
  }

  /// Returns the animation's value for a part.
  ///
  /// - Parameters:
  ///   - index: The index of the part.
  ///   - keyframe: The place in the keyframes.
  /// - Returns: The value.
  func value(_ index: Int, at keyframe: Keyframe) -> CGFloat {
    let start = values[keyframe.index][index]
    return keyframe.progress.map { start + (values[keyframe.index + 1][index] - start) * $0 } ?? start
  }
}

/// The parts of a layer's geometry that make its frame.
struct FrameGeometry {

  /// Whether an animation gave a negative size, which was turned positive.
  var hadNegativeSize = false

  var x: CGFloat
  var y: CGFloat
  var width: CGFloat
  var height: CGFloat

  /// Initialize a geometry.
  ///
  /// - Parameters:
  ///   - position: The layer's position.
  ///   - size: The size of the layer's bounds.
  init(position: CGPoint, size: CGSize) {
    x = position.x
    y = position.y
    width = size.width
    height = size.height
  }

  /// The parts that an animation of a key path animates.
  static let keyPaths: [String: [WritableKeyPath<FrameGeometry, CGFloat>]] = [
    "position": [\.x, \.y],
    "position.x": [\.x],
    "position.y": [\.y],
    "bounds": [\.width, \.height],
    "bounds.size": [\.width, \.height],
    "bounds.size.width": [\.width],
    "bounds.size.height": [\.height],
  ]

  /// The key paths of the frame.
  static let frameKeyPaths = Set(keyPaths.keys)

  /// The key paths of the size.
  static let sizeKeyPaths: Set<String> = ["bounds", "bounds.size", "bounds.size.width", "bounds.size.height"]

  /// Returns the parts of an animation's value, in the order of `keyPaths`.
  ///
  /// - Parameter value: A value of the animation, such as its `fromValue`.
  /// - Returns: The parts, or `nil` for a value that isn't a point, a size, a rect or a number.
  static func components(of value: Any?) -> [CGFloat]? {
    switch value {
    case let point as CGPoint:
      return [point.x, point.y]
    case let size as CGSize:
      return [size.width, size.height]
    case let rect as CGRect:
      // not `rect.width`, which is positive for the negative size of an additive animation
      return [rect.size.width, rect.size.height]
    case let number as NSNumber:
      return [CGFloat(number.doubleValue)]
    default:
      return nil
    }
  }
}
