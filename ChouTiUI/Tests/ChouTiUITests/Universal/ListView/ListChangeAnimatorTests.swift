//
//  ListChangeAnimatorTests.swift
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

@testable import ComposeUI

import ChouTiTest

@testable import ChouTiUI

@MainActor
class ListChangeAnimatorTests: XCTestCase {

  func test_slidingRows() {
    // given: a list that shows its rows 2 to 5
    var time: TimeInterval = 100
    let animator = makeAnimator(currentTime: { time })
    expect(animator.movesItems) == false
    expect(animator.slidingRows(fromY: 96, toY: 288)) == []

    // when: a change adds two rows above row 4 and removes row 3
    let ids = ["0", "1", "2", "x", "y"] + rows(4 ..< 10)
    show(rows(0 ..< 10), to: ids, visible: 96 ... 288, in: animator)
    animator.endPass()

    // then: the rows that were visible stay, also row 5, which slides out of the visible area
    expect(animator.movesItems) == true
    expect(animator.slidingRows(fromY: 96, toY: 288)) == [2, 5, 6]

    // then: also as the list scrolls, with the rows that would be visible there without the change
    expect(animator.slidingRows(fromY: 192, toY: 384)) == [2, 5, 6, 7, 8]
    expect(animator.slidingRows(fromY: 432, toY: 624)) == [2, 5, 6, 10]

    // when: a change only gives the rows other titles
    time += 0.2
    show(ids, to: ids, visible: 96 ... 288, in: animator)
    animator.endPass()

    // then: it doesn't make the slides longer
    expect(animator.slidingRows(fromY: 96, toY: 288)) == [2, 5, 6]
    time += 0.2
    animator.removeEndedSlides()
    expect(animator.slidingRows(fromY: 96, toY: 288)) == []
    expect(animator.movesItems) == false
  }

  func test_slidingRows_farScroll() {
    // given: a long list whose rows slide
    let animator = makeAnimator()
    show(rows(0 ..< 1000), to: ["x"] + rows(0 ..< 1000), visible: 0 ... 96, in: animator)

    // then: a scroll to its end adds only the rows there, not the ones in between
    expect(animator.slidingRows(fromY: 47952, toY: 48048)) == [1, 2, 1000]
  }

  func test_slidingRows_offsetChange() {
    // given: a list that shows its rows 4 and 5
    let animator = makeAnimator()

    // when: a row is added above them, and the content offset follows
    show(rows(0 ..< 10), to: ["x"] + rows(0 ..< 10), visible: 192 ... 288, offsetChange: 48, in: animator)

    // then: these are the rows that stay
    expect(animator.slidingRows(fromY: 240, toY: 336)) == [5, 6]

    // when: another row is added above
    show(["x"] + rows(0 ..< 10), to: ["y", "x"] + rows(0 ..< 10), visible: 240 ... 336, offsetChange: 48, in: animator)

    // then: they still are
    expect(animator.slidingRows(fromY: 288, toY: 384)) == [6, 7]

    // when: the list scrolls down by a row
    // then: the next row is there too
    expect(animator.slidingRows(fromY: 336, toY: 432)) == [6, 7, 8]
  }

  func test_slidingRows_changesInARow() {
    // given: a list that shows its first two rows, and a change that moves them down by three
    var time: TimeInterval = 100
    let animator = makeAnimator(currentTime: { time })
    show(rows(0 ..< 4), to: ["x", "y", "z"] + rows(0 ..< 4), visible: 0 ... 96, in: animator)
    expect(animator.slidingRows(fromY: 0, toY: 96)) == [3, 4]

    // when: another change follows, which removes the first added row and the first old one
    time += 0.2
    show(["x", "y", "z"] + rows(0 ..< 4), to: ["y", "z"] + rows(1 ..< 4), visible: 0 ... 96, in: animator)

    // then: the rows that are left still stay
    expect(animator.slidingRows(fromY: 0, toY: 96)) == [0, 2]

    // when: the first change's slides end, but the later one's don't
    time += 0.2
    animator.removeEndedSlides()

    // then: only the row that slides stays
    expect(animator.slidingRows(fromY: 0, toY: 96)) == [0]
    expect(animator.isSliding) == true
  }

  func test_slidingRows_notAnimated() {
    // given: a list whose rows slide
    let animator = makeAnimator()
    let ids = ["x", "y"] + rows(0 ..< 2)
    show(rows(0 ..< 2), to: ids, visible: 0 ... 240, contentHeight: 240, in: animator)
    expect(animator.slidingRows(fromY: 0, toY: 240)) == [2, 3]
    expect(animator.slidingEmptyRows()) == 0 ..< 3

    // when: the same rows are set again without an animation, such as for a new title
    show(ids, to: ids, visible: 0 ... 240, contentHeight: 240, isAnimated: false, in: animator)

    // then: the slides go on
    expect(animator.slidingRows(fromY: 0, toY: 240)) == [2, 3]

    // when: rows are removed without an animation
    show(ids, to: rows(0 ..< 2), visible: 0 ... 240, contentHeight: 240, isAnimated: false, in: animator)
    animator.endPass()

    // then: no row slides
    expect(animator.slidingRows(fromY: 0, toY: 240)) == []
    expect(animator.slidingEmptyRows()) == 0 ..< 0
    expect(animator.movesItems) == false
  }

  func test_slidingEmptyRows() {
    // given: a short list with space for four empty rows
    var time: TimeInterval = 100
    let animator = makeAnimator(currentTime: { time })

    // when: a row is added, which leaves space for three
    show(["0"], to: ["0", "x"], visible: 0 ... 240, contentHeight: 240, in: animator)

    // then: all four stay until the slides end
    expect(animator.slidingEmptyRows()) == 0 ..< 4
    time += 1
    animator.removeEndedSlides()
    expect(animator.slidingEmptyRows()) == 0 ..< 0
  }

  func test_slidingEmptyRows_longList() {
    // given: a list without empty rows, which is held past its bottom
    let animator = makeAnimator()

    // when: a row is removed
    show(rows(0 ..< 10), to: rows(1 ..< 10), visible: 288 ... 600, in: animator)

    // then: there are no empty rows below it
    expect(animator.slidingEmptyRows()) == 0 ..< 0
  }

  func test_transition() throws {
    // given: an animator with a transition that writes down when it runs
    var events: [String] = []
    let animator = ListChangeAnimator()
    animator.rowTransition = RenderableTransition(
      insert: RenderableTransition.InsertTransition(
        takesOverKeyPaths: ["opacity"],
        prepareForTakeover: { _ in events.append("prepare") },
        animate: { _, _, completion in
          events.append("insert")
          completion()
        }
      ),
      remove: RenderableTransition.RemoveTransition(
        animatedKeyPaths: ["opacity"],
        animate: { _, _, _ in events.append("remove") },
        resetForReuse: { _ in events.append("reset") }
      )
    )
    let renderable = Renderable.layer(CALayer())
    func insert(_ id: String) throws -> Bool {
      var isCompleted = false
      let context = RenderableTransition.InsertTransition.Context(targetFrame: .zero, contentView: nil)
      try animator.transition(for: ListRow(id: id, title: id)).insert.unwrap().animate(renderable: renderable, context: context, completion: { isCompleted = true })
      return isCompleted
    }
    func remove(_ id: String) throws -> Bool {
      var isCompleted = false
      let context = RenderableTransition.RemoveTransition.Context(contentView: nil)
      try animator.transition(for: ListRow(id: id, title: id)).remove.unwrap().animate(renderable: renderable, context: context, completion: { isCompleted = true })
      return isCompleted
    }

    // when: rows come and go without a change, such as in a scroll
    // then: they don't run it
    expect(try insert("a")) == true
    expect(try remove("a")) == true
    expect(events) == []

    // when: a change removes "a" and adds "b"
    show(["a", "c"], to: ["b", "c"], visible: 0 ... 480, in: animator)

    // then: only these rows run it
    expect(try insert("c")) == true
    expect(try remove("c")) == true
    expect(events) == []
    expect(try insert("b")) == true
    expect(try remove("a")) == false
    expect(events) == ["insert", "remove"]

    // then: resetting the removed row undoes the transition that ran, once
    let transition = animator.transition(for: ListRow(id: "a", title: "a"))
    transition.remove?.resetForReuse(renderable: renderable)
    transition.remove?.resetForReuse(renderable: renderable)
    expect(events) == ["insert", "remove", "reset"]

    // when: "a" comes back while it's removed
    show(["a", "c"], to: ["c"], visible: 0 ... 480, in: animator)
    _ = try remove("a")
    show(["c"], to: ["a", "c"], visible: 0 ... 480, in: animator)
    transition.insert?.prepareForTakeover(renderable: renderable)

    // then: it continues from where the removal is
    expect(transition.insert?.takesOverKeyPaths) == ["opacity"]
    expect(transition.remove?.animatedKeyPaths) == ["opacity"]
    expect(events.last) == "prepare"

    // when: the render pass ends
    animator.endPass()

    // then: rows don't run it anymore
    expect(try insert("b")) == true
    expect(events.last) == "prepare"
  }

  func test_transition_none() throws {
    // given: an animator without a transition, that shows a change
    let animator = ListChangeAnimator()
    animator.rowTransition = .none
    show(["a"], to: ["b"], visible: 0 ... 480, in: animator)
    let renderable = Renderable.layer(CALayer())
    var completed: [String] = []

    // when: its rows come and go
    try animator.transition(for: ListRow(id: "b", title: "b")).insert.unwrap().animate(
      renderable: renderable,
      context: RenderableTransition.InsertTransition.Context(targetFrame: .zero, contentView: nil),
      completion: { completed.append("b") }
    )
    try animator.transition(for: ListRow(id: "a", title: "a")).remove.unwrap().animate(
      renderable: renderable,
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: { completed.append("a") }
    )

    // then: they are there and gone at once
    expect(completed) == ["b", "a"]
  }

  func test_removedRow_followsOffset() throws {
    // given: a removed row whose transition runs
    let animator = ListChangeAnimator()
    var finish: (() -> Void)?
    animator.rowTransition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition(animate: { _, _, completion in finish = completion })
    )
    let layer = CALayer()
    layer.frame = CGRect(x: 0, y: 480, width: 320, height: 48)
    show(["a", "b"], to: ["x", "b"], visible: 0 ... 480, offsetChange: 20, in: animator)
    try animator.transition(for: ListRow(id: "a", title: "a")).remove.unwrap().animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )
    animator.endPass()

    // then: it moved as far as the content offset
    expect(layer.frame.minY) == 500

    // when: another change moves the content offset
    show(["x", "b"], to: ["b"], visible: 0 ... 480, offsetChange: -48, in: animator)
    animator.endPass()

    // then: the row follows it
    expect(layer.frame.minY) == 452

    // when: the transition ends, and the content offset moves again
    finish?()
    show(["b"], to: ["x", "b"], visible: 0 ... 480, offsetChange: 48, in: animator)

    // then: the layer, which can show another row now, stays
    expect(layer.frame.minY) == 452
  }

  func test_union() {
    // then: the union covers both ranges, and an empty one adds nothing
    expect((0 ..< 2).union(4 ..< 6)) == 0 ..< 6
    expect((4 ..< 6).union(0 ..< 5)) == 0 ..< 6
    expect((0 ..< 0).union(4 ..< 6)) == 4 ..< 6
    expect((4 ..< 6).union(9 ..< 9)) == 4 ..< 6
  }

  // MARK: - Helpers

  private func rows(_ range: Range<Int>) -> [String] {
    range.map { "\($0)" }
  }

  private func makeAnimator(currentTime: @escaping () -> TimeInterval = { 100 }) -> ListChangeAnimator {
    let animator = ListChangeAnimator()
    animator.testCurrentTime = currentTime
    return animator
  }

  /// Shows a change of rows that are 48 points high.
  private func show(_ oldIds: [String],
                    to newIds: [String],
                    visible visibleRange: ClosedRange<CGFloat>,
                    contentHeight: CGFloat = 480,
                    offsetChange: CGFloat = 0,
                    isAnimated: Bool = true,
                    in animator: ListChangeAnimator)
  {
    func makeRows(_ ids: [String]) -> ListRowsChange.Rows {
      ListRowsChange.Rows(ids: ListRowIds(ids), positions: ListRowPositions(heights: ids.map { _ in 48 }))
    }
    animator.removeEndedSlides()
    animator.show(
      ListRowsChange(oldRows: makeRows(oldIds), newRows: makeRows(newIds)),
      oldVisibleRange: visibleRange,
      oldContentHeight: contentHeight,
      offsetChange: offsetChange,
      isAnimated: isAnimated
    )
  }
}
