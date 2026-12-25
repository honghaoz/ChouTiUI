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
    let animator = ListChangeAnimator(currentTime: { time })
    animator.updateVisibleRows(2 ..< 6, emptyRows: 0 ..< 0)
    expect(animator.movesItems) == false
    expect(animator.slidingRows(outside: 2 ..< 6)) == []

    // when: a change adds two rows above row 4 and removes row 3
    animator.show(makeChange(from: rows(0 ..< 10), to: ["0", "1", "2", "x", "y"] + rows(4 ..< 10)), offsetChange: 0, isAnimated: true)
    animator.updateVisibleRows(2 ..< 6, emptyRows: 0 ..< 0)
    animator.endPass()

    // then: row 5 stays while it slides out of the visible area
    expect(animator.movesItems) == true
    expect(animator.slidingRows(outside: 2 ..< 6)) == [6]

    // when: it scrolls while the rows slide
    time += 0.1
    animator.updateVisibleRows(4 ..< 8, emptyRows: 0 ..< 0)

    // then: the rows that it scrolled past stay too
    expect(animator.slidingRows(outside: 4 ..< 8)) == [2, 3]

    // when: the slides end
    time += 0.5
    animator.updateVisibleRows(5 ..< 9, emptyRows: 0 ..< 0)

    // then: only the visible rows are left
    expect(animator.slidingRows(outside: 5 ..< 9)) == []
    expect(animator.movesItems) == false
  }

  func test_slidingRows_changesInARow() {
    // given: a list that shows its first two rows, and a change that moves them down by three
    var time: TimeInterval = 100
    let animator = ListChangeAnimator(currentTime: { time })
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 0)
    animator.show(makeChange(from: rows(0 ..< 4), to: ["x", "y", "z"] + rows(0 ..< 4)), offsetChange: 0, isAnimated: true)
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 0)
    animator.endPass()
    expect(animator.slidingRows(outside: 0 ..< 2)) == [3, 4]

    // when: another change follows, which removes the first added row and the first old one
    time += 0.2
    animator.show(makeChange(from: ["x", "y", "z"] + rows(0 ..< 4), to: ["y", "z"] + rows(1 ..< 4)), offsetChange: 0, isAnimated: true)
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 0)
    animator.endPass()

    // then: the old row that is left still stays
    expect(animator.slidingRows(outside: 0 ..< 2)) == [2]

    // when: its slide ends, but the later change's doesn't
    time += 0.2
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 0)

    // then: it's gone
    expect(animator.slidingRows(outside: 0 ..< 2)) == []
    expect(animator.movesItems) == true
  }

  func test_slidingRows_notAnimated() {
    // given: a list whose rows slide
    let animator = ListChangeAnimator(currentTime: { 100 })
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 3)
    animator.show(makeChange(from: rows(0 ..< 2), to: ["x", "y"] + rows(0 ..< 2)), offsetChange: 0, isAnimated: true)
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 1)
    animator.endPass()
    expect(animator.slidingRows(outside: 0 ..< 2)) == [2, 3]
    expect(animator.slidingEmptyRows) == 0 ..< 3

    // when: a change isn't animated
    animator.show(makeChange(from: ["x", "y"] + rows(0 ..< 2), to: rows(0 ..< 2)), offsetChange: 0, isAnimated: false)
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 3)
    animator.endPass()

    // then: no row slides
    expect(animator.slidingRows(outside: 0 ..< 2)) == []
    expect(animator.slidingEmptyRows) == 0 ..< 0
    expect(animator.movesItems) == false
  }

  func test_slidingEmptyRows() {
    // given: a short list that shows four empty rows
    var time: TimeInterval = 100
    let animator = ListChangeAnimator(currentTime: { time })
    animator.updateVisibleRows(0 ..< 1, emptyRows: 0 ..< 4)

    // when: a row is added, which leaves space for three
    animator.show(makeChange(from: ["0"], to: ["0", "x"]), offsetChange: 0, isAnimated: true)
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 3)
    animator.endPass()

    // then: all four stay until the slides end
    expect(animator.slidingEmptyRows) == 0 ..< 4
    time += 1
    animator.updateVisibleRows(0 ..< 2, emptyRows: 0 ..< 3)
    expect(animator.slidingEmptyRows) == 0 ..< 0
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
    animator.show(makeChange(from: ["a", "c"], to: ["b", "c"]), offsetChange: 0, isAnimated: true)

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

    // then: a row that comes back continues from where the removal is
    expect(transition.insert?.takesOverKeyPaths) == ["opacity"]
    expect(transition.remove?.animatedKeyPaths) == ["opacity"]
    transition.insert?.prepareForTakeover(renderable: renderable)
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
    animator.show(makeChange(from: ["a"], to: ["b"]), offsetChange: 0, isAnimated: true)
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
    animator.show(makeChange(from: ["a", "b"], to: ["x", "b"]), offsetChange: 20, isAnimated: true)
    try animator.transition(for: ListRow(id: "a", title: "a")).remove.unwrap().animate(
      renderable: .layer(layer),
      context: RenderableTransition.RemoveTransition.Context(contentView: nil),
      completion: {}
    )
    animator.endPass()

    // then: it moved as far as the content offset
    expect(layer.frame.minY) == 500

    // when: another change moves the content offset
    animator.show(makeChange(from: ["x", "b"], to: ["b"]), offsetChange: -48, isAnimated: true)
    animator.endPass()

    // then: the row follows it
    expect(layer.frame.minY) == 452

    // when: the transition ends, and the content offset moves again
    finish?()
    animator.show(makeChange(from: ["b"], to: ["x", "b"]), offsetChange: 48, isAnimated: true)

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

  /// Makes a change of rows that are 48 points high.
  private func makeChange(from oldIds: [String], to newIds: [String]) -> ListRowsChange {
    func makeRows(_ ids: [String]) -> ListRowsChange.Rows {
      ListRowsChange.Rows(ids: ListRowIds(ids), positions: ListRowPositions(heights: ids.map { _ in 48 }))
    }
    return ListRowsChange(oldRows: makeRows(oldIds), newRows: makeRows(newIds))
  }
}
