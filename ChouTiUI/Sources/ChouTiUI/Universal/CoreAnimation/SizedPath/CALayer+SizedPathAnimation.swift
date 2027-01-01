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

@_spi(Private) import ComposeUI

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
  ///   - sizeAnimations: The layer's animations that change its size, see `sizeAnimations()`.
  ///   - now: The current time, in the layer's time space.
  ///   - morph: The change to the path from another one, if it's on its way.
  ///   - sizedPath: Returns the path for a size.
  /// - Returns: The animation, or `nil` when the size isn't known ahead of time, animates for too long, or has too many
  ///   animations at once, or when the two paths of the morph have different segments for one of the sizes.
  func sizedPathAnimation(of sizeAnimations: [CAAnimation], at now: TimeInterval, morph: SizedPathMorph? = nil, sizedPath: (CGSize) -> CGPath) -> CAAnimation? {
    if morph == nil, sizeAnimations.count == 1, let animation = sizedPathCopy(of: sizeAnimations[0], at: now, sizedPath: sizedPath) {
      return animation
    }

    // every new animation makes all keyframes again, which is slow when a gesture starts one on each of its events. the main
    // thread runs on every frame then, so live frames can keep up
    guard sizeAnimations.count <= Constants.maximumAnimationCount else {
      return nil
    }

    let animations = sizeAnimations + (morph.map { [$0.progressAnimation] } ?? [])
    // an animation that stays after its end can have begun long ago
    let runningAnimations = isPaused ? animations : animations.filter { !$0.isAtRest(at: now) }
    let firstBegin = runningAnimations.reduce(now) { min($0, $1.beginTime(ifUncommitted: now)) }
    let end = animations.map { $0.lastChangeTime(ifUncommitted: now) }.max() ?? now
    // the time that has passed doesn't count towards the longest duration, unless the layer can be scrubbed back
    var begin = isPaused ? firstBegin : max(firstBegin, min(now, end - Constants.maximumKeyframesDuration))
    if begin == 0 {
      // 0 would make it wait for the commit. a layer that is paused at 0 has animations that begin there
      begin = -Constants.jumpDuration
    }

    let duration = max(end - begin, Constants.frameDuration)
    // a frame more, since the duration can be the longest one with a rounding error
    guard duration <= Constants.maximumKeyframesDuration + Constants.frameDuration else {
      return nil
    }
    let sizes = animatedSizes(animations: sizeAnimations, commitTime: now)
    let samples = sampledPaths(
      from: begin,
      duration: duration,
      state: { time in
        sizes(time).map { size in
          PathState(size: size.magnitude, progress: morph?.progress(at: time) ?? 1)
        }
      },
      path: { state in
        morph.map { $0.path(for: state.size, progress: state.progress) } ?? sizedPath(state.size)
      }
    )
    return samples.map { keyframes(of: $0, duration: duration, replacing: animations, at: now) }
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
    let cycleDuration = animation.speed == 0 ? 0 : animation.duration / TimeInterval(abs(animation.speed))
    let animatedSizes = animatedSizes(animations: [animation], commitTime: now)
    for index in 0 ... Constants.rangeSampleCount {
      let time = begin + cycleDuration * TimeInterval(index) / TimeInterval(Constants.rangeSampleCount)
      // the copy would go through the paths of negative sizes, while the layer shows positive ones
      guard let size = animatedSizes(time), !size.isNegative else {
        return nil
      }
      sizes.append(size)
    }

    let minSize = sizes.reduce(bounds.size) { CGSize(width: min($0.width, $1.width), height: min($0.height, $1.height)) }
    let maxSize = sizes.reduce(bounds.size) { CGSize(width: max($0.width, $1.width), height: max($0.height, $1.height)) }
    return SizedPathPoints.areProportional(from: minSize, to: maxSize, sizedPath: sizedPath) ? copy : nil
  }

  // MARK: - Keyframes

  /// Returns keyframes of the path.
  ///
  /// - Parameters:
  ///   - samples: The paths.
  ///   - duration: The time from the first path to the last.
  ///   - animations: The animations that the keyframes are for.
  ///   - now: The current time, in the layer's time space. The keyframes wait for the commit too when they begin now and
  ///     none of the animations is committed.
  /// - Returns: The keyframes.
  private func keyframes(of samples: [PathSample], duration: TimeInterval, replacing animations: [CAAnimation], at now: TimeInterval) -> CAAnimation {
    let begin = samples[0].time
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

  /// What the path depends on.
  private struct PathState {

    let size: CGSize

    /// How far the change from another path is.
    let progress: CGFloat

    /// Returns whether the state is on a straight line between two other states.
    ///
    /// - Parameters:
    ///   - start: The state before.
    ///   - end: The state after.
    ///   - fraction: How far it is from the state before to the one after, from 0 to 1.
    /// - Returns: Whether it is, or too close to it for the distance to be seen.
    func isOnLine(from start: PathState, to end: PathState, at fraction: CGFloat) -> Bool {
      func distance(_ value: CGFloat, _ start: CGFloat, _ end: CGFloat) -> CGFloat {
        abs(value - start - (end - start) * fraction)
      }
      return distance(size.width, start.size.width, end.size.width) <= Constants.sizeTolerance
        && distance(size.height, start.size.height, end.size.height) <= Constants.sizeTolerance
        && distance(progress, start.progress, end.progress) * max(size.width, size.height) <= Constants.sizeTolerance
    }
  }

  /// The path at a time.
  private struct PathSample {

    let time: TimeInterval
    let state: PathState
    let path: CGPath
    let points: PathPoints

    /// Initialize a sample.
    ///
    /// - Parameters:
    ///   - time: The time.
    ///   - state: The state at the time.
    ///   - path: Returns the path for a state. If there is none, there is no sample.
    init?(time: TimeInterval, state: PathState, path: (PathState) -> CGPath?) {
      guard let path = path(state) else {
        return nil
      }
      self.time = time
      self.state = state
      self.path = path
      self.points = PathPoints(path)
    }
  }

  /// Returns the paths on the frames where the path bends, and more of them where it jumps in between two frames.
  ///
  /// The size is checked on every frame, which is cheap. A path is only made where a straight line from one path to another
  /// would be off on a frame in between, so there are never many more paths than frames.
  ///
  /// - Parameters:
  ///   - begin: The time of the first path.
  ///   - duration: The time from the first path to the last.
  ///   - state: Returns what the path depends on at a time.
  ///   - path: Returns the path for a state.
  /// - Returns: The paths, or `nil` if one of the states or the paths isn't known.
  private func sampledPaths(from begin: TimeInterval, duration: TimeInterval, state: (TimeInterval) -> PathState?, path: (PathState) -> CGPath?) -> [PathSample]? {
    let frameCount = Int((duration / Constants.frameDuration).rounded(.up))
    var frames: [(time: TimeInterval, state: PathState)] = []
    for index in 0 ... frameCount {
      let time = begin + duration * TimeInterval(index) / TimeInterval(frameCount)
      guard let state = state(time) else {
        return nil
      }
      frames.append((time, state))
    }

    func sample(at index: Int) -> PathSample? {
      PathSample(time: frames[index].time, state: frames[index].state, path: path)
    }

    guard let first = sample(at: 0) else {
      return nil
    }
    var samples = [first]

    /// Adds the paths after a sample up to another one, on frames that aren't next to each other.
    ///
    /// - Parameters:
    ///   - start: The last sample that was added, and its frame.
    ///   - end: The sample to add, after the ones needed in between, and its frame.
    /// - Returns: `false` if one of the paths in between isn't known.
    func addSamples(from start: (frame: Int, sample: PathSample), to end: (frame: Int, sample: PathSample)) -> Bool {
      guard end.frame - start.frame > 1 else {
        return addSamples(from: start.sample, to: end.sample)
      }
      let middleFrame = (start.frame + end.frame) / 2
      guard let middleSample = sample(at: middleFrame) else {
        return false
      }
      let middle = (frame: middleFrame, sample: middleSample)
      // the halves are straight when every frame in them is, so a half with only the next frame is always cut up to check the
      // time in between. only the path itself tells whether its points jump, such as when a corner gets too large for the size
      let fraction = CGFloat(middleFrame - start.frame) / CGFloat(end.frame - start.frame)
      if middleFrame - start.frame > 1, isStraight(from: start.frame, to: middleFrame), isStraight(from: middleFrame, to: end.frame),
         middleSample.points.isOnLine(from: start.sample.points, to: end.sample.points, at: fraction, tolerance: Constants.pointTolerance)
      {
        samples += [middleSample, end.sample]
        return true
      }
      return addSamples(from: start, to: middle) && addSamples(from: middle, to: end)
    }

    /// Returns whether the size changes in a straight line from a frame to another one.
    func isStraight(from start: Int, to end: Int) -> Bool {
      (start ..< end).dropFirst().allSatisfy { index in
        frames[index].state.isOnLine(from: frames[start].state, to: frames[end].state, at: CGFloat(index - start) / CGFloat(end - start))
      }
    }

    /// Adds the paths after a sample up to another one, on the next frame. There is none in between, unless the size jumps or
    /// the path gets other segments.
    ///
    /// - Parameters:
    ///   - start: The last sample that was added.
    ///   - end: The sample to add, after the ones needed in between.
    /// - Returns: `false` if one of the paths in between isn't known.
    func addSamples(from start: PathSample, to end: PathSample) -> Bool {
      if end.time - start.time > Constants.jumpDuration {
        let middleTime = (start.time + end.time) / 2
        guard let middleState = state(middleTime) else {
          return false
        }
        if !middleState.isOnLine(from: start.state, to: end.state, at: 0.5) || !end.points.hasSameSegments(as: start.points) {
          guard let middle = PathSample(time: middleTime, state: middleState, path: path) else {
            return false
          }
          return addSamples(from: start, to: middle) && addSamples(from: middle, to: end)
        }
      }
      samples.append(end)
      return true
    }

    var last = (frame: 0, sample: first)
    while last.frame < frameCount {
      let frame = min(last.frame + Constants.stepFrameCount, frameCount)
      guard let end = sample(at: frame), addSamples(from: last, to: (frame, end)) else {
        return nil
      }
      last = (frame, end)
    }
    return samples
  }

  // MARK: - Constants

  private enum Constants {

    /// The number of parts that an animation is split into to find the smallest and the largest size.
    static let rangeSampleCount = 120

    /// The time between two frames.
    static let frameDuration: TimeInterval = 1 / 120

    /// The number of frames that are checked as one piece. Two keyframes are made for it, or more where the path needs them.
    static let stepFrameCount = 8

    /// The distance that the size can be from a straight line between two keyframes, too short to be seen.
    static let sizeTolerance: CGFloat = 0.1

    /// The distance that the path's points can be from a straight line between two keyframes that have another one in the
    /// middle. It's larger, since the one in the middle takes most of the distance away.
    static let pointTolerance: CGFloat = 0.2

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

private extension PathPoints {

  /// Returns whether every point is on a straight line between the same points of two other paths.
  ///
  /// - Parameters:
  ///   - start: The points of the path before.
  ///   - end: The points of the path after.
  ///   - fraction: How far it is from the path before to the one after, from 0 to 1.
  ///   - tolerance: The distance that a point can be off by.
  /// - Returns: Whether they are. They can't be when the paths have different segments.
  func isOnLine(from start: PathPoints, to end: PathPoints, at fraction: CGFloat, tolerance: CGFloat) -> Bool {
    guard hasSameSegments(as: start), hasSameSegments(as: end) else {
      return false
    }
    return points.indices.allSatisfy { index in
      let point = points[index], start = start.points[index], end = end.points[index]
      return abs(point.x - start.x - (end.x - start.x) * fraction) <= tolerance && abs(point.y - start.y - (end.y - start.y) * fraction) <= tolerance
    }
  }
}
