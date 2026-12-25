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

    /// The part of the content that was visible before the change.
    let oldVisibleRange: ClosedRange<CGFloat>

    /// The height of the content before the change.
    let oldContentHeight: CGFloat

    /// How far the content offset moved to keep the visible rows in place.
    let offsetChange: CGFloat

    let startTime: TimeInterval
  }

  /// The change that the render pass in progress shows.
  private struct ShownChange {

    let change: ListRowsChange
    let offsetChange: CGFloat

    /// Whether the change moves rows, other than for a new width.
    let movesRows: Bool

    /// When the rows start to slide, or `nil` if the change doesn't move them with an animation.
    let slideStartTime: TimeInterval?

    /// Whether the change ends the slides that were running.
    var endsSlides: Bool {
      movesRows && slideStartTime == nil
    }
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

  #if DEBUG
  /// Test override for `currentTime`.
  var testCurrentTime: (() -> TimeInterval)?
  #endif

  /// The time of the layers' clock.
  private var currentTime: TimeInterval {
    #if DEBUG
    if let testCurrentTime {
      return testCurrentTime()
    }
    #endif
    return CACurrentMediaTime()
  }

  // MARK: - Render Pass

  /// Starts showing a change in the render pass in progress.
  ///
  /// - Parameters:
  ///   - change: The change.
  ///   - oldVisibleRange: The part of the content that was visible before the change.
  ///   - oldContentHeight: The height of the content before the change.
  ///   - offsetChange: How far the content offset moved to keep the visible rows in place.
  ///   - isAnimated: Whether the change is animated.
  func show(_ change: ListRowsChange,
            oldVisibleRange: ClosedRange<CGFloat>,
            oldContentHeight: CGFloat,
            offsetChange: CGFloat,
            isAnimated: Bool)
  {
    // new rows that only look different, such as with another title, let the slides go on
    let movesRows = !change.hasSameRows && change.movesRows
    let startTime = movesRows && isAnimated ? currentTime : nil
    shownChange = ShownChange(
      change: change,
      offsetChange: offsetChange,
      movesRows: movesRows,
      slideStartTime: startTime
    )
    leavingRenderables.values.forEach { $0.move(by: offsetChange) }

    if let startTime {
      slides.append(Slide(
        change: change,
        oldVisibleRange: oldVisibleRange,
        oldContentHeight: oldContentHeight,
        offsetChange: offsetChange,
        startTime: startTime
      ))
    } else if movesRows {
      slides = []
    }
  }

  /// Finishes the render pass, or one that ended before it was finished.
  func endPass() {
    shownChange = nil
  }

  /// Forgets the slides that ended. Call it in each render pass, before `show`.
  func removeEndedSlides() {
    guard !slides.isEmpty else {
      return
    }
    let now = currentTime
    slides.removeAll { $0.startTime + Constants.slideDuration <= now }
  }

  // MARK: - Rows

  /// Whether rows are on their way to their places.
  var isSliding: Bool {
    !slides.isEmpty
  }

  /// Returns the rows that can be visible on their way to their places: the ones that were visible as a change started, and
  /// the ones that would be visible now without it.
  ///
  /// - Parameters:
  ///   - minY: The top of the visible part of the content.
  ///   - maxY: The bottom of the visible part.
  /// - Returns: The indices of the rows.
  func slidingRows(fromY minY: CGFloat, toY maxY: CGFloat) -> Set<Int> {
    var rows: Set<Int> = []
    var offsetChange = slides.reduce(0) { $0 + $1.offsetChange }
    for slide in slides {
      let positions = slide.change.oldRows.positions
      rows.formUnion(positions.rows(fromY: slide.oldVisibleRange.lowerBound, toY: slide.oldVisibleRange.upperBound))
      rows.formUnion(positions.rows(fromY: minY - offsetChange, toY: maxY - offsetChange))
      rows = Set(rows.compactMap(slide.change.newIndex(ofOldRowAt:)))
      offsetChange -= slide.offsetChange
    }
    return rows
  }

  /// Returns the empty rows that were visible as a change started, by their places below the last row.
  func slidingEmptyRows() -> Range<Int> {
    slides.reduce(0 ..< 0) { rows, slide in
      let rowsHeight = slide.change.oldRows.positions.height
      return rows.union(ListEmptyRowsNode.rows(
        fromY: slide.oldVisibleRange.lowerBound - rowsHeight,
        toY: slide.oldVisibleRange.upperBound - rowsHeight,
        height: slide.oldContentHeight - rowsHeight
      ))
    }
  }

  /// Whether the items that the render pass in progress shows need `animate(_:ofRowAt:height:)`.
  var movesItems: Bool {
    shownChange != nil || isSliding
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
    // a removed row that comes back can still have old slides, and `slide` adds the running ones again
    if context.updateType == .insert || shownChange?.endsSlides == true {
      let layer = renderable.layer
      for key in layer.animationKeys() ?? [] where key.hasPrefix(Constants.slideKey) {
        layer.removeAnimation(forKey: key)
      }
    }

    guard let shownChange, context.updateType != .insert else {
      return
    }

    // if the rows stay, content that moves in them keeps its own animation
    let y = shownChange.movesRows ? context.newFrame.minY : context.oldFrame.minY + shownChange.offsetChange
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
      var y = slides.last?.change.newRows.positions.minY(ofRowAt: index) ?? 0
      for slide in slides.reversed() {
        guard let oldIndex = slide.change.oldIndex(ofNewRowAt: index) else {
          return
        }
        let oldY = slide.change.oldRows.positions.minY(ofRowAt: oldIndex) + slide.offsetChange
        var distance = oldY - slide.change.newRows.positions.minY(ofRowAt: index)
        y += distance
        let wasVisible = y < context.renderBounds.maxY && y + height > context.renderBounds.minY
        if !wasVisible {
          distance = min(max(distance, -maxDistance), maxDistance)
        }
        addSlide(to: renderable.layer, distance: distance, startTime: slide.startTime)
        index = oldIndex
      }
    case .refresh:
      if let shownChange, let startTime = shownChange.slideStartTime {
        let distance = context.oldFrame.minY + shownChange.offsetChange - context.newFrame.minY
        addSlide(to: renderable.layer, distance: distance, startTime: startTime)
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
          // ComposeUI only knows the transitions that the row was shown with, so check the ones that run
          if let removeTransition, !removeTransition.isContinued(by: insertTransition) {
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

private extension RenderableTransition.RemoveTransition {

  /// Whether an insert transition continues all that this transition animates, from where it is.
  func isContinued(by insertTransition: RenderableTransition.InsertTransition?) -> Bool {
    guard let animatedKeyPaths, !animatedKeyPaths.isEmpty, let insertTransition else {
      return false
    }
    return animatedKeyPaths.isSubset(of: insertTransition.takesOverKeyPaths)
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
