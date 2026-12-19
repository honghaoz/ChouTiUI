//
//  SwipeTrack.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/16/26.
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

/// A layer that a swipe caught and moves along with the progress of a transition.
///
/// Each of its values moves along a line from its value where the transition starts to its value where it ends, which
/// bends where the swipe caught it, so the layer goes on from where it was without a jump. The swipe sets the values
/// directly, without animations.
@MainActor
struct SwipeTrack {

  /// How a value moves with the progress of a transition, from 0 to 1.
  struct Line {

    /// The value where the transition starts.
    let start: CGFloat

    /// The value where the swipe caught the layer.
    let caught: CGFloat

    /// The value where the transition ends.
    let end: CGFloat

    /// Returns the value at a progress, and how fast it changes with the progress.
    ///
    /// - Parameters:
    ///   - progress: The progress, which isn't below 0 or the caught progress.
    ///   - caughtProgress: The progress where the swipe caught the layer.
    /// - Returns: The value, and its change for a change of 1 in the progress.
    func value(at progress: CGFloat, caughtAt caughtProgress: CGFloat) -> (value: CGFloat, rate: CGFloat) {
      if caughtProgress < 0 {
        // the layer was caught before the transition's start, on its way there
        if progress < 0 {
          let rate = (start - caught) / -caughtProgress
          return (caught + rate * (progress - caughtProgress), rate)
        }
        return (start + (end - start) * progress, end - start)
      }
      if progress >= caughtProgress {
        let span = 1 - caughtProgress
        guard span > 0 else {
          return (caught, 0)
        }
        let rate = (end - caught) / span
        return (caught + rate * (progress - caughtProgress), rate)
      } else {
        // the progress is between 0 and the caught progress
        let rate = (caught - start) / caughtProgress
        return (start + rate * progress, rate)
      }
    }
  }

  /// Where a layer is in a layout, for its track.
  struct Layout {

    /// The layer.
    let layer: CALayer

    /// The horizontal position where the transition starts and where it ends.
    let x: (start: CGFloat, end: CGFloat)
  }

  /// The layer.
  let layer: CALayer

  /// The vertical position that the layer shows at.
  private var y: CGFloat

  /// How the layer's horizontal position moves, or `nil` if it doesn't move.
  private(set) var x: Line?

  /// How the layer's opacity changes, or `nil` if it doesn't change.
  private let opacity: Line?

  /// Whether the layer's place in the layout is where the transition starts, and it rests away from there, where the
  /// transition ends, such as a bar's title that leaves. Otherwise its place is where the transition ends.
  private let restsAway: Bool

  /// Slides the layer on to where it rests, from where it is, once the swipe let go of it.
  private let releaseBlock: (_ rest: CGPoint) -> Void

  /// Initialize a track of a layer that the caller caught with `PageTransition`.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - y: The vertical position that the layer shows at.
  ///   - x: How the layer's horizontal position moves, or `nil` if it doesn't move.
  ///   - opacity: How the layer's opacity changes, or `nil` if it doesn't change.
  ///   - restsAway: Whether the layer's place is where the transition starts, and it rests away from there.
  ///   - release: The block that slides the layer on to where it rests, from where it is.
  init(layer: CALayer, y: CGFloat, x: Line?, opacity: Line?, restsAway: Bool = false, release: @escaping (_ rest: CGPoint) -> Void) {
    self.layer = layer
    self.y = y
    self.x = x
    self.opacity = opacity
    self.restsAway = restsAway
    self.releaseBlock = release
  }

  /// Catches a layer where it shows on screen, and makes its track.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - x: The horizontal position where the transition starts and where it ends, or `nil` if it doesn't move.
  ///   - opacity: The opacity where the transition starts and where it ends, or `nil` if it doesn't change.
  ///   - restsAway: Whether the layer's place is where the transition starts, and it rests away from there.
  /// - Returns: The track.
  static func catching(_ layer: CALayer,
                       x: (start: CGFloat, end: CGFloat)? = nil,
                       opacity: (start: CGFloat, end: CGFloat)? = nil,
                       restsAway: Bool = false) -> SwipeTrack
  {
    let position = x.map { _ in PageTransition.catchPosition(layer) }
    let shownOpacity = opacity.map { _ in PageTransition.catchOpacity(layer) }
    return SwipeTrack(
      layer: layer,
      y: position?.y ?? layer.position.y,
      x: x.flatMap { x in position.map { Line(start: x.start, caught: $0.x, end: x.end) } },
      opacity: opacity.flatMap { opacity in shownOpacity.map { Line(start: opacity.start, caught: CGFloat($0), end: opacity.end) } },
      restsAway: restsAway,
      release: { PageTransition.release(layer, restingAt: $0) }
    )
  }

  /// Shows the layer where it is at a progress.
  ///
  /// - Parameters:
  ///   - progress: The progress, which isn't below 0 or the caught progress.
  ///   - caughtProgress: The progress where the swipe caught the layer.
  func apply(_ progress: CGFloat, caughtAt caughtProgress: CGFloat) {
    if let x {
      layer.position = CGPoint(x: x.value(at: progress, caughtAt: caughtProgress).value, y: y)
    }
    if let opacity {
      layer.opacity = Float(opacity.value(at: progress, caughtAt: caughtProgress).value)
    }
  }

  /// Takes the layer's place in a layout that moved it: where it rests, and where the transition starts and ends. Where
  /// the swipe caught the layer moves along with where the transition starts.
  ///
  /// - Parameter layout: Where the layer is in the layout.
  mutating func relayout(_ layout: Layout) {
    guard let x else {
      return
    }
    y = layer.position.y
    self.x = Line(start: layout.x.start, caught: x.caught + layout.x.start - x.start, end: layout.x.end)
  }

  /// Lets go of the layer: puts it at its place in the layout, so its next slide or fade starts from where it shows, as
  /// fast as it moves.
  ///
  /// - Parameters:
  ///   - progress: The progress, which isn't below 0 or the caught progress.
  ///   - caughtProgress: The progress where the swipe caught the layer.
  ///   - velocity: How fast the progress changes, per second.
  func letGo(at progress: CGFloat, caughtAt caughtProgress: CGFloat, velocity: CGFloat) {
    if let x {
      let rate = x.value(at: progress, caughtAt: caughtProgress).rate
      PageTransition.letGo(layer, at: CGPoint(x: restsAway ? x.start : x.end, y: y), velocity: CGPoint(x: rate * velocity, y: 0))
    }
    if let opacity {
      let rate = opacity.value(at: progress, caughtAt: caughtProgress).rate
      PageTransition.letGo(layer, opacity: Float(opacity.end), velocity: Float(rate * velocity))
    }
  }

  /// Slides the layer on to where it rests, once the swipe let go of it. A layer that slid since stays as it is.
  func release() {
    let rest = x.map { restsAway ? $0.end - $0.start : 0 } ?? 0
    releaseBlock(CGPoint(x: rest, y: 0))
  }
}
