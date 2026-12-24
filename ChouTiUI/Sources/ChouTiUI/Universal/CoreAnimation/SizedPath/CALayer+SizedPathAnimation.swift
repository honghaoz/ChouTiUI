//
//  CALayer+SizedPathAnimation.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

  /// Returns an animation of `path` that shows, at any time, the path for the size that the layer has on screen.
  ///
  /// Core Animation can't add path animations together, so the animation replaces the path. It's one of two:
  /// - A copy of the size's animation, from path to path, when there is only one and the points of the path move in
  ///   proportion to the size. It's exact on every frame.
  /// - Otherwise keyframes of the path for the size that all animations add up to, from where the resize begins, so that
  ///   the layer can be paused and scrubbed back.
  ///
  /// - Parameters:
  ///   - animations: The layer's animations that change its size, see `sizeAnimations(at:)`.
  ///   - now: The current time, in the layer's time space.
  ///   - otherAnimations: The layer's other animations of the path. They show over this one, since it begins first.
  ///   - sizedPath: Returns the path for a size.
  /// - Returns: The animation, or `nil` when the size isn't known ahead of time, animates for too long, or has too many
  ///   animations at once.
  func sizedPathAnimation(of animations: [CAAnimation], at now: TimeInterval, under otherAnimations: [CAAnimation] = [], sizedPath: (CGSize) -> CGPath) -> CAAnimation? {
    if otherAnimations.isEmpty, animations.count == 1, let animation = sizedPathCopy(of: animations[0], at: now, sizedPath: sizedPath) {
      return animation
    }

    // every new animation makes all keyframes again, which is slow when a gesture starts one on each of its events. the main
    // thread runs on every frame then, so live frames can keep up
    guard animations.count <= Constants.maximumAnimationCount else {
      return nil
    }

    // an animation that stays after its end can have begun long ago
    let runningAnimations = isPaused ? animations : animations.filter { !$0.isAtRest(at: now) }
    let resizeBegin = runningAnimations.reduce(now) { min($0, $1.beginTime(ifUncommitted: now)) }
    let end = animations.map { $0.lastChangeTime(ifUncommitted: now) }.max() ?? now
    // the time that has passed doesn't count towards the longest duration, unless the layer can be scrubbed back
    var begin = isPaused ? resizeBegin : max(resizeBegin, min(now, end - Constants.maximumKeyframesDuration))
    if let otherBeginTime = otherAnimations.map({ $0.beginTime(ifUncommitted: now) }).min() {
      begin = min(begin, otherBeginTime) - Constants.jumpDuration
    }
    if begin == 0 {
      // 0 would make it wait for the commit. a layer that is paused at 0 has animations that begin there
      begin = -Constants.jumpDuration
    }
    return sizedPathKeyframes(of: animations, at: now, from: begin, to: end, sizedPath: sizedPath)
  }

  // MARK: - Copy

  /// Returns a copy of a size animation that animates the path instead, from path to path.
  ///
  /// - Parameters:
  ///   - animation: The layer's only animation of the size.
  ///   - now: The current time, in the layer's time space. An uncommitted animation counts as beginning now.
  ///   - sizedPath: Returns the path for a size.
  /// - Returns: The copy, or `nil` if the animation can't be copied, its sizes aren't known ahead of time, or the points
  ///   of the path don't move in proportion to the size, such as when it goes below zero.
  private func sizedPathCopy(of animation: CAAnimation, at now: TimeInterval, sizedPath: (CGSize) -> CGPath) -> CAAnimation? {
    // the sizes that the animation has values for, and the ones that it reaches, such as when a spring goes past its end
    var sizes = [bounds.size]
    let copy = animation.sizedPathCopy(size: bounds.size) { size in
      sizes.append(size)
      // the layer shows a positive size, and a path can't be made for a negative one
      return size.isNegative ? CGMutablePath() : sizedPath(size)
    }
    guard let copy, !sizes.contains(where: \.isNegative) else {
      return nil
    }
    let begin = animation.beginTime(ifUncommitted: now)
    let cycleDuration = animation.speed > 0 ? animation.duration / TimeInterval(animation.speed) : 0
    for index in 0 ... Constants.rangeSampleCount {
      let time = begin + cycleDuration * TimeInterval(index) / TimeInterval(Constants.rangeSampleCount)
      // the copy would go through the paths of negative sizes, while the layer shows positive ones
      guard let size = animatedSize(at: time, animations: [animation], commitTime: now, allowsNegativeSize: false) else {
        return nil
      }
      sizes.append(size)
    }

    let minSize = sizes.reduce(bounds.size) { CGSize(width: min($0.width, $1.width), height: min($0.height, $1.height)) }
    let maxSize = sizes.reduce(bounds.size) { CGSize(width: max($0.width, $1.width), height: max($0.height, $1.height)) }
    return PathPoints.areProportional(from: minSize, to: maxSize, sizedPath: sizedPath) ? copy : nil
  }

  // MARK: - Keyframes

  /// Returns keyframes of the path for the size that all animations add up to.
  ///
  /// - Parameters:
  ///   - animations: The layer's animations that change its size, see `sizeAnimations(at:)`.
  ///   - now: The current time, in the layer's time space. The keyframes wait for the commit too when they begin now and
  ///     none of the animations is committed.
  ///   - begin: The time of the first keyframe, in the layer's time space.
  ///   - end: The time after which the size stays the same, in the layer's time space.
  ///   - sizedPath: Returns the path for a size.
  /// - Returns: The keyframes, or `nil` if they take too long, or one of the sizes isn't known ahead of time.
  private func sizedPathKeyframes(of animations: [CAAnimation], at now: TimeInterval, from begin: TimeInterval, to end: TimeInterval, sizedPath: (CGSize) -> CGPath) -> CAAnimation? {
    let duration = max(end - begin, Constants.frameDuration)
    // a frame more, since the duration can be the longest one with a rounding error
    guard duration <= Constants.maximumKeyframesDuration + Constants.frameDuration else {
      return nil
    }
    let samples = sampledPaths(from: begin, duration: duration, sizedPath: sizedPath) {
      animatedSize(at: $0, animations: animations, commitTime: now)
    }
    guard let samples else {
      return nil
    }

    var paths: [CGPath] = []
    var keyTimes: [NSNumber] = []
    var lastSample: PathSample?
    for sample in samples {
      let keyTime = NSNumber(value: (sample.time - begin) / duration)
      if let lastSample, !sample.points.hasSameSegments(as: lastSample.points) {
        // Core Animation can't go from one to the other, so it jumps
        paths.append(lastSample.path)
        keyTimes.append(keyTime)
      }
      paths.append(sample.path)
      keyTimes.append(keyTime)
      lastSample = sample
    }

    let animation = CAKeyframeAnimation(keyPath: "path")
    animation.values = paths
    animation.keyTimes = keyTimes
    if begin < now || !animations.allSatisfy(\.isUncommitted) {
      // otherwise they all wait for the commit, and so does this one
      animation.beginTime = begin
    }
    animation.duration = duration
    if animations.contains(where: { $0.speed == 0 || !$0.isRemovedOnCompletion }) {
      // the size can stay where an animation left it
      animation.isRemovedOnCompletion = false
      animation.fillMode = .forwards
    }
    return animation
  }

  /// The path at a time.
  private struct PathSample {

    let time: TimeInterval
    let size: CGSize
    let path: CGPath
    let points: PathPoints

    /// Initialize a path for a size.
    ///
    /// - Parameters:
    ///   - time: The time that the path shows at.
    ///   - size: The size at that time.
    ///   - sizedPath: Returns the path for a size.
    init(time: TimeInterval, size: CGSize, sizedPath: (CGSize) -> CGPath) {
      self.time = time
      self.size = size
      self.path = sizedPath(size)
      self.points = PathPoints(path)
    }
  }

  /// Returns the paths on every frame, and more of them where straight lines between the frames would be off, such as when
  /// the size jumps, or when the path gets other segments.
  ///
  /// - Parameters:
  ///   - begin: The time of the first path.
  ///   - duration: The time from the first path to the last.
  ///   - sizedPath: Returns the path for a size.
  ///   - size: Returns the size at a time.
  /// - Returns: The paths, or `nil` if one of the sizes isn't known.
  private func sampledPaths(from begin: TimeInterval, duration: TimeInterval, sizedPath: (CGSize) -> CGPath, size: (TimeInterval) -> CGSize?) -> [PathSample]? {
    var samples: [PathSample] = []

    /// Adds the paths after a sample up to another one.
    ///
    /// - Parameters:
    ///   - start: The last sample that was added.
    ///   - end: The sample to add, after the ones needed in between.
    /// - Returns: `false` if one of the sizes in between isn't known.
    func addSamples(from start: PathSample, to end: PathSample) -> Bool {
      if end.time - start.time > Constants.jumpDuration {
        let middleTime = (start.time + end.time) / 2
        guard let middleSize = size(middleTime) else {
          return false
        }
        let widthError = abs(middleSize.width - (start.size.width + end.size.width) / 2)
        let heightError = abs(middleSize.height - (start.size.height + end.size.height) / 2)
        if max(widthError, heightError) > Constants.sizeTolerance || !end.points.hasSameSegments(as: start.points) {
          let middle = PathSample(time: middleTime, size: middleSize, sizedPath: sizedPath)
          return addSamples(from: start, to: middle) && addSamples(from: middle, to: end)
        }
      }
      samples.append(end)
      return true
    }

    let frameCount = Int((duration / Constants.frameDuration).rounded(.up))
    for index in 0 ... frameCount {
      let time = begin + duration * TimeInterval(index) / TimeInterval(frameCount)
      guard let size = size(time) else {
        return nil
      }
      let sample = PathSample(time: time, size: size, sizedPath: sizedPath)
      guard let last = samples.last else {
        samples.append(sample)
        continue
      }
      guard addSamples(from: last, to: sample) else {
        return nil
      }
    }
    return samples
  }

  // MARK: - Constants

  private enum Constants {

    /// The number of parts that an animation is split into to find the smallest and the largest size.
    static let rangeSampleCount = 120

    /// The time between two keyframes. Core Animation draws straight lines between them.
    static let frameDuration: TimeInterval = 1 / 120

    /// The distance that the size can be from a straight line between two keyframes, too short to be seen.
    static let sizeTolerance: CGFloat = 0.1

    /// The time that a jump takes, too short to be seen.
    static let jumpDuration: TimeInterval = 1e-5

    /// The longest animation to make keyframes for.
    static let maximumKeyframesDuration: TimeInterval = 10

    /// The most animations of the size to make keyframes for.
    static let maximumAnimationCount = 8
  }
}

private extension CGSize {

  /// Whether the width or the height is below zero.
  var isNegative: Bool {
    width < 0 || height < 0
  }
}

private extension CAAnimation {

  /// Returns a copy of a size animation that animates the path for the size.
  ///
  /// - Parameters:
  ///   - size: The size of the layer.
  ///   - sizedPath: Returns the path for a size.
  /// - Returns: The copy, or `nil` if the animation can't be copied.
  func sizedPathCopy(size: CGSize, sizedPath: (CGSize) -> CGPath) -> CAAnimation? {
    if let group = self as? CAAnimationGroup {
      let animations = (group.animations ?? []).filter(\.animatesSize)
      guard animations.count == 1, let animation = animations[0].sizedPathCopy(size: size, sizedPath: sizedPath), let copy = group.copy() as? CAAnimationGroup else {
        return nil
      }
      copy.delegate = nil
      copy.animations = [animation]
      return copy
    }

    guard let animation = self as? CAPropertyAnimation else {
      return nil
    }
    if let animation = animation as? CABasicAnimation, animation.fromValue == nil || animation.toValue == nil {
      return nil
    }

    let copy: CAPropertyAnimation
    switch animation.keyPath {
    case "bounds":
      copy = animation.copy(keyPath: "path") { (value: CGRect, isOffset) in
        sizedPath(isOffset ? CGSize(width: size.width + value.size.width, height: size.height + value.size.height) : value.size)
      }
    case "bounds.size":
      copy = animation.copy(keyPath: "path") { (value: CGSize, isOffset) in
        sizedPath(isOffset ? CGSize(width: size.width + value.width, height: size.height + value.height) : value)
      }
    case "bounds.size.width":
      copy = animation.copy(keyPath: "path") { (value: CGFloat, isOffset) in
        sizedPath(CGSize(width: isOffset ? size.width + value : value, height: size.height))
      }
    case "bounds.size.height":
      copy = animation.copy(keyPath: "path") { (value: CGFloat, isOffset) in
        sizedPath(CGSize(width: size.width, height: isOffset ? size.height + value : value))
      }
    default:
      return nil
    }
    copy.isAdditive = false
    return copy
  }
}
