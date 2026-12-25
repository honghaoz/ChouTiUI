//
//  ListView+RowChangesTests.swift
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

@testable import ChouTi
@testable import ComposeUI

import ChouTiTest

@testable import ChouTiUI

/// Tests the changes of a list's rows. A row is 48 points high, and the list 480.
@MainActor
class ListView_RowChangesTests: XCTestCase {

  // MARK: - Scroll Position

  func test_scrolled() {
    // given: a list of 100 rows, scrolled into row 20, which starts at 960
    let ids = ids(0 ..< 100)
    for (name, newIds, expected) in [
      // then: the visible rows stay in place for changes above them
      ("insert first", ["x"] + ids, 1048),
      ("insert three above", self.ids(0 ..< 10) + ["x", "y", "z"] + self.ids(10 ..< 100), 1144),
      ("insert right above", self.ids(0 ..< 20) + ["x"] + self.ids(20 ..< 100), 1048),
      ("remove first", self.ids(1 ..< 100), 952),
      ("remove five above", self.ids(0 ..< 5) + self.ids(10 ..< 100), 760),
      ("move from above to below", self.ids(0 ..< 5) + self.ids(6 ..< 50) + ["5"] + self.ids(50 ..< 100), 952),
      ("move from below to above", ["70"] + self.ids(0 ..< 70) + self.ids(71 ..< 100), 1048),
      // then: and for changes in the visible area and below it
      ("insert inside", self.ids(0 ..< 25) + ["x"] + self.ids(25 ..< 100), 1000),
      ("remove inside", self.ids(0 ..< 25) + self.ids(27 ..< 100), 1000),
      ("move inside", self.ids(0 ..< 22) + ["23", "22"] + self.ids(24 ..< 100), 1000),
      ("insert last", ids + ["x"], 1000),
      ("remove last", self.ids(0 ..< 99), 1000),
      // then: the next row stays if the first visible one is removed
      ("remove first visible", self.ids(0 ..< 20) + self.ids(21 ..< 100), 952),
      ("remove three visible", self.ids(0 ..< 20) + self.ids(23 ..< 100), 856),
      // then: other rows start at the same offset
      ("replace all", self.ids(200 ..< 300), 1000),
      // then: a list that gets too short stops at its end, or at its top
      ("remove most", self.ids(15 ..< 32), 280),
      ("three rows left", self.ids(20 ..< 23), 0),
      ("remove all", [], 0),
    ] as [(String, [String], CGFloat)] {
      for isAnimated in [false, true] {
        let (listView, window) = makeListView(ids, offset: 1000)
        defer { window.close() }

        // when: the rows change
        change(listView, to: newIds, animated: isAnimated)

        // then: the offset keeps them in place, and the rows around it show
        expect(listView.contentOffset.y, name) == expected
        expect(self.visibleRows(in: listView), name) == expectedVisibleRows(newIds, offset: expected)
      }
    }
  }

  func test_top() {
    for topInset in [0, 50] as [CGFloat] {
      for isAnimated in [false, true] {
        // given: a list at its top, below a bar
        let (listView, window) = makeListView(ids(0 ..< 100), offset: -topInset, topInset: topInset)
        defer { window.close() }

        // when: rows are added at its top
        change(listView, to: ["x", "y"] + ids(0 ..< 100), animated: isAnimated)

        // then: it stays at its top, and shows them
        expect(listView.contentOffset.y) == -topInset
        expect(self.visibleRows(in: listView).first) == VisibleRow(id: "x", y: topInset)

        // when: they are removed
        change(listView, to: ids(0 ..< 100), animated: isAnimated)

        // then: it's still at its top
        expect(listView.contentOffset.y) == -topInset
        expect(self.visibleRows(in: listView).first) == VisibleRow(id: "0", y: topInset)

        // when: it's scrolled a little, and a row is added
        listView.contentOffset.y = -topInset + 1
        listView.layoutIfNeeded()
        change(listView, to: ["x"] + ids(0 ..< 100), animated: isAnimated)

        // then: the visible rows stay in place
        expect(listView.contentOffset.y) == -topInset + 49
      }
    }
  }

  func test_end() {
    let ids = ids(0 ..< 100)
    for (name, newIds, expected) in [
      ("insert above", ["x"] + ids, 4368),
      ("remove above", self.ids(1 ..< 100), 4272),
      ("remove last", self.ids(0 ..< 99), 4272),
      ("remove inside", self.ids(0 ..< 95) + self.ids(97 ..< 100), 4224),
      ("insert last", ids + ["x"], 4320),
    ] as [(String, [String], CGFloat)] {
      for isAnimated in [false, true] {
        // given: a list at its end
        let (listView, window) = makeListView(ids, offset: 4320)
        defer { window.close() }

        // when: the rows change
        change(listView, to: newIds, animated: isAnimated)

        // then: the visible rows stay in place, or the list stops at its new end
        expect(listView.contentOffset.y, name) == expected
        expect(self.visibleRows(in: listView), name) == expectedVisibleRows(newIds, offset: expected)
      }
    }
  }

  func test_shortList() {
    for isAnimated in [false, true] {
      // given: a list shorter than its view
      let (listView, window) = makeListView(["a", "b"])
      defer { window.close() }

      for ids in [["x", "a", "b"], ["b"], [], ["a", "b"], ids(0 ..< 100), ["a"]] {
        // when: the rows change
        change(listView, to: ids, animated: isAnimated)

        // then: it stays at its top
        expect(listView.contentOffset.y) == 0
        expect(self.visibleRows(in: listView)) == expectedVisibleRows(ids, offset: 0)
        expect(listView.contentSize.height) == max(480, CGFloat(ids.count) * 48)
      }
    }
  }

  func test_rowHeights() {
    // given: a scrolled list of custom rows
    func makeRows(_ heights: [Int: CGFloat]) -> [ListRow] {
      (0 ..< 100).map { index in ListRow(id: "\(index)") { _ in Spacer(height: heights[index] ?? 48) } }
    }
    let listView = ListView(rows: makeRows([:]))
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    listView.contentOffset.y = 1000
    listView.layoutIfNeeded()

    // when: a row above the visible ones gets higher
    listView.setRows(makeRows([3: 100]), animated: false)
    listView.refresh(animated: false)

    // then: they stay in place
    expect(listView.contentOffset.y) == 1052

    // when: the first visible row and the one after it get higher too
    listView.setRows(makeRows([3: 100, 20: 60, 21: 90]), animated: false)
    listView.refresh(animated: false)

    // then: the first one's top stays in place
    expect(listView.contentOffset.y) == 1052
  }

  func test_width() {
    // given: a scrolled list with a row above the visible ones that takes more lines in a narrow list
    let text = String(repeating: "text ", count: 200)
    let listView = ListView(rows: [
      ListRow(id: "text", content: { _ in LabelNode(text).numberOfLines(0).fixedSize(width: false, height: true) }, action: {}),
    ] + ids(0 ..< 100).map(row))
    listView.frame = CGRect(x: 0, y: 0, width: 640, height: 480)
    listView.refresh(animated: false)
    listView.contentOffset.y = 2000
    listView.layoutIfNeeded()
    let rows = visibleRows(in: listView)

    // when: the list gets narrow
    listView.frame.size.width = 320
    listView.layoutIfNeeded()

    // then: the visible rows stay in place
    expect(listView.contentOffset.y) > 2000
    expect(self.visibleRows(in: listView)) == rows
  }

  func test_changesInARow() {
    // given: a scrolled list
    let (listView, window) = makeListView(ids(0 ..< 100), offset: 1000)
    defer { window.close() }
    var renderCount = 0
    listView.onDidRender { _, _ in renderCount += 1 }

    // when: rows change one after another
    listView.rows.insert(row("x"), at: 0)
    listView.rows.insert(row("y"), at: 0)
    listView.rows.insert(row("z"), at: 25)
    listView.rows.remove(at: 10)

    // then: they show together
    expect(listView.contentOffset.y) == 1000
    expect(listView.contentOffset.y).toEventually(beEqual(to: 1048))
    expect(renderCount) == 1
  }

  func test_duringScroll() {
    // given: a list that scrolls without a render pass in between
    let (listView, window) = makeListView(ids(0 ..< 100), offset: 1000)
    defer { window.close() }
    listView.contentOffset.y = 1030

    // when: a row is added above
    change(listView, to: ["x"] + ids(0 ..< 100), animated: true)

    // then: the list is as far as it had scrolled
    expect(listView.contentOffset.y) == 1078
  }

  #if os(tvOS) // the test hosts of the other platforms don't run scroll animations
  func test_duringScrollAnimation() {
    // given: a list that scrolls to a row with an animation
    let (listView, window) = makeListView(ids(0 ..< 100), offset: 480)
    defer { window.close() }
    listView.setContentOffset(CGPoint(x: 0, y: 960), animated: true)

    // when: a row is added below, which leaves the visible rows where they are
    change(listView, to: ids(0 ..< 100) + ["x"], animated: true)

    // then: the list still scrolls to the row
    expect(listView.contentOffset.y).toEventually(beEqual(to: 960))
  }
  #endif

  // MARK: - Animations

  func test_insert_animation() {
    // given: a list at its top, which shows rows 0 to 9
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }

    // when: a row is added below row 4
    change(listView, to: ids(0 ..< 5) + ["x"] + ids(5 ..< 100), animated: true)

    // then: the rows above it stay, and the ones below it slide down, also row 9 that leaves the visible area
    let expected: [String: [CGFloat]] = [
      "0": [], "1": [], "2": [], "3": [], "4": [], "x": [], "5": [-48], "6": [-48], "7": [-48], "8": [-48], "9": [-48],
    ]
    expect(self.slides(in: listView)) == expected

    // then: only the new row fades in
    expect(self.fadingRows(in: listView)) == ["x"]

    // then: row 9 is gone as the list scrolls after the slides
    expect(self.titles(in: listView)) == ids(0 ..< 5) + ["x"] + ids(5 ..< 10)
    endSlides(in: listView)
    expect(self.titlesAfterScroll(in: listView)) == ids(0 ..< 5) + ["x"] + ids(5 ..< 9)
  }

  func test_remove_animation() {
    // given: a list at its top, which shows rows 0 to 9
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }

    // when: row 4 is removed
    change(listView, to: ids(0 ..< 4) + ids(5 ..< 100), animated: true)

    // then: the rows below it slide up, also row 10 that wasn't visible, and row 4 stays in place
    let expected: [String: [CGFloat]] = [
      "0": [], "1": [], "2": [], "3": [], "4": [], "5": [48], "6": [48], "7": [48], "8": [48], "9": [48], "10": [48],
    ]
    expect(self.slides(in: listView)) == expected

    // then: only the removed row fades, and it's gone after that
    expect(self.fadingRows(in: listView)) == ["4"]
    expect(self.titles(in: listView)).toEventually(beEqual(to: ids(0 ..< 4) + ids(5 ..< 11)), timeout: 10)
  }

  func test_move_animation() {
    // given: a list at its top, which shows rows 0 to 9
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }

    // when: row 90 moves to the first visible place, and row 1 to the end
    change(listView, to: ["90", "0"] + ids(2 ..< 90) + ids(91 ..< 100) + ["1"], animated: true)

    // then: row 90 comes from outside the view, but not from as far away as it was
    let slides = slides(in: listView)
    expect(slides["90"]) == [528]

    // then: the rows in between slide by the change of their places, and row 1 to the end of the list
    expect(slides["0"]) == [-48]
    expect(slides["2"]) == []
    expect(slides["1"]) == [48 - 99 * 48]

    // then: no row fades
    expect(self.fadingRows(in: listView)) == []
  }

  func test_end_animation() {
    // given: a list at its end, which shows rows 90 to 99
    let (listView, window) = makeListView(ids(0 ..< 100), offset: 4320)
    defer { window.close() }

    // when: row 95 is removed
    change(listView, to: ids(0 ..< 95) + ids(96 ..< 100), animated: true)

    // then: the rows above it slide down, and the last ones stay
    let slides = slides(in: listView)
    expect(ids(89 ..< 95).map { slides[$0] }) == Array(repeating: [-48], count: 6)
    expect(ids(96 ..< 100).map { slides[$0] }) == Array(repeating: [], count: 4)
    expect(self.fadingRows(in: listView)) == ["95"]
  }

  func test_changesAbove_animation() {
    // given: a scrolled list
    let (listView, window) = makeListView(ids(0 ..< 100), offset: 1000)
    defer { window.close() }

    // when: rows are added and removed above the visible ones
    change(listView, to: ["x", "y"] + ids(3 ..< 100), animated: true)

    // then: nothing moves on the screen
    expect(self.isSliding(listView)) == false
    expect(self.fadingRows(in: listView)) == []
  }

  func test_changesDuringSlides_animation() {
    // given: a list whose rows slide after a row was added
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }
    change(listView, to: ["x"] + ids(0 ..< 100), animated: true)

    // when: another one is added
    change(listView, to: ["y", "x"] + ids(0 ..< 100), animated: true)

    // then: the slides add up
    expect(self.slides(in: listView)["0"]) == [-48, -48]
    expect(self.slides(in: listView)["x"]) == [-48]

    // when: the list scrolls meanwhile
    scroll(listView, to: 480)

    // then: a row that comes into the view slides along with the others
    expect(self.slides(in: listView)["15"]) == [-48, -48]
    let button = listView.listButtons.first { self.title(of: $0) == "15" }
    let otherButton = listView.listButtons.first { self.title(of: $0) == "8" }
    expect(button?.unsafeLayer.slideAnimations.map(\.beginTime)) == otherButton?.unsafeLayer.slideAnimations.map(\.beginTime)

    // then: and it doesn't fade
    expect(self.fadingRows(in: listView).contains("15")) == false
  }

  func test_scrollDuringSlides_animation() {
    // given: a list at its top, whose rows slide down after a row was added
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }
    change(listView, to: ["x"] + ids(0 ..< 100), animated: true)

    // when: it scrolls down by a row
    scroll(listView, to: 48)

    // then: the rows fill the view, also where they are now
    let lastRow = listView.listButtons.max { $0.frame.maxY < $1.frame.maxY }
    expect(self.title(of: lastRow)) == "10"
    expect(lastRow?.unsafeLayer.slideDistances) == [-48]
    expect(lastRow?.frame.maxY) == 48 + 480 + 48
  }

  func test_scrollDuringSlides_manyRows() {
    // given: a list at its top, after more rows than fit in the view were added
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }
    change(listView, to: (0 ..< 20).map { "x\($0)" } + ids(0 ..< 100), animated: true)

    // when: it scrolls down by a row
    scroll(listView, to: 48)

    // then: the next row slides as far as the ones that were visible
    let slides = slides(in: listView)
    expect(slides["9"]) == [-960]
    expect(slides["10"]) == [-960]
  }

  func test_scrollDuringSlides_toEnd() {
    // given: a long list, after a row was added at its end
    let (listView, window) = makeListView(ids(0 ..< 1000))
    defer { window.close() }
    change(listView, to: ids(0 ..< 1000) + ["x"], animated: true)

    // when: it scrolls there
    scroll(listView, to: 1001 * 48 - 480)

    // then: the rows in between aren't made
    expect(self.titles(in: listView)) == ids(0 ..< 10) + ids(991 ..< 1000) + ["x"]
  }

  func test_contentMovesInRow_animation() {
    // given: a row with content that moves with its own animation
    func makeRow(top: CGFloat) -> ListRow {
      ListRow(id: "a") { _ in
        VStack(spacing: 0) {
          Spacer(height: top)
          ColorNode(.red).frame(width: .flexible, height: 10).animation(.easeInEaseOut(duration: 1))
          Spacer(height: 90 - top)
        }
      }
    }
    let listView = ListView(rows: [makeRow(top: 0)])
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)

    // when: the content moves, and the row keeps its height
    listView.setRows([makeRow(top: 80)], animated: true)
    listView.refresh(animated: true)

    // then: the content moves with its animation
    let layer = listView.layers(withColor: .red).first
    expect(layer?.frame.minY) == 80
    let animations = layer?.basicAnimations(keyPath: "position") ?? []
    expect(animations.map { ($0.fromValue as? CGPoint)?.y }) == [-80]
    expect(animations.map(\.duration)) == [1]
  }

  func test_tallRow_animation() {
    // given: a list whose first row is taller than the view
    let parts = (0 ..< 20).map { _ in ColorNode(.red).frame(width: .flexible, height: 48) }
    let tallRow = ListRow(id: "tall") { _ in
      VStack(spacing: 0) {
        for part in parts {
          part
        }
      }
    }
    let listView = ListView(rows: [tallRow])
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    expect(listView.layers(withColor: .red).count) == 10

    // when: a row is added above it
    listView.setRows([row("x"), tallRow], animated: true)
    listView.refresh(animated: true)

    // then: its parts that were visible stay while they slide out of the view
    expect(listView.layers(withColor: .red).filter { $0.frame.minY <= 480 }.count) == 10
  }

  func test_scroll_animation() {
    // given: a list whose rows changed before
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }
    change(listView, to: ids(1 ..< 5) + ids(6 ..< 100), animated: true)
    endSlides(in: listView)

    // when: it scrolls to other rows
    scroll(listView, to: 2000)

    // then: they are just there, and only the removed rows can still fade
    expect(self.visibleRows(in: listView).first?.id) == "43"
    expect(self.isSliding(listView)) == false
    expect(Set(self.fadingRows(in: listView)).subtracting(["0", "5"])) == []

    // when: it refreshes without a change
    listView.refresh(animated: true)

    // then: nothing moves
    expect(self.isSliding(listView)) == false
    expect(Set(self.fadingRows(in: listView)).subtracting(["0", "5"])) == []
  }

  func test_notAnimated() {
    // given: a list in a window
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }

    // when: rows change without an animation
    change(listView, to: ["x"] + ids(1 ..< 100), animated: false)

    // then: they are in place at once
    expect(self.titles(in: listView)) == ["x"] + ids(1 ..< 10)
    expect(self.isSliding(listView)) == false
    expect(self.fadingRows(in: listView)) == []
  }

  func test_notAnimated_duringSlides() {
    // given: a list whose rows slide after a row was added
    let (listView, window) = makeListView(["a", "b"])
    defer { window.close() }
    change(listView, to: ["x", "a", "b"], animated: true)
    expect(self.slides(in: listView)["a"]) == [-48]

    // when: a row gets another title without an animation
    listView.setRows([row("x"), ListRow(id: "a", title: "a2") {}, row("b")], animated: false)
    listView.refresh(animated: false)

    // then: the rows still slide
    expect(self.slides(in: listView)["a2"]) == [-48]

    // when: the added row is removed without an animation
    change(listView, to: ["a", "b"], animated: false)

    // then: the rows and the separators below them are in place at once
    expect(self.isSliding(listView)) == false
    expect(listView.layers(withColor: ListStyle.separatorColor).contains { !$0.slideAnimations.isEmpty }) == false
  }

  func test_animationBehavior() {
    for (animationBehavior, isAnimated) in [(.disabled, false), (.dynamic { _, _ in false }, false), (.default, true)] as [(ComposeView.AnimationBehavior, Bool)] {
      // given: a list with its own animation behavior
      let (listView, window) = makeListView(ids(0 ..< 100))
      defer { window.close() }
      listView.animationBehavior = animationBehavior

      // when: rows change
      change(listView, to: ["x"] + ids(1 ..< 100), animated: true)
      change(listView, to: ["y", "x"] + ids(1 ..< 100), animated: true)

      // then: they only move with an animation if it allows them
      expect(self.visibleRows(in: listView).map(\.id)) == ["y", "x"] + ids(1 ..< 9)
      expect(self.isSliding(listView)) == isAnimated
      expect(self.fadingRows(in: listView).isEmpty) == !isAnimated
    }
  }

  func test_noWindow() {
    // given: a list without a window
    let listView = ListView(rows: ids(0 ..< 100).map(row))
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    listView.refresh(animated: false)

    // when: its rows change
    listView.rows = (["x"] + ids(1 ..< 100)).map(row)

    // then: they are in place at once
    expect(self.titles(in: listView)).toEventually(beEqual(to: ["x"] + ids(1 ..< 10)))
    expect(self.isSliding(listView)) == false
    expect(self.fadingRows(in: listView)) == []
  }

  func test_emptyRows_animation() {
    // given: a short list, which shows separators below its two rows
    let (listView, window) = makeListView(["a", "b"])
    defer { window.close() }
    func separatorSlides() -> [[CGFloat]] {
      listView.layers(withColor: ListStyle.separatorColor)
        .sorted { $0.frame.minY < $1.frame.minY }
        .map(\.slideDistances)
    }
    expect(separatorSlides()) == Array(repeating: [], count: 10)

    // when: a row is added
    change(listView, to: ["a", "x", "b"], animated: true)

    // then: they slide with the last row
    expect(self.slides(in: listView)["b"]) == [-48]
    expect(separatorSlides()) == [[], []] + Array(repeating: [-48], count: 9)

    // when: rows fill the view
    change(listView, to: ["a", "x", "b"] + ids(0 ..< 10), animated: true)

    // then: they slide out of the view
    let separators = listView.layers(withColor: ListStyle.separatorColor).filter { $0.slideDistances == [-48, -480] }
    expect(separators.count) == 8
  }

  // MARK: - Transition

  func test_rowTransition() {
    // given: a list with a transition that writes down the rows that run it
    let (listView, window) = makeListView(ids(0 ..< 100))
    defer { window.close() }
    var inserted: [String] = []
    var removed: [String] = []
    listView.rowTransition = RenderableTransition(
      insert: RenderableTransition.InsertTransition { [weak self] renderable, _, completion in
        if let title = self?.title(of: renderable.view as? ButtonView) {
          inserted.append(title)
        }
        completion()
      },
      remove: RenderableTransition.RemoveTransition { [weak self] renderable, _, completion in
        if let title = self?.title(of: renderable.view as? ButtonView) {
          removed.append(title)
        }
        completion()
      }
    )

    // when: rows are added, removed and moved, also outside the visible area
    change(listView, to: ["x", "5", "1"] + ids(6 ..< 50) + ["y"] + ids(50 ..< 100) + ["0"], animated: true)

    // then: the visible ones that were added and removed run it
    expect(inserted) == ["x"]
    expect(removed.sorted()) == ["2", "3", "4"]

    // when: the list scrolls, refreshes, changes its size, and changes without an animation
    inserted = []
    removed = []
    scroll(listView, to: 2000)
    scroll(listView, to: 0)
    listView.refresh(animated: true)
    listView.frame.size.width = 300
    listView.layoutIfNeeded()
    change(listView, to: ids(0 ..< 100), animated: false)

    // then: no row runs it
    expect(inserted) == []
    expect(removed) == []
  }

  func test_rowTransition_default() {
    // given: a list without a transition of its own
    let (listView, window) = makeListView(["a", "b"])
    defer { window.close() }

    // when: it gets none
    listView.rowTransition = .none
    change(listView, to: ["x", "b"], animated: true)

    // then: rows come and go at once, while the others still slide
    expect(self.fadingRows(in: listView)) == []
    expect(self.titles(in: listView)) == ["x", "b"]
    change(listView, to: ["b"], animated: true)
    expect(self.slides(in: listView)) == ["b": [48]]
  }

  func test_rowOwnTransition() {
    // given: a list that fades its rows, and rows with their own transitions
    let (listView, window) = makeListView(["a"])
    defer { window.close() }
    var runs: [String] = []
    func recorder(_ name: String) -> RenderableTransition {
      RenderableTransition(
        insert: RenderableTransition.InsertTransition { renderable, _, completion in
          if renderable.view is ButtonView {
            runs.append("\(name) insert")
          }
          completion()
        },
        remove: RenderableTransition.RemoveTransition { renderable, _, completion in
          if renderable.view is ButtonView {
            runs.append("\(name) remove")
          }
          completion()
        }
      )
    }
    let customRow = ListRow(id: "custom") { _ in ColorNode(.red).frame(width: .flexible, height: 60) } action: {}
    func change(to rows: [ListRow]) {
      runs = []
      listView.setRows(rows, animated: true)
      listView.refresh(animated: true)
    }

    // when: they are added with a row that has none
    change(to: [row("a"), row("own").transition(recorder("own")), customRow.transition(recorder("custom")), row("still").transition(.none), row("b")])

    // then: each runs its own, and only the row without one fades
    expect(runs) == ["own insert", "custom insert"]
    expect(self.fadingRows(in: listView)) == ["b"]

    // when: the rows stay, with another transition for one of them, and with none for another
    change(to: [row("a"), row("own").transition(recorder("new")), customRow.transition(recorder("custom")), row("still").transition(.none), row("b").transition(.none)])

    // then: nothing runs
    expect(runs) == []

    // when: all but the first are removed
    change(to: [row("a")])

    // then: each runs the transition that it had last, and the rows with none are gone at once
    expect(runs.sorted()) == ["custom remove", "new remove"]
    expect(self.titles(in: listView)) == ["a"]
  }

  func test_removedRow_staysInPlace() {
    // given: a scrolled list with a removed row that fades out
    let (listView, window) = makeListView(ids(0 ..< 100), offset: 960)
    defer { window.close() }
    change(listView, to: ids(0 ..< 24) + ids(25 ..< 100), animated: true)
    expect(self.fadingRows(in: listView)) == ["24"]
    func y() -> CGFloat? {
      listView.listButtons.first { self.title(of: $0) == "24" }.map { $0.frame.minY - listView.contentOffset.y }
    }
    expect(y()) == 4 * 48

    // when: a row is added above the visible ones
    change(listView, to: ["x"] + ids(0 ..< 24) + ids(25 ..< 100), animated: true)

    // then: it stays where it is on the screen
    expect(listView.contentOffset.y) == 1008
    expect(y()) == 4 * 48
  }

  func test_removedRow_comesBack() {
    for isAnimated in [false, true] {
      // given: a removed row that fades out
      let (listView, window) = makeListView(["a", "b"])
      defer { window.close() }
      change(listView, to: ["b"], animated: true)
      expect(self.fadingRows(in: listView)) == ["a"]

      // when: it comes back at another place
      change(listView, to: ["b", "a"], animated: isAnimated)

      // then: it's there
      expect(self.visibleRows(in: listView)) == [VisibleRow(id: "b", y: 0), VisibleRow(id: "a", y: 48)]
      expect(listView.listButtons.map(\.unsafeLayer.opacity)) == [1, 1]
    }
  }

  func test_removedRow_comesBack_beforeTransitionEnds() {
    // given: a removed row whose transition runs
    let (listView, window) = makeListView(["a", "b"])
    defer { window.close() }
    var completions: [() -> Void] = []
    listView.rowTransition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition { _, _, completion in completions.append(completion) }
    )
    change(listView, to: ["b"], animated: true)
    expect(completions.isEmpty) == false
    expect(self.titles(in: listView)) == ["a", "b"]

    // when: it comes back, and then the transition ends
    change(listView, to: ["a", "b"], animated: true)
    completions.forEach { $0() }

    // then: it stays
    expect(self.titles(in: listView)) == ["a", "b"]
  }

  func test_removedRow_comesBack_withOtherTransition() {
    for transition in [RenderableTransition.scale(from: 0.25), .slide(from: .left)] {
      // given: a list with the default transition, and a row that is removed with another one
      let (listView, window) = makeListView(["a", "b"])
      defer { window.close() }
      listView.rowTransition = transition
      change(listView, to: ["b"], animated: true)

      // when: it comes back with the default one before it's gone
      listView.rowTransition = .opacity()
      change(listView, to: ["a", "b"], animated: true)

      // then: nothing is left of the other one
      expect(self.visibleRows(in: listView)) == [VisibleRow(id: "a", y: 0), VisibleRow(id: "b", y: 48)]
      let layer = listView.listButtons.first { self.title(of: $0) == "a" }?.unsafeLayer
      expect(layer?.frame) == CGRect(x: 0, y: 0, width: 320, height: 48)
      expect(layer?.transform.m11) == 1
      expect(layer?.basicAnimations(keyPath: "transform").isEmpty) == true
      expect(layer?.slideAnimations.isEmpty) == true

      // then: it fades in
      expect(self.fadingRows(in: listView)) == ["a"]
      expect(layer?.opacity) == 1
    }
  }

  func test_removedRow_comesBack_duringSlides() {
    // given: a list whose rows slide, and a row that is removed meanwhile
    let (listView, window) = makeListView(["a", "b"])
    defer { window.close() }
    change(listView, to: ["x", "a", "b"], animated: true)
    change(listView, to: ["x", "b"], animated: true)

    // when: it comes back without an animation
    change(listView, to: ["x", "a", "b"], animated: false)

    // then: all rows are in place at once
    expect(self.visibleRows(in: listView).map(\.y)) == [0, 48, 96]
    expect(self.isSliding(listView)) == false
  }

  func test_removedRow_comesBack_afterTransitionWithoutAnimation() {
    // given: a row that is removed with a transition that changes it without an animation
    let (listView, window) = makeListView(["a", "b"])
    defer { window.close() }
    listView.rowTransition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition(
        animatedKeyPaths: [],
        animate: { renderable, _, _ in renderable.layer.cornerRadius = 10 },
        resetForReuse: { $0.layer.cornerRadius = 0 }
      )
    )
    change(listView, to: ["b"], animated: true)

    // when: it comes back with another transition
    listView.rowTransition = .opacity()
    change(listView, to: ["a", "b"], animated: true)

    // then: it's reset
    expect(listView.listButtons.map(\.unsafeLayer.cornerRadius)) == [0, 0]
  }

  func test_memory() {
    // given: a list of rows that keep an object each
    let objects = NSHashTable<NSObject>.weakObjects()
    func makeRow(_ id: Int) -> ListRow {
      let object = NSObject()
      objects.add(object)
      return ListRow(id: "\(id)", title: "\(id)") { _ = object }
    }
    let listView = ListView(rows: (0 ..< 50).map(makeRow))
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)

    // when: rows are added and removed many times
    for index in 0 ..< 100 {
      autoreleasepool {
        var rows = listView.rows
        rows.remove(at: 5)
        rows.insert(makeRow(100 + index), at: 2)
        listView.setRows(rows, animated: index % 3 != 0)
        listView.refresh(animated: index % 3 != 0)
      }
    }

    // then: the removed rows are gone after their transitions, except for a few whose views wait for other rows
    expect(autoreleasepool { objects.allObjects.count }).toEventually(beLessThan(60))
    expect(self.titlesAfterScroll(in: listView).count).toEventually(beEqual(to: 10), timeout: 10)
  }

  // MARK: - Taps

  #if canImport(AppKit)
  func test_selectedRow() {
    // given: a list with a selected row
    let (listView, window) = makeListView(["a", "b", "c"])
    defer { window.close() }
    func selectedRows() -> [String] {
      listView.listButtons.filter(\.isSelected).compactMap { self.title(of: $0) }
    }
    expect(listView.listButtons[1].accessibilityPerformPress()) == true
    listView.refresh(animated: false)
    expect(selectedRows()) == ["b"]

    // when: it moves
    change(listView, to: ["x", "c", "a", "b"], animated: true)

    // then: it stays selected
    expect(selectedRows()) == ["b"]

    // when: it's removed and comes back
    change(listView, to: ["a", "c"], animated: false)
    change(listView, to: ["a", "b", "c"], animated: false)

    // then: it's not selected
    expect(selectedRows()) == []
  }

  func test_changeInAction() {
    // given: a list whose rows add a row above themselves, or remove themselves, as they're tapped
    let (listView, window) = makeListView([])
    defer { window.close() }
    let newRow = row("new")
    listView.rows = [
      ListRow(id: "add", title: "add") { [weak listView] in
        listView?.rows.insert(newRow, at: 0)
      },
      ListRow(id: "remove", title: "remove") { [weak listView] in
        listView?.rows.removeAll { $0.id == "remove" }
      },
    ]
    listView.refresh(animated: false)
    func tap(_ id: String) {
      let button = listView.listButtons.first { title(of: $0) == id }
      button?.buttonTest.handlePress(with: .began)
      button?.buttonTest.handlePress(with: .ended)
      listView.refresh(animated: true)
    }

    // when: tap the first one
    tap("add")

    // then: it moves down and stays selected
    expect(self.titles(in: listView)) == ["new", "add", "remove"]
    expect(listView.listButtons.first { self.title(of: $0) == "add" }?.isSelected) == true

    // when: tap the other one
    tap("remove")

    // then: it's gone, and no row is selected
    expect(listView.rows.map(\.id)) == ["new", "add"]
    expect(self.fadingRows(in: listView).contains("remove")) == true
    expect(listView.listButtons.first { self.title(of: $0) == "add" }?.isSelected) == false
  }

  func test_pressedRow() {
    for isAnimated in [false, true] {
      // given: a list with two pressed rows
      var tapped: [String] = []
      func makeRows(_ ids: [String]) -> [ListRow] {
        ids.map { id in ListRow(id: id, title: id) { tapped.append(id) } }
      }
      let listView = ListView(rows: makeRows(["a", "b", "c"]))
      let window = RouterTestWindow(view: listView)
      defer { window.close() }
      listView.refresh(animated: false)
      let buttons = listView.listButtons
      buttons[0].buttonTest.handlePress(with: .began)
      buttons[1].buttonTest.handlePress(with: .began)

      // when: one of them is removed, and then both are released
      listView.setRows(makeRows(["x", "b", "c"]), animated: isAnimated)
      listView.refresh(animated: isAnimated)
      buttons[0].buttonTest.handlePress(with: .ended)
      buttons[1].buttonTest.handlePress(with: .ended)

      // then: only the row that is in the list calls its action
      expect(tapped) == ["b"]
    }
  }
  #endif

  // MARK: - Helpers

  /// A row's place on the screen.
  private struct VisibleRow: Equatable {

    let id: String

    /// The y position of its top, from the view's top.
    let y: CGFloat
  }

  private func ids(_ range: Range<Int>) -> [String] {
    range.map { "\($0)" }
  }

  private func row(_ id: String) -> ListRow {
    ListRow(id: id, title: id) {}
  }

  /// Makes a list in a window and scrolls it.
  private func makeListView(_ ids: [String], offset: CGFloat = 0, topInset: CGFloat = 0) -> (ListView, RouterTestWindow) {
    let listView = ListView(rows: ids.map(row))
    let window = RouterTestWindow(view: listView)
    listView.contentInset.top = topInset
    listView.refresh(animated: false)
    scroll(listView, to: offset)
    CATransaction.flush()
    return (listView, window)
  }

  private func scroll(_ listView: ListView, to offset: CGFloat) {
    listView.contentOffset.y = offset
    listView.layoutIfNeeded()
  }

  private func change(_ listView: ListView, to ids: [String], animated: Bool) {
    listView.setRows(ids.map(row), animated: animated)
    listView.refresh(animated: animated)
  }

  private func title(of button: ButtonView?) -> String? {
    #if canImport(AppKit)
    return button?.accessibilityLabel()
    #endif
    #if canImport(UIKit)
    return button?.accessibilityLabel
    #endif
  }

  private func titles(in listView: ListView) -> [String] {
    listView.listButtons.compactMap { title(of: $0) }
  }

  /// Lets the list see its slides as ended, without waiting for them.
  private func endSlides(in listView: ListView) {
    listView.changeAnimator.testCurrentTime = { CACurrentMediaTime() + 1 }
  }

  /// Scrolls a list at its top away from it and back, and returns the rows that it keeps.
  private func titlesAfterScroll(in listView: ListView) -> [String] {
    scroll(listView, to: 1)
    scroll(listView, to: 0)
    return titles(in: listView)
  }

  /// The rows that are at least partly in the visible area, without the ones that fade out, from top to bottom.
  private func visibleRows(in listView: ListView) -> [VisibleRow] {
    listView.listButtons.compactMap { button in
      let y = button.frame.minY - listView.contentOffset.y
      let isLeaving = button.unsafeLayer.opacity == 0
      guard y < 480, y + button.frame.height > 0, !isLeaving, let id = title(of: button) else {
        return nil
      }
      return VisibleRow(id: id, y: y)
    }
  }

  private func expectedVisibleRows(_ ids: [String], offset: CGFloat) -> [VisibleRow] {
    ids.enumerated()
      .map { VisibleRow(id: $1, y: CGFloat($0) * 48 - offset) }
      .filter { $0.y < 480 && $0.y + 48 > 0 }
  }

  /// How far from their places the rows start to slide, by their ids.
  private func slides(in listView: ListView) -> [String: [CGFloat]] {
    Dictionary(uniqueKeysWithValues: listView.listButtons.map { (title(of: $0) ?? "", $0.unsafeLayer.slideDistances) })
  }

  private func isSliding(_ listView: ListView) -> Bool {
    listView.listButtons.contains { !$0.unsafeLayer.slideAnimations.isEmpty }
  }

  /// The rows that fade in or out.
  private func fadingRows(in listView: ListView) -> [String] {
    listView.listButtons.filter { !$0.unsafeLayer.basicAnimations(keyPath: "opacity").isEmpty }.compactMap { title(of: $0) }
  }
}

private extension CALayer {

  /// The animations of a property, from the first one added to the last.
  func basicAnimations(keyPath: String) -> [CABasicAnimation] {
    (animationKeys() ?? []).compactMap { animation(forKey: $0) as? CABasicAnimation }.filter { $0.keyPath == keyPath }
  }

  var slideAnimations: [CABasicAnimation] {
    basicAnimations(keyPath: "position")
  }

  /// The vertical distances that the layer slides from.
  var slideDistances: [CGFloat] {
    slideAnimations.compactMap { ($0.fromValue as? CGPoint)?.y }
  }
}
