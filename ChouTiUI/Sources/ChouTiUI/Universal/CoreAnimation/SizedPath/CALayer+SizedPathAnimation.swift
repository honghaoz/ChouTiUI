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
  /// - Otherwise keyframes of the path for the size that all animations add up to.
  ///
  /// - Parameters:
  ///   - now: The current time, in the layer's time space.
  ///   - otherAnimations: The layer's other animations of the path. They show over this one, since it begins first.
  ///   - sizedPath: Returns the path for a size.
  /// - Returns: The animation, or `nil` when the size isn't known ahead of time or animates for too long.
  func sizedPathAnimation(at now: TimeInterval, under otherAnimations: [CAAnimation] = [], sizedPath: (CGSize) -> CGPath) -> CAAnimation? {
    let animations = sizeAnimations(at: now)
    if otherAnimations.isEmpty, animations.count == 1, let animation = sizedPathCopy(of: animations[0], at: now, sizedPath: sizedPath) {
      return animation
    }

    var begin: TimeInterval?
    if isPaused {
      // the layer can be scrubbed back to where the size begins to animate
      begin = animations.map { $0.beginTime(ifUncommitted: now) }.min().map { min($0, now) }
    }
    if let otherBeginTime = otherAnimations.map({ $0.beginTime(ifUncommitted: now) }).min() {
      begin = min(begin ?? now, otherBeginTime) - Constants.jumpDuration
    }
    return sizedPathKeyframes(of: animations, at: now, from: begin, sizedPath: sizedPath)
  }

  // MARK: - Copy

  private func sizedPathCopy(of animation: CAAnimation, at now: TimeInterval, sizedPath: (CGSize) -> CGPath) -> CAAnimation? {
    // the sizes that the animation has values for, and the ones that it reaches, such as when a spring goes past its end
    var sizes = [bounds.size]
    let copy = animation.sizedPathCopy(size: bounds.size) { size in
      sizes.append(size)
      return sizedPath(size)
    }
    guard let copy else {
      return nil
    }
    let begin = animation.beginTime(ifUncommitted: now)
    let cycleDuration = animation.speed > 0 ? animation.duration / TimeInterval(animation.speed) : 0
    for index in 0 ... Constants.rangeSampleCount {
      let time = begin + cycleDuration * TimeInterval(index) / TimeInterval(Constants.rangeSampleCount)
      guard let size = animatedSize(at: time, animations: [animation], commitTime: now) else {
        return nil
      }
      sizes.append(size)
    }

    let minSize = sizes.reduce(bounds.size) { CGSize(width: min($0.width, $1.width), height: min($0.height, $1.height)) }
    let maxSize = sizes.reduce(bounds.size) { CGSize(width: max($0.width, $1.width), height: max($0.height, $1.height)) }
    return PathPoints.areProportional(from: minSize, to: maxSize, sizedPath: sizedPath) ? copy : nil
  }

  // MARK: - Keyframes

  private func sizedPathKeyframes(of animations: [CAAnimation], at now: TimeInterval, from givenBegin: TimeInterval?, sizedPath: (CGSize) -> CGPath) -> CAAnimation? {
    let begin = givenBegin ?? now
    let lastChangeTime = animations.compactMap { $0.lastChangeTime(ifUncommitted: now) }.max() ?? now
    let duration = max(lastChangeTime - begin, Constants.frameDuration)
    guard duration <= Constants.maximumKeyframesDuration else {
      return nil
    }
    let sizes = sampledSizes(from: begin, duration: duration) { animatedSize(at: $0, animations: animations, commitTime: now) }
    guard let sizes else {
      return nil
    }

    var paths: [CGPath] = []
    var keyTimes: [NSNumber] = []
    var lastPoints: PathPoints?
    for (time, size) in sizes {
      let path = sizedPath(size)
      let points = PathPoints(path)
      if let lastPath = paths.last, let lastPoints, !points.hasSameSegments(as: lastPoints) {
        // Core Animation can't go from one to the other, so it jumps
        paths.append(lastPath)
        keyTimes.append(NSNumber(value: (time - begin) / duration))
      }
      paths.append(path)
      keyTimes.append(NSNumber(value: (time - begin) / duration))
      lastPoints = points
    }

    let animation = CAKeyframeAnimation(keyPath: "path")
    animation.values = paths
    animation.keyTimes = keyTimes
    if givenBegin != nil || !animations.allSatisfy(\.isUncommitted) {
      // otherwise they all begin at the commit, and so does this one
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

  /// Returns the sizes on every frame, and more of them where straight lines between the frames would be off, such as when
  /// the size jumps.
  ///
  /// - Parameters:
  ///   - begin: The time of the first size.
  ///   - duration: The time from the first size to the last.
  ///   - size: Returns the size at a time.
  /// - Returns: The sizes, or `nil` if one of them isn't known.
  private func sampledSizes(from begin: TimeInterval, duration: TimeInterval, size: (TimeInterval) -> CGSize?) -> [(time: TimeInterval, size: CGSize)]? {
    typealias Sample = (time: TimeInterval, size: CGSize)
    var samples: [Sample] = []

    /// Adds the sizes after a sample up to another one.
    func addSamples(from start: Sample, to end: Sample) -> Bool {
      if end.time - start.time > Constants.jumpDuration {
        let middleTime = (start.time + end.time) / 2
        guard let middleSize = size(middleTime) else {
          return false
        }
        let widthError = abs(middleSize.width - (start.size.width + end.size.width) / 2)
        let heightError = abs(middleSize.height - (start.size.height + end.size.height) / 2)
        if max(widthError, heightError) > Constants.sizeTolerance {
          let middle = (time: middleTime, size: middleSize)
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
      guard let last = samples.last else {
        samples.append((time, size))
        continue
      }
      guard addSamples(from: last, to: (time, size)) else {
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
