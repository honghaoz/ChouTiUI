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

  /// A change that a playback made to a property of a layer, with the animations that show it.
  ///
  /// A layer keeps the changes of all its playbacks, see `CALayer.timelineChanges`. They tell what a playback shows at any
  /// time, how to undo a change, and what is left of it when its playback stops.
  final class LayerChange {

    /// What a change does.
    enum Effect {

      /// Moves the position or the size by a distance, which adds to the other changes. A move to a fixed value still ends
      /// there when an earlier playback stops halfway.
      case move(GeometryProperty, by: CGVector, isToFixedValue: Bool)

      /// Shows other values, from one to another. The first one is `nil` when the property had no value.
      case value(from: Any?, to: Any)
    }

    /// The playback that made the change.
    let playbackID: UUID

    let keyPath: String

    /// What the change does. Ending the change early limits it to what the layer has shown.
    private(set) var effect: Effect

    /// Whether the change is the jump to the value that an animation starts from.
    let isJump: Bool

    let timing: AnimationTiming.Timing

    /// When the change begins, in the layer's time space.
    let beginTime: TimeInterval

    /// The change that this one undoes.
    weak var undoneChange: LayerChange?

    /// How long the change shows. It's shorter than the timing's duration when another change ends it early.
    private(set) var shownDuration: TimeInterval

    /// When the change's animations end, in the layer's time space. They can show the last value for longer than the change.
    var coveredTime: TimeInterval

    /// The animations that show the change, in the order they were added.
    var animations: [(key: String, animation: CABasicAnimation)] = []

    /// The distance of a move that isn't ended early.
    private let fullDistance: CGVector

    init(playbackID: UUID, keyPath: String, effect: Effect, isJump: Bool, timing: AnimationTiming.Timing, beginTime: TimeInterval) {
      self.playbackID = playbackID
      self.keyPath = keyPath
      self.effect = effect
      self.isJump = isJump
      self.timing = timing
      self.beginTime = beginTime
      shownDuration = timing.duration
      coveredTime = beginTime + timing.duration
      switch effect {
      case .move(_, let distance, _):
        fullDistance = distance
      case .value:
        fullDistance = .zero
      }
    }

    /// When the change ends, in the layer's time space.
    var endTime: TimeInterval {
      beginTime + shownDuration
    }

    /// Whether the change moves the position or size.
    var isMove: Bool {
      switch effect {
      case .move:
        return true
      case .value:
        return false
      }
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

    /// The distance that a move has left at a time.
    ///
    /// - Parameter time: The time, in the layer's time space.
    /// - Returns: The distance, zero for another change.
    func remainingDistance(at time: TimeInterval) -> CGVector {
      switch effect {
      case .move(_, let distance, _):
        guard !hasEnded(at: time) else {
          return .zero
        }
        guard time > beginTime, let animation = animations.first?.animation else {
          return distance
        }
        return distance - fullDistance * AnimationCurve(animation).progress(atFraction: (time - beginTime) / animation.duration)
      case .value:
        return .zero
      }
    }

    /// Ends the change early.
    ///
    /// - Parameters:
    ///   - time: The time to end at, in the layer's time space.
    ///   - value: What the property shows then, for a change of a value.
    func end(at time: TimeInterval, showing value: Any? = nil) {
      let remainingDistance = remainingDistance(at: time)
      shownDuration = time - beginTime > Constants.timeTolerance ? time - beginTime : 0
      switch effect {
      case .move(let property, let distance, _):
        effect = .move(property, by: distance - remainingDistance, isToFixedValue: false)
        coveredTime = endTime
      case .value(let from, let to):
        effect = .value(from: from, to: value ?? to)
      }
    }

    /// Makes a move that also ends when this one ends, and begins when it begins, or right away when it already runs.
    ///
    /// - Parameters:
    ///   - distance: The distance to move.
    ///   - isToFixedValue: Whether the move still ends at a fixed value when an earlier playback stops halfway.
    ///   - time: The current time, in the layer's time space.
    /// - Returns: The move, of the same playback.
    func makeMove(_ property: GeometryProperty, by distance: CGVector, isToFixedValue: Bool, at time: TimeInterval) -> LayerChange {
      let isWaiting = beginTime >= time
      return LayerChange(
        playbackID: playbackID,
        keyPath: keyPath,
        effect: .move(property, by: distance, isToFixedValue: isToFixedValue),
        isJump: false,
        timing: isWaiting ? shownTiming : timing.scaled(by: timing.duration / (endTime - time)),
        beginTime: isWaiting ? beginTime : time
      )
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

    /// The number of animations that were ever added.
    private var animationCount = 0

    /// Adds a change to the order as if it was made right after another one.
    func insert(_ change: LayerChange, after otherChange: LayerChange) {
      let index = changes.firstIndex { $0 === otherChange } ?? changes.endIndex - 1
      changes.insert(change, at: index + 1)
    }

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

extension String {

  /// Whether a key path is a part of another one, such as `transform.scale` of `transform`.
  func isPart(of keyPath: String) -> Bool {
    hasPrefix(keyPath + ".")
  }

  /// Whether a change of a key path changes another one.
  func changesSameProperty(as keyPath: String) -> Bool {
    self == keyPath || isPart(of: keyPath) || keyPath.isPart(of: self)
  }
}
