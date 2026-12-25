//
//  ListChangeAnimator.swift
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

/// Animates the changes of a list's rows: added and removed rows run the list's transition, and the others slide from
/// where they were on the screen.
///
/// A row slides with an additive animation, so changes that follow each other quickly add up, and a scroll goes on
/// meanwhile. A row that slides out of the view stays in the content until it's out.
final class ListChangeAnimator {

  /// The transition of the added and removed rows that don't have their own.
  var rowTransition: RenderableTransition = .opacity()

  /// A change whose slides are running.
  private struct Slide {

    let change: ListRowsChange

    /// How far the content offset moved to keep the visible rows in place.
    let offsetChange: CGFloat

    let startTime: TimeInterval
  }

  /// The change that the render pass in progress shows.
  private struct ShownChange {

    let change: ListRowsChange
    let offsetChange: CGFloat
    let isAnimated: Bool
  }

  /// A renderable of a removed row, while its transition runs.
  private final class LeavingRenderable {

    let renderable: Renderable
    let transition: RenderableTransition.RemoveTransition

    init(renderable: Renderable, transition: RenderableTransition.RemoveTransition) {
      self.renderable = renderable
      self.transition = transition
    }

    /// Moves the renderable along with the visible area.
    func move(by offsetChange: CGFloat) {
      if offsetChange != 0 {
        renderable.setFrame(renderable.frame.offsetBy(dx: 0, dy: offsetChange))
      }
    }
  }

  private var shownChange: ShownChange?

  /// The running slides, from the oldest change to the latest one.
  private var slides: [Slide] = []

  /// When the rows that slide, or that were visible while others do, can leave the content, by the rows' indices.
  private var slidingRows: [Int: TimeInterval] = [:]

  /// The lines of the empty rows that slide, by their places below the last row.
  private(set) var slidingEmptyRows: Range<Int> = 0 ..< 0

  /// The rows and the empty rows that were visible in the last render pass.
  private var visibleRows: Range<Int> = 0 ..< 0
  private var visibleEmptyRows: Range<Int> = 0 ..< 0

  private var leavingRenderables: [ObjectIdentifier: LeavingRenderable] = [:]

  /// Returns the time of the layers' clock.
  private let currentTime: () -> TimeInterval

  /// Initialize an animator.
  ///
  /// - Parameter currentTime: Returns the time of the layers' clock.
  init(currentTime: @escaping () -> TimeInterval = CACurrentMediaTime) {
    self.currentTime = currentTime
  }

  // MARK: - Render Pass

  /// Starts showing a change in the render pass in progress, before `updateVisibleRows(_:emptyRows:)`.
  ///
  /// - Parameters:
  ///   - change: The change.
  ///   - offsetChange: How far the content offset moved to keep the visible rows in place.
  ///   - isAnimated: Whether the change is animated.
  func show(_ change: ListRowsChange, offsetChange: CGFloat, isAnimated: Bool) {
    shownChange = ShownChange(change: change, offsetChange: offsetChange, isAnimated: isAnimated)
    leavingRenderables.values.forEach { $0.move(by: offsetChange) }

    guard !change.hasSameRows else {
      return
    }

    let now = currentTime()
    endSlides(at: now)
    guard isAnimated else {
      slides = []
      slidingRows = [:]
      slidingEmptyRows = 0 ..< 0
      return
    }

    // the rows that were visible stay in the content, also where the change moves them out of the view
    var oldSlidingRows = slidingRows
    for index in visibleRows {
      oldSlidingRows[index] = now + Constants.slideDuration
    }
    slidingRows = [:]
    for (oldIndex, endTime) in oldSlidingRows {
      if let index = change.newIndex(ofOldRowAt: oldIndex) {
        slidingRows[index] = endTime
      }
    }
    slidingEmptyRows = slidingEmptyRows.union(visibleEmptyRows)
    slides.append(Slide(change: change, offsetChange: offsetChange, startTime: now))
  }

  /// Updates the rows that the render pass in progress shows.
  ///
  /// - Parameters:
  ///   - rows: The indices of the visible rows.
  ///   - emptyRows: The places of the visible empty rows below the last row.
  func updateVisibleRows(_ rows: Range<Int>, emptyRows: Range<Int>) {
    visibleRows = rows
    visibleEmptyRows = emptyRows

    guard !slides.isEmpty else {
      return
    }
    // a row that scrolls out while the rows slide can still be seen, since it's not in its place yet
    let now = currentTime()
    endSlides(at: now)
    if !slides.isEmpty {
      for index in rows {
        slidingRows[index] = now + Constants.slideDuration
      }
      slidingEmptyRows = slidingEmptyRows.union(emptyRows)
    }
  }

  /// Finishes the render pass, or one that ended before it was finished.
  func endPass() {
    shownChange = nil
  }

  /// Forgets the slides that ended, and the rows that they kept in the content.
  private func endSlides(at now: TimeInterval) {
    slides.removeAll { $0.startTime + Constants.slideDuration <= now }
    if slides.isEmpty {
      slidingRows = [:]
      slidingEmptyRows = 0 ..< 0
    } else {
      slidingRows = slidingRows.filter { $0.value > now }
    }
  }

  // MARK: - Rows

  /// Returns the rows outside a range that stay in the content while they slide.
  ///
  /// - Parameter visibleRows: The range.
  /// - Returns: The indices of the rows, from top to bottom.
  func slidingRows(outside visibleRows: Range<Int>) -> [Int] {
    guard !slidingRows.isEmpty else {
      return []
    }
    return slidingRows.keys.filter { !visibleRows.contains($0) }.sorted()
  }

  /// Whether the items that the render pass in progress shows need `animate(_:ofRowAt:height:)`.
  var movesItems: Bool {
    shownChange != nil || !slides.isEmpty
  }

  /// Returns an item that moves with the list's changes.
  ///
  /// - Parameters:
  ///   - item: An item of a row.
  ///   - index: The row's index, or the number of rows for an item below the last row.
  ///   - height: The row's height.
  /// - Returns: The item.
  func animate(_ item: RenderableItem, ofRowAt index: Int, height: CGFloat) -> RenderableItem {
    item
      .addWillUpdate { [weak self] renderable, context in
        self?.prepareToMove(renderable, context: context)
      }
      .addUpdate { [weak self] renderable, context in
        self?.slide(renderable, ofRowAt: index, height: height, context: context)
      }
  }

  /// Places an item that stays in the content, so that ComposeUI's own frame animations don't add to its slide.
  private func prepareToMove(_ renderable: Renderable, context: RenderableUpdateContext) {
    guard let shownChange, context.updateType != .insert else {
      return
    }

    let y = shownChange.change.hasSameRows ? context.oldFrame.minY + shownChange.offsetChange : context.newFrame.minY
    var frame = renderable.frame
    if frame.minY != y {
      frame.origin.y = y
      renderable.setFrame(frame)
    }
  }

  /// Slides an item to its place from where it was on the screen.
  private func slide(_ renderable: Renderable, ofRowAt index: Int, height: CGFloat, context: RenderableUpdateContext) {
    switch context.updateType {
    case .insert:
      // a row that wasn't visible slides in with the others, from just outside the view if it was far away
      let maxDistance = context.renderBounds.height + height
      var index = index
      for slide in slides.reversed() {
        guard let oldIndex = slide.change.oldIndex(ofNewRowAt: index) else {
          return
        }
        let oldY = slide.change.oldRows.positions.minY(ofRowAt: oldIndex) + slide.offsetChange
        let distance = oldY - slide.change.newRows.positions.minY(ofRowAt: index)
        addSlide(to: renderable.layer, distance: min(max(distance, -maxDistance), maxDistance), startTime: slide.startTime)
        index = oldIndex
      }
    case .refresh:
      if let shownChange, shownChange.isAnimated, !shownChange.change.hasSameRows, let slide = slides.last {
        let distance = context.oldFrame.minY + slide.offsetChange - context.newFrame.minY
        addSlide(to: renderable.layer, distance: distance, startTime: slide.startTime)
      }
    case .boundsChange:
      break
    }
  }

  private func addSlide(to layer: CALayer, distance: CGFloat, startTime: TimeInterval) {
    guard distance != 0 else {
      return
    }
    layer.animate(
      keyPath: "position",
      timing: .easeInEaseOut(duration: Constants.slideDuration),
      from: { _ in CGPoint(x: 0, y: distance) },
      to: { _ in CGPoint.zero },
      model: { $0.position },
      updateAnimation: {
        $0.isAdditive = true
        // the rows that scroll in later slide along with the ones that were visible
        $0.beginTime = layer.convertTime(startTime, from: nil)
      }
    )
  }

  // MARK: - Transition

  /// Returns the transition for a row's renderables, which runs the row's own transition, or else the list's, only as the row
  /// is added to the list or removed from it, not as it scrolls.
  ///
  /// - Parameter row: The row.
  /// - Returns: The transition.
  func transition(for row: ListRow) -> RenderableTransition {
    let id = row.id
    let ownTransition = row.transition
    let currentTransition = { [weak self] in ownTransition ?? self?.rowTransition }
    return RenderableTransition(
      insert: RenderableTransition.InsertTransition(
        takesOverKeyPaths: currentTransition()?.insert?.takesOverKeyPaths ?? [],
        prepareForTakeover: { [weak self] renderable in
          self?.leavingRenderables[ObjectIdentifier(renderable.layer)] = nil
          currentTransition()?.insert?.prepareForTakeover(renderable: renderable)
        },
        animate: { [weak self] renderable, context, completion in
          if let self, shownChange?.change.isAdded(id) == true, let transition = currentTransition()?.insert {
            transition.animate(renderable: renderable, context: context, completion: completion)
          } else {
            completion()
          }
        }
      ),
      remove: RenderableTransition.RemoveTransition(
        animatedKeyPaths: currentTransition()?.remove?.animatedKeyPaths,
        animate: { [weak self] renderable, context, completion in
          if let self, let shownChange, shownChange.change.isRemoved(id), let transition = currentTransition()?.remove {
            let leavingRenderable = LeavingRenderable(renderable: renderable, transition: transition)
            leavingRenderable.move(by: shownChange.offsetChange)
            let key = ObjectIdentifier(renderable.layer)
            leavingRenderables[key] = leavingRenderable
            transition.animate(renderable: renderable, context: context) { [weak self] in
              // completing resets the renderable for reuse, which needs the transition that ran
              completion()
              if self?.leavingRenderables[key] === leavingRenderable {
                self?.leavingRenderables[key] = nil
              }
            }
          } else {
            completion()
          }
        },
        resetForReuse: { [weak self] renderable in
          self?.leavingRenderables.removeValue(forKey: ObjectIdentifier(renderable.layer))?.transition.resetForReuse(renderable: renderable)
        }
      )
    )
  }

  // MARK: - Constants

  private enum Constants {

    /// How long a row takes to slide to its place, which is how long ComposeUI's default transitions take.
    static let slideDuration: TimeInterval = Animations.defaultAnimationDuration
  }
}

extension Range<Int> {

  /// Returns the smallest range that contains both ranges.
  ///
  /// - Parameter other: The other range.
  /// - Returns: The range.
  func union(_ other: Range<Int>) -> Range<Int> {
    if isEmpty {
      return other
    } else if other.isEmpty {
      return self
    } else {
      return Swift.min(lowerBound, other.lowerBound) ..< Swift.max(upperBound, other.upperBound)
    }
  }
}
