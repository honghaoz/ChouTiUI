//
//  AnimationTimeline+LayerChange.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/27/26.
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

extension AnimationTimeline {

  /// What tells the changes of a playback from the ones of others.
  final class PlaybackID {}

  /// A change that a playback made to a property of a layer, with the animations that show it.
  ///
  /// A layer keeps the changes of all its playbacks, see `CALayer.timelineChanges`. They tell what a playback shows at any
  /// time, and how to undo a change.
  final class LayerChange {

    /// What a change does.
    enum Effect {

      /// Moves a number, a point or a size by a distance, which adds to the other changes.
      case move(by: AdditiveValue)

      /// Shows other values, from one to another. The first one is `nil` when the property had no value.
      case value(from: Any?, to: Any)
    }

    /// The playback that made the change.
    let playbackID: PlaybackID

    let keyPath: String

    /// What the change does. Ending the change early limits it to what the layer has shown, and a move can end at a value that
    /// the layer can hold.
    private(set) var effect: Effect

    let timing: AnimationTiming.Timing

    /// When the change begins, in the layer's time space.
    let beginTime: TimeInterval

    /// For a jump to where a move starts, the playback's change of the property before it. A way back that doesn't undo that
    /// one doesn't jump back either.
    let changeBeforeJump: LayerChange?

    /// How long the change shows. It's shorter than the timing's duration when another change ends it early.
    private(set) var shownDuration: TimeInterval

    /// When the change's animations end, in the layer's time space. They can show the last value for longer than the change.
    var coveredTime: TimeInterval

    /// The animations that show the change, in the order they were added.
    var animations: [(key: String, animation: CAPropertyAnimation)] = []

    init(playbackID: PlaybackID, keyPath: String, effect: Effect, timing: AnimationTiming.Timing, beginTime: TimeInterval, changeBeforeJump: LayerChange? = nil) {
      self.playbackID = playbackID
      self.keyPath = keyPath
      self.effect = effect
      self.timing = timing
      self.beginTime = beginTime
      self.changeBeforeJump = changeBeforeJump
      shownDuration = timing.duration
      coveredTime = beginTime + timing.duration
    }

    /// The distance of a move.
    var distance: AdditiveValue? {
      guard case .move(let distance) = effect else {
        return nil
      }
      return distance
    }

    /// When the change ends, in the layer's time space.
    var endTime: TimeInterval {
      beginTime + shownDuration
    }

    /// Whether another change began together with the change and ended it, so that it never showed.
    var isHidden: Bool {
      shownDuration == 0 && timing.duration > 0
    }

    /// The timing that shows the part of the change that showed, as the whole motion in less time.
    var shownTiming: AnimationTiming.Timing {
      shownDuration < timing.duration && shownDuration > 0 ? timing.scaled(by: timing.duration / shownDuration) : timing
    }

    /// Whether the change runs at a time. A change that ends at the time has ended.
    ///
    /// - Parameter time: The time, in the layer's time space.
    /// - Returns: `true` if it runs.
    func isRunning(at time: TimeInterval) -> Bool {
      beginTime <= time && !hasEnded(at: time)
    }

    /// Whether the change has ended at a time.
    ///
    /// - Parameter time: The time, in the layer's time space.
    /// - Returns: `true` if it has ended.
    func hasEnded(at time: TimeInterval) -> Bool {
      endTime <= time + Constants.timeTolerance
    }

    /// Lets a move go further, or less far.
    ///
    /// - Parameter extraDistance: The distance to add.
    func addDistance(_ extraDistance: AdditiveValue) {
      if let distance {
        effect = .move(by: distance + extraDistance)
      }
    }

    /// Ends a change of a value early.
    ///
    /// - Parameters:
    ///   - time: The time to end at, in the layer's time space.
    ///   - value: What the property shows then.
    func end(at time: TimeInterval, showing value: Any? = nil) {
      if case .value(let from, let to) = effect {
        shownDuration = time - beginTime > Constants.timeTolerance ? time - beginTime : 0
        effect = .value(from: from, to: value ?? to)
      }
    }

    // MARK: - Constants

    private enum Constants {

      /// How long before its end a change counts as ended, for rounding errors.
      static let timeTolerance: TimeInterval = 1e-7
    }
  }

  /// The changes that playbacks made to a layer.
  final class LayerChanges {

    /// The changes that haven't ended, in the order they were made.
    var changes: [LayerChange] = []

    /// The angle that the rotations go to, and what the layer gives back for it, which is within half a turn.
    var rotationEnd: (angle: AdditiveValue, layerValue: AdditiveValue)?

    /// The number of animations that were ever added.
    private var animationCount = 0

    /// Makes the key for a new animation.
    func makeKey() -> String {
      animationCount += 1
      return "io.chouti.ui.AnimationTimeline-\(animationCount)"
    }
  }
}

extension CALayer {

  /// The changes that timelines made to the layer.
  var timelineChanges: AnimationTimeline.LayerChanges {
    if let changes = getAssociatedObject(for: AssociateKey.timelineChanges) as? AnimationTimeline.LayerChanges {
      return changes
    }
    let changes = AnimationTimeline.LayerChanges()
    setAssociatedObject(changes, for: AssociateKey.timelineChanges)
    return changes
  }

  private enum AssociateKey {

    static let timelineChanges = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  }
}
