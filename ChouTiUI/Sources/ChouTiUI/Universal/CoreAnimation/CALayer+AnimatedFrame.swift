//
//  CALayer+AnimatedFrame.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/1/25.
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

extension CALayer {

  /// Returns the layer's animations that change its frame, in the order that Core Animation applies them.
  ///
  /// - Parameter now: The current time, in the layer's time space.
  /// - Returns: The animations.
  func frameAnimations(at now: TimeInterval) -> [CAAnimation] {
    animationsInBeginOrder(at: now).filter { $0.animates(FrameGeometry.frameKeyPaths) }
  }

  /// Returns the layer's animations that change its size, in the order that Core Animation applies them.
  ///
  /// - Parameter now: The current time, in the layer's time space.
  /// - Returns: The animations.
  func sizeAnimations(at now: TimeInterval) -> [CAAnimation] {
    animationsInBeginOrder(at: now).filter { $0.animates(FrameGeometry.sizeKeyPaths) }
  }

  /// The current time, in the layer's time space.
  var currentTime: TimeInterval {
    convertTime(CACurrentMediaTime(), from: nil)
  }

  /// Whether the layer's time stands still, because it or a layer that it's in is paused.
  var isPaused: Bool {
    let now = CACurrentMediaTime()
    return convertTime(now, from: nil) == convertTime(now + 1, from: nil)
  }

  /// Whether the layer has a transform, or gets one from an animation. Its frame isn't at its size then.
  var isTransformed: Bool {
    !CATransform3DIsIdentity(transform) || animations().contains(where: \.animatesTransform)
  }

  /// Returns the layer's animations, from the first to begin to the last, and in the order they were added when they begin together.
  ///
  /// That's how they show on screen. It's not the order of `animationKeys()`, which has an animation without a begin time
  /// first, as if it began before the others, although it begins at the commit. `presentation()` has that order too.
  ///
  /// - Parameter now: The current time, in the layer's time space.
  /// - Returns: The animations.
  private func animationsInBeginOrder(at now: TimeInterval) -> [CAAnimation] {
    animations().enumerated()
      .map { (index: $0.offset, beginTime: $0.element.beginTime(ifUncommitted: now), animation: $0.element) }
      .sorted { ($0.beginTime, $0.index) < ($1.beginTime, $1.index) }
      .map(\.animation)
  }

  /// Returns the frame that animations give the layer at a time, the way Core Animation shows it.
  ///
  /// Unlike the presentation layer, which only has the current frame, this can tell the frame ahead of time. The layer
  /// doesn't need to be in a window.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - animations: The layer's animations that change its frame, see `frameAnimations(at:)`.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet. If `nil`, it's `time`.
  /// - Returns: The frame, or `nil` if it can't be evaluated, such as for keyframes along a path or a transformed layer.
  func animatedFrame(at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval? = nil) -> CGRect? {
    guard !isTransformed else {
      return nil
    }
    guard let geometry = animatedGeometry(FrameGeometry.frameKeyPaths, at: time, animations: animations, commitTime: commitTime ?? time) else {
      return nil
    }
    return CGRect(
      x: geometry.x - anchorPoint.x * geometry.width,
      y: geometry.y - anchorPoint.y * geometry.height,
      width: geometry.width,
      height: geometry.height
    )
  }

  /// Returns the size that animations give the layer at a time, see `animatedFrame(at:animations:commitTime:)`.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - animations: The layer's animations that change its size, see `sizeAnimations(at:)`.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet.
  ///   - allowsNegativeSize: Whether an animation can give a negative size, which Core Animation shows as a positive one.
  /// - Returns: The size, or `nil` if an animation can't be evaluated, or gives a negative size that isn't allowed.
  func animatedSize(at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval, allowsNegativeSize: Bool = true) -> CGSize? {
    let geometry = animatedGeometry(FrameGeometry.sizeKeyPaths, at: time, animations: animations, commitTime: commitTime)
    guard let geometry, allowsNegativeSize || !geometry.hadNegativeSize else {
      return nil
    }
    return CGSize(width: geometry.width, height: geometry.height)
  }

  /// Returns the geometry that animations give the layer at a time.
  ///
  /// - Parameters:
  ///   - keyPaths: The key paths to evaluate. The other parts of the geometry keep the layer's own values.
  ///   - time: The time, in the layer's time space.
  ///   - animations: The layer's animations, in the order that Core Animation applies them.
  ///   - commitTime: The time of the commit for the animations that aren't committed yet.
  /// - Returns: The geometry, or `nil` if an animation can't be evaluated.
  private func animatedGeometry(_ keyPaths: Set<String>, at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval) -> FrameGeometry? {
    let modelGeometry = FrameGeometry(position: position, size: bounds.size)
    var geometry = modelGeometry
    for animation in animations {
      let elapsedTime = animation.elapsedTime(at: time, ifUncommitted: commitTime)
      if animation.isRemovedOnCompletion, animation.isFinished(elapsedTime: elapsedTime) {
        continue
      }
      guard animation.apply(keyPaths, to: &geometry, modelGeometry: modelGeometry, elapsedTime: elapsedTime) else {
        return nil
      }
    }
    return geometry
  }
}

extension CAAnimation {

  /// Whether the animation begins at the commit or at an offset from it, which Core Animation then turns into a time.
  var isUncommitted: Bool {
    let mode = value(forKey: Self.beginTimeModeKey) as? String
    // UIKit sets an offset for an animation with a delay. on a layer that is paused at 0, the commit is at 0 too
    return mode == "relative" || (beginTime == 0 && mode != "absolute")
  }

  /// Returns the time that the animation begins at.
  ///
  /// - Parameter commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The time, in the layer's time space.
  func beginTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    isUncommitted ? commitTime + beginTime : beginTime
  }

  /// Returns the time after which the animation shows the same: its end, or its begin when it's paused.
  ///
  /// - Parameter commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The time, in the layer's time space.
  func lastChangeTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    let begin = beginTime(ifUncommitted: commitTime)
    return speed > 0 ? begin + activeDuration / TimeInterval(speed) : begin
  }

  /// Returns whether the animation, or an animation in the group, animates one of the key paths.
  ///
  /// - Parameter keyPaths: The key paths.
  /// - Returns: `true` if it animates at least one of them.
  func animates(_ keyPaths: Set<String>) -> Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains { $0.animates(keyPaths) }
    }
    return (self as? CAPropertyAnimation)?.keyPath.map { keyPaths.contains($0) } ?? false
  }

  /// Whether the animation, or an animation in the group, animates the size.
  var animatesSize: Bool {
    animates(FrameGeometry.sizeKeyPaths)
  }

  /// Whether the animation, or an animation in the group, animates the transform.
  fileprivate var animatesTransform: Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains(where: \.animatesTransform)
    }
    return (self as? CAPropertyAnimation)?.keyPath?.split(separator: ".").first == "transform"
  }

  /// Returns whether the animation stays on its layer without changing it any more: it's paused, or finished and not removed.
  ///
  /// - Parameter time: The time, in the layer's time space.
  /// - Returns: `true` if it doesn't change the layer from this time on.
  func isAtRest(at time: TimeInterval) -> Bool {
    let elapsedTime = elapsedTime(at: time)
    if speed == 0 {
      // a paused animation shows once it begins
      return elapsedTime >= 0
    }
    return !isRemovedOnCompletion && isFinished(elapsedTime: elapsedTime)
  }

  // MARK: - Timing

  /// Returns the time since the animation began.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - commitTime: The time of the commit if it isn't committed yet, the given time by default.
  /// - Returns: The time, negative before the animation begins.
  fileprivate func elapsedTime(at time: TimeInterval, ifUncommitted commitTime: TimeInterval? = nil) -> TimeInterval {
    time - beginTime(ifUncommitted: commitTime ?? time)
  }

  private static let beginTimeModeKey = String("emiTnigeb".reversed() + "Mode") // beginTimeMode

  /// The time that the animation runs for with its repeats, in its own timeline.
  private var activeDuration: TimeInterval {
    if repeatDuration > 0 {
      return repeatDuration
    }
    return duration * (repeatCount > 0 ? TimeInterval(repeatCount) : 1) * (autoreverses ? 2 : 1)
  }

  /// Whether the animation has ended.
  ///
  /// - Parameter elapsedTime: The time since the animation began.
  /// - Returns: Whether it has ended, `false` when nothing tells when it ends.
  fileprivate func isFinished(elapsedTime: TimeInterval) -> Bool {
    guard duration > 0, speed > 0 else {
      return false
    }
    // the elapsed time at the end can round to less than the duration
    return elapsedTime >= activeDuration / TimeInterval(speed) - Constants.timeTolerance
  }

  /// The time in the animation's duration that it shows, with its repeats.
  ///
  /// - Parameter elapsedTime: The time since the animation began.
  /// - Returns: The time, or `nil` when the animation doesn't change its layer, before it begins or after it ends.
  fileprivate func shownTime(elapsedTime: TimeInterval) -> TimeInterval? {
    guard elapsedTime >= 0 || fillMode == .backwards || fillMode == .both else {
      return nil
    }
    let isFinished = isFinished(elapsedTime: elapsedTime)
    if isFinished, fillMode != .forwards, fillMode != .both {
      return nil
    }

    // the time offset moves what the animation shows, but not when it begins and ends, so it can go on in a next cycle
    //
    // a finished animation stays right before its end, not at the start of a next cycle
    let activeTime = isFinished ? activeDuration - Constants.endOffset : max(elapsedTime, 0) * TimeInterval(speed)
    let time = activeTime + timeOffset
    guard duration.isFinite else {
      return time // an animation that holds a layer in place
    }
    let cycle = (time / duration).rounded(.down)
    let cycleTime = time - cycle * duration
    let isReversed = autoreverses && abs(cycle.truncatingRemainder(dividingBy: 2)) == 1
    return isReversed ? duration - cycleTime : cycleTime
  }

  // MARK: - Values

  /// Applies the animation's value to a layer's geometry.
  ///
  /// - Parameters:
  ///   - keyPaths: The key paths to apply.
  ///   - geometry: The geometry that the animations before this one give the layer.
  ///   - modelGeometry: The layer's geometry without animations.
  ///   - elapsedTime: The time since the animation began.
  /// - Returns: Whether the animation can be evaluated.
  fileprivate func apply(_ keyPaths: Set<String>, to geometry: inout FrameGeometry, modelGeometry: FrameGeometry, elapsedTime: TimeInterval) -> Bool {
    guard duration > 0, speed >= 0 else {
      return false
    }
    guard let time = shownTime(elapsedTime: elapsedTime) else {
      return true
    }
    // `nil` without a timing function, which is linear
    let progress = progress(for: Float(time / duration))

    if let group = self as? CAAnimationGroup {
      // the animations that end with the group still show at its end
      let groupTime = min(progress.map { TimeInterval($0) * duration } ?? time, duration - 2 * Constants.timeTolerance)
      return (group.animations ?? []).allSatisfy {
        !$0.animates(keyPaths) || $0.apply(keyPaths, to: &geometry, modelGeometry: modelGeometry, elapsedTime: groupTime - $0.beginTime)
      }
    }

    guard let animation = self as? CAPropertyAnimation, let components = animation.keyPath.flatMap({ FrameGeometry.keyPaths[$0] }) else {
      return true
    }
    guard !animation.isCumulative else {
      return false
    }

    let valueProgress = CGFloat(progress ?? Float(time / duration))
    let value: [CGFloat]?
    switch animation {
    case let animation as CABasicAnimation:
      value = animation.value(
        at: valueProgress,
        currentValue: components.map { geometry[keyPath: $0] },
        modelValue: components.map { modelGeometry[keyPath: $0] }
      )
    case let animation as CAKeyframeAnimation:
      value = animation.value(at: valueProgress)
    default:
      value = nil
    }
    guard let value, value.count == components.count else {
      return false
    }
    for (component, value) in zip(components, value) {
      geometry[keyPath: component] = animation.isAdditive ? geometry[keyPath: component] + value : value
    }
    // Core Animation turns a negative size positive
    geometry.hadNegativeSize = geometry.hadNegativeSize || geometry.width < 0 || geometry.height < 0
    geometry.width = abs(geometry.width)
    geometry.height = abs(geometry.height)
    return true
  }
}

extension CABasicAnimation {

  /// Returns how far the animation is from its from value to its to value.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The progress, or `nil` when the animation doesn't change its layer, such as after it ends.
  func progress(at time: TimeInterval, commitTime: TimeInterval) -> CGFloat? {
    let elapsedTime = elapsedTime(at: time, ifUncommitted: commitTime)
    guard duration > 0, !(isRemovedOnCompletion && isFinished(elapsedTime: elapsedTime)), let time = shownTime(elapsedTime: elapsedTime) else {
      return nil
    }
    return CGFloat(progress(for: Float(time / duration)) ?? Float(time / duration))
  }
}

private extension CABasicAnimation {

  /// Returns the animation's value.
  ///
  /// - Parameters:
  ///   - progress: The progress from the from value to the to value.
  ///   - currentValue: The value that the animations before this one give, which it goes from without a from value.
  ///   - modelValue: The layer's own value, which it goes to without a to value.
  /// - Returns: The components of the value.
  func value(at progress: CGFloat, currentValue: [CGFloat], modelValue: [CGFloat]) -> [CGFloat] {
    let from = FrameGeometry.components(of: fromValue)
    let to = FrameGeometry.components(of: toValue)
    let by = FrameGeometry.components(of: byValue)

    let start = from ?? to.flatMap { to in by.map { zip(to, $0).map { $0 - $1 } } } ?? currentValue
    let end = to ?? by.map { zip(start, $0).map { $0 + $1 } } ?? modelValue
    return zip(start, end).map { $0 + ($1 - $0) * progress }
  }
}

private extension CAKeyframeAnimation {

  /// Returns the animation's value.
  ///
  /// - Parameter progress: The progress through the key times.
  /// - Returns: The components of the value, or `nil` for keyframes along a path or a curve.
  func value(at progress: CGFloat) -> [CGFloat]? {
    guard path == nil, calculationMode == .linear || calculationMode == .discrete else {
      return nil
    }
    guard let values, values.count > 1 else {
      return nil
    }

    // a discrete value has a duration, so its key times have one more, the end of the last value
    let isDiscrete = calculationMode == .discrete
    let segmentCount = isDiscrete ? values.count : values.count - 1
    guard keyTimes == nil || keyTimes?.count == segmentCount + 1 else {
      return nil
    }
    /// Returns when a keyframe shows.
    ///
    /// - Parameter index: The index of the keyframe.
    /// - Returns: The time, from 0 to 1. Without key times, the keyframes are evenly spread.
    func keyTime(_ index: Int) -> CGFloat {
      keyTimes.map { CGFloat($0[index].doubleValue) } ?? CGFloat(index) / CGFloat(segmentCount)
    }

    // a timing function can go past the ends, where the first or the last value shows
    let progress = progress.clamped(to: 0 ... 1)
    let index = (0 ..< segmentCount).last { keyTime($0) <= progress } ?? 0
    guard let start = FrameGeometry.components(of: values[index]) else {
      return nil
    }
    guard !isDiscrete else {
      return start
    }
    guard let end = FrameGeometry.components(of: values[index + 1]), end.count == start.count else {
      return nil
    }

    let segmentDuration = keyTime(index + 1) - keyTime(index)
    var segmentProgress = segmentDuration > 0 ? ((progress - keyTime(index)) / segmentDuration).clamped(to: 0 ... 1) : 1
    if let timingFunctions, index < timingFunctions.count {
      segmentProgress = timingFunctions[index].solveForInput(Float(segmentProgress)).map { CGFloat($0) } ?? segmentProgress
    }
    return zip(start, end).map { $0 + ($1 - $0) * segmentProgress }
  }
}

/// The parts of a layer's geometry that make its frame.
private struct FrameGeometry {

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

// MARK: - Constants

private enum Constants {

  /// The error of a time that is worked out from other times, too short to be seen.
  static let timeTolerance: TimeInterval = 1e-6

  /// The time from what a finished animation shows to its end.
  static let endOffset: TimeInterval = 1e-9
}
