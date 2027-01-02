//
//  AnimationTimeline.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/26/23.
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
import ComposeUI

/// Layer animations, delays and blocks arranged in time.
///
/// ```swift
/// layer.play(
///   .opacity(from: 0, to: 1),
///   .delay(0.5),
///   .parallel(.move(by: CGVector(dx: 0, dy: -40)), .scale(to: 1.2))
///     .timing(.easeOut(duration: 0.3))
/// )
/// ```
///
/// The content can also be a closure, for example to use a loop:
///
/// ```swift
/// layer.play {
///   for color in colors {
///     $0.color(to: color)
///     $0.delay(0.5)
///   }
/// }
/// ```
///
/// A timeline is a value that describes what happens, and `play()` runs it. Every part of a timeline is a timeline too,
/// so the parts nest and take the same modifiers. A part without a layer works with any layer:
///
/// ```swift
/// let pulse = AnimationTimeline.sequence(.scale(to: 1.2), .scale(to: 1))
///
/// icon.play(pulse)
///
/// AnimationTimeline.parallel(
///   icon.sequence(pulse),
///   badge.sequence(pulse).delay(0.1)
/// )
/// .onComplete { print("done") }
/// .play()
/// ```
///
/// All changes are added to Core Animation up front with their begin times, so they stay in sync with each other when
/// the main thread is busy. As with other Core Animation animations, a layer's model values are the final ones as soon as
/// the timeline plays.
public struct AnimationTimeline {

  /// What a timeline plays.
  indirect enum Content {

    case change((CALayer) -> [PropertyChange])

    case delay(TimeInterval)

    case block(() -> Void)

    case sequence([AnimationTimeline])

    case parallel([AnimationTimeline])

    /// A timeline without a count repeats forever.
    case repeated(AnimationTimeline, count: Int?)

    case autoreversed(AnimationTimeline)
  }

  /// What the timeline plays.
  let content: Content

  /// The timing for the animations in the timeline without their own. `nil` to use the enclosing timeline's.
  private(set) var defaultTiming: AnimationTiming?

  /// Whether the animations in the timeline without their own setting add up. `nil` to use the enclosing timeline's.
  private(set) var defaultIsAdditive: Bool?

  /// The layer for the animations in the timeline without their own. `nil` to use the enclosing timeline's.
  private(set) var defaultLayer: WeakBox<CALayer>?

  /// How much later the timeline begins, in seconds of the enclosing timeline. It's negative to begin earlier.
  private(set) var beginOffset: TimeInterval = 0

  /// How fast the timeline plays.
  private(set) var playbackSpeed: Double = 1

  init(content: Content) {
    self.content = content
  }

  /// The time the timeline takes to play, in seconds. It's infinite for a timeline that repeats forever.
  public var duration: TimeInterval {
    Schedule(self).duration
  }

  /// Plays the timeline.
  ///
  /// Play it after its layers are in a window, since Core Animation drops the animations of other layers.
  ///
  /// - Important: The animations add to the timelines that already run or replace them, see `additive(_:)`. Stop a timeline
  ///   that repeats forever before animating the same properties again.
  ///
  /// - Returns: The playback, to stop the timeline. The timeline keeps playing without a reference to it.
  @discardableResult
  public func play() -> Playback {
    let schedule = Schedule(self)
    ChouTi.assert(!schedule.layers.contains { $0 == nil }, "an animation needs a layer to play, use layer.play or layer.sequence")
    let playback = Playback()
    playback.start(schedule)
    return playback
  }
}

// MARK: - Modifiers

public extension AnimationTimeline {

  /// Sets the timing of the animations in the timeline that don't have their own.
  ///
  /// Without any timing, an animation uses `AnimationTiming.spring()`.
  ///
  /// - Parameter timing: The timing.
  /// - Returns: A new timeline.
  func timing(_ timing: AnimationTiming) -> AnimationTimeline {
    var copy = self
    copy.defaultTiming = defaultTiming ?? timing
    return copy
  }

  /// Sets whether the animations in the timeline that don't have their own setting add up.
  ///
  /// An animation that adds up blends with the ones of its property that already run, so the layer keeps its momentum. One
  /// that doesn't replaces them when it begins, and starts from what the layer shows.
  ///
  /// ```swift
  /// layer.parallel(
  ///   .move(to: point),
  ///   .opacity(to: 0.5).additive(false)
  /// )
  /// ```
  ///
  /// All animations add up by default. Colors, paths, whole transforms and `keyPath(_:from:to:)` can't, so they always
  /// replace. A scale or a rotation does too while the whole transform is animated.
  ///
  /// When one animation of a property replaces, all animations of the property in the timeline that you play do, also the
  /// ones before and after it. To add some of them up, play them as another timeline.
  ///
  /// - Parameter isAdditive: Whether the animations add up, if they can.
  /// - Returns: A new timeline.
  func additive(_ isAdditive: Bool = true) -> AnimationTimeline {
    var copy = self
    copy.defaultIsAdditive = defaultIsAdditive ?? isAdditive
    return copy
  }

  /// Waits before the timeline begins.
  ///
  /// - Parameter delay: The time to wait, in seconds. It adds to the timeline's current delay and offset.
  /// - Returns: A new timeline.
  func delay(_ delay: TimeInterval) -> AnimationTimeline {
    guard delay >= 0, delay.isFinite else {
      ChouTi.assertFailure("the delay must be finite and not negative", metadata: ["delay": "\(delay)"])
      return self
    }
    return offset(delay)
  }

  /// Offsets the begin time of the timeline.
  ///
  /// In a sequence, a negative offset overlaps the timeline with the one before it. A timeline never begins before the
  /// one that contains it.
  ///
  /// - Parameter offset: The offset in seconds, negative to begin earlier. It adds to the timeline's current delay and
  ///   offset.
  /// - Returns: A new timeline.
  func offset(_ offset: TimeInterval) -> AnimationTimeline {
    guard offset.isFinite else {
      ChouTi.assertFailure("the offset must be finite", metadata: ["offset": "\(offset)"])
      return self
    }
    var copy = self
    copy.beginOffset += offset
    return copy
  }

  /// Plays the timeline, including its delay and offset, faster or slower.
  ///
  /// - Parameter speed: The speed, greater than 0. It multiplies the timeline's current speed.
  /// - Returns: A new timeline.
  func speed(_ speed: Double) -> AnimationTimeline {
    guard speed > 0, speed.isFinite else {
      ChouTi.assertFailure("the speed must be finite and greater than 0", metadata: ["speed": "\(speed)"])
      return self
    }
    var copy = self
    copy.playbackSpeed *= speed
    copy.beginOffset /= speed
    return copy
  }

  /// Repeats the timeline, each time from where the last one ended.
  ///
  /// - Parameter count: The number of times to play the timeline.
  /// - Returns: A new timeline.
  func repeated(_ count: Int) -> AnimationTimeline {
    ChouTi.assert(count >= 0, "the count must not be negative", metadata: ["count": "\(count)"])
    return AnimationTimeline(content: .repeated(self, count: max(0, count)))
  }

  /// Repeats the timeline until the playback stops or all of its layers are gone.
  ///
  /// What comes after it in a sequence never plays.
  ///
  /// - Returns: A new timeline.
  func repeated() -> AnimationTimeline {
    AnimationTimeline(content: .repeated(self, count: nil))
  }

  /// Plays the timeline, then plays its animations in reverse order, each from where it ended back to where it started.
  ///
  /// An animation keeps its timing on the way back. When another one ended it early, only the part that showed plays back.
  /// Blocks run only on the way forward.
  ///
  /// Where a `from:` value makes an animation jump, the way back jumps too.
  ///
  /// - Returns: A new timeline.
  func autoreversed() -> AnimationTimeline {
    wrapped { .autoreversed($0) }
  }

  /// Runs a block when the timeline begins.
  ///
  /// - Parameter block: The block to run on the main thread.
  /// - Returns: A new timeline.
  func onStart(_ block: @escaping () -> Void) -> AnimationTimeline {
    wrapped { .sequence([.execute(block), $0]) }
  }

  /// Runs a block when the timeline ends. The block doesn't run when the playback is stopped before that.
  ///
  /// In a sequence, it runs before the next timeline begins.
  ///
  /// - Parameter block: The block to run on the main thread.
  /// - Returns: A new timeline.
  func onComplete(_ block: @escaping () -> Void) -> AnimationTimeline {
    wrapped { .sequence([$0, .execute(block)]) }
  }
}

// MARK: - Internal

extension AnimationTimeline {

  /// Puts the timeline in another one that begins at the same time.
  ///
  /// The offset moves to the outer timeline, since the outer timeline is the one whose begin time a negative offset can
  /// move.
  ///
  /// - Parameter makeContent: Makes the content of the outer timeline from the timeline without its offset.
  /// - Returns: The outer timeline.
  private func wrapped(_ makeContent: (AnimationTimeline) -> Content) -> AnimationTimeline {
    var inner = self
    inner.beginOffset = 0
    var outer = AnimationTimeline(content: makeContent(inner))
    outer.beginOffset = beginOffset
    return outer
  }

  /// Sets the layer of the animations in the timeline that don't have their own.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: A new timeline.
  func layer(_ layer: CALayer) -> AnimationTimeline {
    var copy = self
    copy.defaultLayer = defaultLayer ?? WeakBox(layer)
    return copy
  }
}
