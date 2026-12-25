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
/// meanwhile. The rows that slide through the view stay in the content, wherever their places are.
final class ListChangeAnimator {

  /// The transition of the added and removed rows that don't have their own.
  var rowTransition: RenderableTransition = .opacity()

  /// A change whose slides are running.
  private struct Slide {

    let change: ListRowsChange

    /// The height of the content before the change.
    let oldContentHeight: CGFloat

    /// How far the content offset moved to keep the visible rows in place.
    let offsetChange: CGFloat

    let startTime: TimeInterval

    /// The part of the content before the change that would have been visible since, or `nil` before the first time.
    var visibleRange: ClosedRange<CGFloat>?
  }

  /// The change that the render pass in progress shows.
  private struct ShownChange {

    let change: ListRowsChange
    let offsetChange: CGFloat
    let isAnimated: Bool

    /// Whether the change ends the slides that were running.
    let endsSlides: Bool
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

  /// Starts showing a change in the render pass in progress, before `updateVisibleRange(fromY:toY:)`.
  ///
  /// - Parameters:
  ///   - change: The change.
  ///   - oldContentHeight: The height of the content before the change.
  ///   - offsetChange: How far the content offset moved to keep the visible rows in place.
  ///   - isAnimated: Whether the change is animated.
  func show(_ change: ListRowsChange, oldContentHeight: CGFloat, offsetChange: CGFloat, isAnimated: Bool) {
    let now = currentTime()
    endSlides(at: now)

    // new rows that only look different, such as with another title, let the slides go on
    let endsSlides = !isAnimated && !slides.isEmpty && !change.hasSameRows && change.movesRows
    if endsSlides {
      slides = []
    }
    shownChange = ShownChange(change: change, offsetChange: offsetChange, isAnimated: isAnimated, endsSlides: endsSlides)
    leavingRenderables.values.forEach { $0.move(by: offsetChange) }

    if isAnimated, !change.hasSameRows {
      slides.append(Slide(change: change, oldContentHeight: oldContentHeight, offsetChange: offsetChange, startTime: now))
    }
  }

  /// Updates the part of the content that the render pass in progress shows.
  ///
  /// - Parameters:
  ///   - minY: The top of the visible part.
  ///   - maxY: The bottom of the visible part.
  func updateVisibleRange(fromY minY: CGFloat, toY maxY: CGFloat) {
    endSlides(at: currentTime())

    var offsetChange: CGFloat = 0
    for index in slides.indices.reversed() {
      offsetChange += slides[index].offsetChange
      let oldMinY = minY - offsetChange
      let oldMaxY = maxY - offsetChange
      let range = slides[index].visibleRange ?? oldMinY ... oldMaxY
      slides[index].visibleRange = min(range.lowerBound, oldMinY) ... max(range.upperBound, oldMaxY)
    }
  }

  /// Finishes the render pass, or one that ended before it was finished.
  func endPass() {
    shownChange = nil
  }

  /// Forgets the slides that ended.
  private func endSlides(at now: TimeInterval) {
    slides.removeAll { $0.startTime + Constants.slideDuration <= now }
  }

  // MARK: - Rows

  /// Returns the rows that can be visible on their way to their places, from top to bottom.
  func slidingRows() -> [Int] {
    var rows: Set<Int> = []
    for slide in slides {
      if let range = slide.visibleRange {
        rows.formUnion(slide.change.oldRows.positions.rows(fromY: range.lowerBound, toY: range.upperBound))
      }
      rows = Set(rows.compactMap(slide.change.newIndex(ofOldRowAt:)))
    }
    return rows.sorted()
  }

  /// Returns the empty rows that can be visible on their way to their places, by their places below the last row.
  func slidingEmptyRows() -> Range<Int> {
    slides.reduce(0 ..< 0) { rows, slide in
      guard let range = slide.visibleRange else {
        return rows
      }
      let rowsHeight = slide.change.oldRows.positions.height
      return rows.union(ListEmptyRowsNode.rows(
        fromY: range.lowerBound - rowsHeight,
        toY: range.upperBound - rowsHeight,
        height: slide.oldContentHeight - rowsHeight
      ))
    }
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

    if shownChange.endsSlides {
      let layer = renderable.layer
      for key in layer.animationKeys() ?? [] where key.hasPrefix(Constants.slideKey) {
        layer.removeAnimation(forKey: key)
      }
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
      key: Constants.slideKey,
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
          let removeTransition = self?.leavingRenderables.removeValue(forKey: ObjectIdentifier(renderable.layer))?.transition
          let insertTransition = currentTransition()?.insert
          // the list's transition can have changed since the row was shown, so check the one that ran
          if let removeTransition, removeTransition.animatedKeyPaths?.isSubset(of: insertTransition?.takesOverKeyPaths ?? []) != true {
            removeTransition.resetForReuse(renderable: renderable)
          } else {
            insertTransition?.prepareForTakeover(renderable: renderable)
          }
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

    static let slideKey = "io.chouti.ListChangeAnimator.slide"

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
