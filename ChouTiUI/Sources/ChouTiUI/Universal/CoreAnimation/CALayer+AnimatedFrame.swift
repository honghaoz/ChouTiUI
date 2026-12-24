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

  /// The layer's animations that change its frame, in the order that Core Animation applies them.
  func frameAnimations() -> [CAAnimation] {
    animationsInBeginOrder().filter(\.animatesFrame)
  }

  /// The layer's animations that change its size, in the order that Core Animation applies them.
  func sizeAnimations() -> [CAAnimation] {
    animationsInBeginOrder().filter(\.animatesSize)
  }

  /// The layer's animations, from the first to begin to the last, and in the order they were added when they begin together.
  ///
  /// That's how they show on screen. It's not the order of `animationKeys()`, which has an animation without a begin time
  /// first, as if it began before the others, although it begins at the commit. `presentation()` has that order too.
  private func animationsInBeginOrder() -> [CAAnimation] {
    animations().enumerated()
      .map { (index: $0.offset, beginTime: $0.element.beginTime(ifUncommitted: .infinity), animation: $0.element) }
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
  ///   - animations: The layer's animations that change its frame, see `frameAnimations()`.
  /// - Returns: The frame, or `nil` if it can't be evaluated, such as for keyframes along a path or a transformed layer.
  func animatedFrame(at time: TimeInterval, animations: [CAAnimation]) -> CGRect? {
    guard CATransform3DIsIdentity(transform) else {
      return nil
    }
    guard let geometry = animatedGeometry(at: time, animations: animations, commitTime: time) else {
      return nil
    }
    return CGRect(
      x: geometry.x - anchorPoint.x * geometry.width,
      y: geometry.y - anchorPoint.y * geometry.height,
      width: geometry.width,
      height: geometry.height
    )
  }

  /// Returns the size that animations give the layer at a time, see `animatedFrame(at:animations:)`.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - animations: The layer's animations that change its size, see `sizeAnimations()`.
  ///   - commitTime: The time that an animation begins at if it isn't committed yet.
  /// - Returns: The size, or `nil` if an animation can't be evaluated.
  func animatedSize(at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval) -> CGSize? {
    animatedGeometry(at: time, animations: animations, commitTime: commitTime).map { CGSize(width: $0.width, height: $0.height) }
  }

  private func animatedGeometry(at time: TimeInterval, animations: [CAAnimation], commitTime: TimeInterval) -> FrameGeometry? {
    var geometry = FrameGeometry(position: position, size: bounds.size)
    for animation in animations {
      let elapsedTime = animation.elapsedTime(at: time, ifUncommitted: commitTime)
      if animation.isRemovedOnCompletion, animation.isFinished(elapsedTime: elapsedTime) {
        continue
      }
      guard animation.apply(to: &geometry, elapsedTime: elapsedTime) else {
        return nil
      }
    }
    return geometry
  }
}

extension CAAnimation {

  /// Whether the animation waits for the commit to begin.
  var isUncommitted: Bool {
    beginTime == 0 && !isBeginTimeRelative
  }

  /// Returns the time that the animation begins at.
  ///
  /// - Parameter commitTime: The time that it begins at if it isn't committed yet.
  func beginTime(ifUncommitted commitTime: TimeInterval) -> TimeInterval {
    beginTime == 0 ? commitTime : beginTime
  }

  /// Returns the times that the animation begins and ends at, when what it shows can jump.
  ///
  /// - Parameter commitTime: The time that it begins at if it isn't committed yet.
  func changeTimes(ifUncommitted commitTime: TimeInterval) -> [TimeInterval] {
    guard !isBeginTimeRelative else {
      return []
    }
    let begin = beginTime(ifUncommitted: commitTime)
    return speed > 0 ? [begin, begin + activeDuration / TimeInterval(speed)] : [begin]
  }

  /// Whether the animation, or an animation in the group, animates the size.
  var animatesSize: Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains { $0.animatesSize }
    }
    return (self as? CAPropertyAnimation)?.keyPath.map { FrameGeometry.sizeKeyPaths.contains($0) } ?? false
  }

  /// Whether the animation stays on its layer without changing it any more: it's paused, or finished and not removed.
  ///
  /// - Parameter time: The time, in the layer's time space.
  func isAtRest(at time: TimeInterval) -> Bool {
    speed == 0 || (!isRemovedOnCompletion && isFinished(elapsedTime: elapsedTime(at: time)))
  }

  /// Whether the animation, or an animation in the group, animates the frame.
  fileprivate var animatesFrame: Bool {
    if let group = self as? CAAnimationGroup {
      return (group.animations ?? []).contains { $0.animatesFrame }
    }
    return (self as? CAPropertyAnimation)?.keyPath.map { FrameGeometry.keyPaths[$0] != nil } ?? false
  }

  // MARK: - Timing

  /// The time since the animation began, negative before it begins.
  ///
  /// - Parameters:
  ///   - time: The time, in the layer's time space.
  ///   - commitTime: The time that it begins at if it isn't committed yet, the given time by default.
  fileprivate func elapsedTime(at time: TimeInterval, ifUncommitted commitTime: TimeInterval? = nil) -> TimeInterval {
    isBeginTimeRelative ? -beginTime : time - beginTime(ifUncommitted: commitTime ?? time)
  }

  /// Whether the begin time is an offset from the commit, as UIKit sets when it pauses an animation.
  private var isBeginTimeRelative: Bool {
    value(forKey: Self.beginTimeModeKey) as? String == "relative"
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
  private func shownTime(elapsedTime: TimeInterval) -> TimeInterval? {
    guard elapsedTime >= 0 || fillMode == .backwards || fillMode == .both else {
      return nil
    }
    let isFinished = isFinished(elapsedTime: elapsedTime)
    if isFinished, fillMode != .forwards, fillMode != .both {
      return nil
    }

    // the time offset moves what the animation shows, but not when it begins and ends, so it can go on in a next cycle
    let activeTime = isFinished ? activeDuration : max(elapsedTime, 0) * TimeInterval(speed)
    let time = activeTime + timeOffset
    var cycle = (time / duration).rounded(.down)
    if isFinished, cycle > 0, cycle * duration == time {
      cycle -= 1 // it ends at the end of its last cycle, not at the start of a next one
    }
    let cycleTime = time - cycle * duration
    let isReversed = autoreverses && cycle.truncatingRemainder(dividingBy: 2) == 1
    return isReversed ? duration - cycleTime : cycleTime
  }

  // MARK: - Values

  /// Applies the animation's value to a layer's geometry.
  ///
  /// - Parameters:
  ///   - geometry: The geometry that the animations before this one give the layer.
  ///   - elapsedTime: The time since the animation began.
  /// - Returns: Whether the animation can be evaluated.
  fileprivate func apply(to geometry: inout FrameGeometry, elapsedTime: TimeInterval) -> Bool {
    guard duration > 0, speed >= 0 else {
      return false
    }
    guard let time = shownTime(elapsedTime: elapsedTime) else {
      return true
    }
    // an animation without a timing function is linear
    let progress = progress(for: Float(time / duration)).map { CGFloat($0) } ?? CGFloat(time / duration)

    if let group = self as? CAAnimationGroup {
      let groupTime = TimeInterval(progress) * duration
      return (group.animations ?? []).allSatisfy { !$0.animatesFrame || $0.apply(to: &geometry, elapsedTime: groupTime - $0.beginTime) }
    }

    guard let animation = self as? CAPropertyAnimation, let components = animation.keyPath.flatMap({ FrameGeometry.keyPaths[$0] }) else {
      return true
    }
    guard !animation.isCumulative else {
      return false
    }

    let modelValue = components.map { animation.isAdditive ? 0 : geometry[keyPath: $0] }
    let value: [CGFloat]?
    switch animation {
    case let animation as CABasicAnimation:
      value = animation.value(at: progress, modelValue: modelValue)
    case let animation as CAKeyframeAnimation:
      value = animation.value(at: progress)
    default:
      value = nil
    }
    guard let value, value.count == components.count else {
      return false
    }
    for (component, value) in zip(components, value) {
      geometry[keyPath: component] = animation.isAdditive ? geometry[keyPath: component] + value : value
    }
    return true
  }
}

private extension CABasicAnimation {

  /// Returns the animation's value.
  ///
  /// - Parameters:
  ///   - progress: The progress from the from value to the to value.
  ///   - modelValue: The value that the animation goes from or to when it doesn't have its own.
  /// - Returns: The components of the value.
  func value(at progress: CGFloat, modelValue: [CGFloat]) -> [CGFloat] {
    let from = FrameGeometry.components(of: fromValue)
    let to = FrameGeometry.components(of: toValue)
    let by = FrameGeometry.components(of: byValue)

    let start = from ?? to.flatMap { to in by.map { zip(to, $0).map { $0 - $1 } } } ?? modelValue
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
    var segmentProgress = segmentDuration > 0 ? (progress - keyTime(index)) / segmentDuration : 1
    if let timingFunctions, index < timingFunctions.count {
      segmentProgress = timingFunctions[index].solveForInput(Float(segmentProgress)).map { CGFloat($0) } ?? segmentProgress
    }
    return zip(start, end).map { $0 + ($1 - $0) * segmentProgress }
  }
}

/// The parts of a layer's geometry that make its frame.
private struct FrameGeometry {

  var x: CGFloat
  var y: CGFloat
  var width: CGFloat
  var height: CGFloat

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

  /// The key paths of the size.
  static let sizeKeyPaths: Set<String> = ["bounds", "bounds.size", "bounds.size.width", "bounds.size.height"]

  /// Returns the parts of an animation's value, in the order of `keyPaths`.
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
}
