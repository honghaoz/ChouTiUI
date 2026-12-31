//
//  ListViewTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/23/26.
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

@MainActor
class ListViewTests: XCTestCase {

  func test_rows() {
    // given: a list with rows
    let listView = makeListView(["a", "b", "c"])

    // then: they are from top to bottom
    expect(listView.rows.map(\.id)) == ["a", "b", "c"]
    expect(listView.listButtons.map(\.frame)) == [
      CGRect(x: 0, y: 0, width: 320, height: 48),
      CGRect(x: 0, y: 48, width: 320, height: 48),
      CGRect(x: 0, y: 96, width: 320, height: 48),
    ]
  }

  func test_rows_standardIds() {
    // given: a list with row ids that ComposeUI uses for its own nodes
    let listView = makeListView(["B", "C", "S"])
    let buttons = listView.listButtons

    // when: it refreshes
    listView.refresh(animated: false)

    // then: the rows keep their views
    expect(listView.listButtons) == buttons
  }

  func test_rows_changes() {
    // given: a list with rows
    let listView = makeListView(["a", "b"])
    let button = listView.listButtons[1]

    // when: rows change one after another
    listView.rows.insert(row("new"), at: 0)
    listView.rows.remove(at: 1)
    listView.setRows(listView.rows + [row("c")], animated: false)

    // then: the list has the new rows, and shows them together in its next refresh
    expect(listView.rows.map(\.id)) == ["new", "b", "c"]
    expect(self.titles(in: listView)) == ["a", "b"]
    expect(self.titles(in: listView)).toEventually(beEqual(to: ["new", "b", "c"]))

    // then: a row that stays keeps its view
    expect(listView.listButtons[1]) === button
  }

  func test_rows_duplicateIds() {
    // given: a handler of assertion failures
    var messages: [String] = []
    ChouTi.Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      messages.append(message)
    }
    defer { ChouTi.Assert.resetTestAssertionFailureHandler() }

    // when: two rows have the same id
    ListView().rows = [row("a"), row("a")]

    // then: it asserts
    expect(messages) == ["the ids of a list's rows must be unique"]
  }

  func test_fewRows() {
    // given: a list shorter than its view, with a bar over its top
    let listView = makeListView(["a", "b"], topInset: 50)

    // then: the rows are at the top, and separators go on to the bottom of the view
    expect(listView.listButtons.map(\.frame.minY)) == [0, 48]
    expect(listView.separatorFrames.map(\.maxY)) == Array(stride(from: 50 + 48, through: 480, by: 48))

    // then: there is nothing to scroll, but the list still bounces, only up and down
    expect(listView.contentSize) == CGSize(width: 320, height: 430)
    expect(listView.isScrollEnabled) == true
    expect(listView.alwaysBounceVertical) == true
    expect(listView.alwaysBounceHorizontal) == false
  }

  func test_manyRows() {
    // given: a list longer than its view
    let listView = makeListView((0 ..< 100).map { "\($0)" })

    // then: it scrolls over its rows, and makes only the visible ones
    expect(listView.contentSize) == CGSize(width: 320, height: 4800)
    expect(listView.listButtons.count) == 10
  }

  func test_customRows_heights() {
    // given: a list with a row whose text wraps, and a row below it
    func makeRows(_ text: String) -> [ListRow] {
      [
        ListRow(id: "text", content: { _ in LabelNode(text).numberOfLines(0).fixedSize(width: false, height: true) }, action: {}),
        row("a"),
      ]
    }
    let text = String(repeating: "text ", count: 40)
    let listView = makeListView([])
    listView.setRows(makeRows(text), animated: false)
    listView.refresh(animated: false)
    let height = listView.listButtons[0].bounds.height
    expect(height) > 48
    expect(listView.listButtons[1].frame.minY) == height

    // when: the list gets wider
    listView.frame.size.width = 640
    listView.layoutIfNeeded()

    // then: the text takes fewer lines, and the row below it follows
    let wideHeight = listView.listButtons[0].bounds.height
    expect(wideHeight) < height
    expect(listView.listButtons[0].bounds.width) == 640
    expect(listView.listButtons[1].frame.minY) == wideHeight

    // when: a row with the same id has other content
    listView.setRows(makeRows("text"), animated: false)
    listView.refresh(animated: false)

    // then: it's measured again
    expect(listView.listButtons.map(\.frame.minY)) == [0, 48]
  }

  func test_customRows_contentFollowsWidth() throws {
    for (width, newWidth) in [(320, 640), (640, 320)] as [(CGFloat, CGFloat)] {
      // given: a list with a row whose text wraps
      let text = String(repeating: "text ", count: 120)
      let listView = ListView(rows: [
        ListRow(id: "text", content: { _ in LabelNode(text).numberOfLines(0).fixedSize(width: false, height: true) }, action: {}),
      ])
      listView.frame = CGRect(x: 0, y: 0, width: width, height: 480)
      listView.refresh(animated: false)
      let button = listView.listButtons[0]
      button.refresh(animated: false)
      let height = button.bounds.height

      // when: the list's width changes
      listView.frame.size.width = newWidth
      listView.layoutIfNeeded()
      button.layoutIfNeeded()

      // then: the text fills the row at its new height, and the row doesn't scroll
      expect(button.bounds.height) != height
      expect(try listView.labels.first.unwrap().frame) == button.bounds
      expect(button.contentSize) == button.bounds.size
      expect(button.isScrollEnabled) == false
    }
  }

  func test_customRows_memory() {
    // given: a list of custom rows that keep an object each
    let objects = NSHashTable<NSObject>.weakObjects()
    let listView = ListView(rows: (0 ..< 400).map { index in
      ListRow(id: "\(index)") { _ in
        let object = NSObject()
        objects.add(object)
        return LayerNode<CALayer>(update: { _, _ in _ = object }).height(48)
      }
    })
    func aliveCount() -> Int {
      autoreleasepool { objects.allObjects.count }
    }
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    autoreleasepool { listView.refresh(animated: false) }

    // when: it scrolls to its end three times
    for _ in 0 ..< 3 {
      for y in stride(from: 0, to: 400 * 48, by: 480) {
        autoreleasepool {
          listView.contentOffset.y = CGFloat(y)
          listView.layoutIfNeeded()
        }
      }
    }

    // then: there is one for each row
    expect(aliveCount()) <= 400

    // when: its width changes many times, and it shows other rows in between
    for step in 0 ..< 50 {
      autoreleasepool {
        listView.contentOffset.y = CGFloat(step) * 300
        listView.frame.size.width = CGFloat(321 + step)
        listView.layoutIfNeeded()
      }
    }

    // then: only the ones for the last width are kept
    expect(aliveCount()) <= 40
  }

  func test_customRows_memory_sameWidth() {
    // given: a list of custom rows that keep an object each
    let objects = NSHashTable<NSObject>.weakObjects()
    let listView = ListView(rows: (0 ..< 400).map { index in
      ListRow(id: "\(index)") { _ in
        let object = NSObject()
        objects.add(object)
        return LayerNode<CALayer>(update: { _, _ in _ = object }).height(48)
      }
    })
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    #if canImport(AppKit)
    // a scroll bar that takes space, so the list is laid out with and without it
    listView.scrollerStyle = .legacy
    listView.scrollIndicatorBehavior = .auto
    #endif
    listView.refresh(animated: false)

    // when: its height and side insets change many times
    for step in 0 ..< 50 {
      autoreleasepool {
        listView.frame.size.height = CGFloat(480 + step % 2)
        listView.contentInset.left = CGFloat(step)
        listView.layoutIfNeeded()
      }
    }

    // then: the rows aren't made again
    expect(autoreleasepool { objects.allObjects.count }) <= 40
  }

  func test_resize_notAnimated() {
    // given: a list with a row that animates its changes
    var isAnimated: [Bool] = []
    let listView = ListView(rows: [
      ListRow(id: "a") { _ in
        LayerNode<CALayer>(update: { _, context in isAnimated.append(context.animationTiming != nil) })
          .height(48)
          .animation(.easeInEaseOut(duration: 1))
      },
    ])
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    listView.refresh(animated: false)
    isAnimated = []

    // when: its width changes without an animation
    listView.frame.size.width = 400
    listView.layoutIfNeeded()

    // then: the row doesn't animate
    expect(isAnimated.isEmpty) == false
    expect(isAnimated.contains(true)) == false
  }

  #if canImport(UIKit)
  func test_resize_animated() throws {
    // given: a list in a window
    let listView = makeListView(["a", "b"])
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    CATransaction.flush()

    // when: its width changes in an animation, such as in a rotation
    UIView.animate(withDuration: 0.3) {
      listView.frame.size.width = 300
      listView.layoutIfNeeded()
    }

    // then: its rows follow it
    let button = try listView.listButtons.first.unwrap()
    expect(button.frame.width) == 300
    expect(button.layer.animationKeys()?.isEmpty) == false
  }
  #endif

  #if canImport(AppKit)
  func test_select_remakesOnlyVisibleRows() {
    // given: a long list of custom rows
    var madeRows: Set<Int> = []
    let listView = ListView(rows: (0 ..< 1000).map { index in
      ListRow(
        id: "\(index)",
        content: { _ in
          madeRows.insert(index)
          return Spacer(height: 60)
        },
        action: {}
      )
    })
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    listView.refresh(animated: false)
    expect(madeRows.count) == 1000
    madeRows = []

    // when: a row is tapped
    expect(listView.listButtons[0].accessibilityPerformPress()) == true
    listView.refresh(animated: false)

    // then: it's selected, and only the visible rows are made again
    expect(listView.listButtons.map(\.isSelected)) == [true] + Array(repeating: false, count: 7)
    expect(madeRows) == Set(0 ..< 8)

    // when: it scrolls away, is deselected, and comes back
    listView.contentOffset.y = 6000
    listView.layoutIfNeeded()
    expect(listView.listButtons.contains { $0.isSelected }) == false
    listView.deselectRow()
    listView.refresh(animated: false)
    listView.contentOffset.y = 0
    listView.layoutIfNeeded()

    // then: it's not selected
    expect(listView.listButtons.count) == 8
    expect(listView.listButtons.contains { $0.isSelected }) == false
  }

  func test_select_higherHighlightedContent() {
    // given: a custom row whose content is higher while it's highlighted
    let listView = ListView(rows: [
      ListRow(id: "a", content: { isHighlighted in Spacer(height: isHighlighted ? 120 : 60) }, action: {}),
      row("b"),
    ])
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    listView.refresh(animated: false)

    // when: it's tapped
    expect(listView.listButtons[0].accessibilityPerformPress()) == true
    listView.refresh(animated: false)

    // then: it keeps its height, clear of the next row
    expect(listView.listButtons.map(\.isSelected)) == [true, false]
    expect(listView.listButtons.map(\.frame.minY)) == [0, 60]
    expect(listView.listButtons.map(\.frame.height)) == [60, 48]
  }
  #endif

  func test_sizeThatFits_keepsShownRows() {
    // given: a list whose first row takes more lines in a narrow list
    let text = String(repeating: "text ", count: 40)
    let listView = ListView(rows: [
      ListRow(id: "text", content: { _ in LabelNode(text).numberOfLines(0).fixedSize(width: false, height: true) }, action: {}),
    ] + (0 ..< 50).map { row("\($0)") })
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    listView.refresh(animated: false)
    let height = listView.listButtons[0].frame.height
    expect(height) > 48

    // when: it's measured at another width, and then scrolls
    _ = listView.sizeThatFits(CGSize(width: 1280, height: 480))
    listView.contentOffset.y = 1
    listView.layoutIfNeeded()

    // then: the rows stay where they are
    expect(listView.listButtons[0].frame.height) == height
    expect(listView.listButtons[1].frame.minY) == height
  }

  func test_sizeThatFits_keepsScrollPosition() {
    // given: a scrolled list with a row above the visible ones that takes more lines in a narrow list
    let text = String(repeating: "text ", count: 40)
    let listView = ListView(rows: [
      ListRow(id: "text", content: { _ in LabelNode(text).numberOfLines(0).fixedSize(width: false, height: true) }, action: {}),
    ] + (0 ..< 50).map { row("\($0)") })
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    listView.refresh(animated: false)
    listView.contentOffset.y = 1000
    listView.layoutIfNeeded()

    // when: it's measured at another width, and then scrolls
    _ = listView.sizeThatFits(CGSize(width: 1280, height: 480))
    listView.contentOffset.y = 1010
    listView.layoutIfNeeded()

    // then: it scrolls as far as asked
    expect(listView.contentOffset.y) == 1010
  }

  func test_look() {
    // given: a list
    let listView = ListView()

    // then: it's white, and light also in a dark window
    expect(listView.backgroundColor) == .white
    expect((listView as ScrollView).overrideTheme) == .light
  }

  func test_rowHighlight_darkApp() {
    // given: a list in a dark app, with a highlight whose color depends on the look
    #if canImport(AppKit)
    let color = NSColor.underPageBackgroundColor
    let previousAppearance = NSAppearance.current
    NSAppearance.current = NSAppearance(named: .darkAqua)
    defer { NSAppearance.current = previousAppearance }
    let darkColor = color.cgColor
    #endif
    #if canImport(UIKit)
    let color = UIColor { $0.userInterfaceStyle == .dark ? .green : .red }
    let previousTraitCollection = UITraitCollection.current
    UITraitCollection.current = UITraitCollection(userInterfaceStyle: .dark)
    defer { UITraitCollection.current = previousTraitCollection }
    let darkColor = UIColor.green.cgColor
    #endif
    let listView = makeListView(["a"])
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.rowHighlight = .color(color)
    listView.refresh(animated: false)
    let button = listView.listButtons[0]

    // when: a row shows its highlight outside of a layout, as a press does
    button.isSelected = true
    button.refresh(animated: false)

    // then: the highlight has the color's light look, as the list does
    #if canImport(AppKit)
    NSAppearance.current = NSAppearance(named: .aqua)
    let lightColor = color.cgColor
    #endif
    #if canImport(UIKit)
    let lightColor = UIColor.red.cgColor
    #endif
    expect(lightColor) != darkColor
    expect(button.highlightColors) == [lightColor]
  }

  #if canImport(AppKit)
  func test_rowHighlight() {
    // given: a list of a row without a highlight and a row with its own
    let listView = ListView(rows: [
      ListRow(id: "a", title: "a") {},
      ListRow(id: "b", title: "b", highlight: .color(.red)) {},
    ])
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)

    // when: press both
    listView.listButtons.forEach { $0.buttonTest.handlePress(with: .began) }

    // then: the first one has the list's highlight, which is blue
    expect(listView.listButtons.map(\.highlightLayers.count)).toEventually(beEqual(to: [1, 0]))
    expect(listView.listButtons.map { $0.layers(withColor: .red).count }) == [0, 1]

    // when: the list's highlight changes
    listView.rowHighlight = .color(.green)
    let highlights = { listView.listButtons.map { [$0.layers(withColor: .green).count, $0.layers(withColor: .red).count] } }

    // then: only the row without its own highlight follows it
    expect(highlights()).toEventually(beEqual(to: [[1, 0], [0, 1]]))
  }
  #endif

  #if canImport(UIKit)
  func test_contentInset() {
    let ids = (0 ..< 100).map { "\($0)" }
    for isSetFirst in [true, false] {
      // given: a list longer than its view
      let listView = ListView(rows: ids.map(row))

      // when: a bar covers its top, before or after the list gets its frame
      if isSetFirst {
        listView.contentInset.top = 50
      }
      listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
      listView.refresh(animated: false)
      if !isSetFirst {
        listView.contentInset.top = 50
        listView.refresh(animated: false)
      }

      // then: the first row starts below the bar
      expect(listView.contentOffset.y) == -50
    }
  }

  func test_contentInset_pulledDown() {
    // given: a list below a bar, pulled down past its top
    let listView = makeListView((0 ..< 100).map { "\($0)" }, topInset: 50)
    listView.contentOffset.y = -120

    // when: the same insets are set again, such as in a layout
    listView.contentInset = UIEdgeInsets(top: 50, left: 0, bottom: 0, right: 0)

    // then: the rows stay in place
    expect(listView.contentOffset.y) == -120
  }

  func test_contentInset_scrolled() {
    // given: a list that is scrolled down
    let listView = makeListView((0 ..< 100).map { "\($0)" })
    listView.contentOffset.y = 200

    // when: its insets change
    listView.contentInset = UIEdgeInsets(top: 50, left: 0, bottom: 20, right: 0)

    // then: the rows stay in place, and the scroll indicator follows the insets
    expect(listView.contentOffset.y) == 200
    expect(listView.verticalScrollIndicatorInsets.top) == 50
    expect(listView.verticalScrollIndicatorInsets.bottom) == 20
  }
  #endif

  #if canImport(AppKit)
  func test_tap() {
    // given: a list in a window
    var tapped: [String] = []
    let listView = ListView(rows: ["a", "b"].map { id in
      ListRow(id: id, title: id) { tapped.append(id) }
    })
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)

    // when: press a row
    listView.listButtons[0].buttonTest.handlePress(with: .began)

    // then: it's highlighted after a moment
    expect(self.highlightedTitles(in: listView)) == []
    expect(self.highlightedTitles(in: listView)).toEventually(beEqual(to: ["a"]))
    expect(tapped) == []

    // when: release it
    listView.listButtons[0].buttonTest.handlePress(with: .ended)

    // then: its action is called, and it stays highlighted
    expect(tapped) == ["a"]
    expect(self.highlightedTitles(in: listView)) == ["a"]
    expect(listView.listButtons[0].buttonTest.shownState).toEventually(beEqual(to: .selected))
    expect(self.highlightedTitles(in: listView)) == ["a"]

    // when: tap another row
    listView.listButtons[1].buttonTest.handlePress(with: .began)
    listView.listButtons[1].buttonTest.handlePress(with: .ended)

    // then: only that one stays highlighted
    expect(listView.listButtons.map(\.buttonTest.shownState)).toEventually(beEqual(to: [.normal, .selected]))
    expect(self.highlightedTitles(in: listView)).toEventually(beEqual(to: ["b"]))

    // when: deselect it
    listView.deselectRow()

    // then: no row is highlighted
    expect(self.highlightedTitles(in: listView)).toEventually(beEqual(to: []))
    expect(listView.listButtons.map(\.buttonTest.shownState)) == [.normal, .normal]
  }

  func test_tap_removedRow() {
    // given: a list whose tapped row is highlighted
    let listView = ListView(rows: [row("a"), row("b")])
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    listView.listButtons[0].buttonTest.handlePress(with: .began)
    listView.listButtons[0].buttonTest.handlePress(with: .ended)
    expect(listView.listButtons.map(\.buttonTest.shownState)).toEventually(beEqual(to: [.selected, .normal]))

    // when: other rows change
    listView.setRows([row("a"), row("c")], animated: false)
    listView.refresh(animated: false)

    // then: it stays highlighted
    expect(listView.listButtons.map(\.isSelected)) == [true, false]

    // when: the row is removed and comes back
    listView.setRows([row("c")], animated: false)
    listView.refresh(animated: false)
    listView.setRows([row("a"), row("c")], animated: false)
    listView.refresh(animated: false)

    // then: it's not highlighted
    expect(listView.listButtons.map(\.isSelected)) == [false, false]
  }

  func test_tap_deselectInAction() {
    // given: a list with a row that opens nothing
    let listView = ListView()
    listView.rows = [ListRow(id: "a", title: "a") { [weak listView] in listView?.deselectRow() }]
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)

    // when: tap it
    listView.listButtons[0].buttonTest.handlePress(with: .began)
    listView.listButtons[0].buttonTest.handlePress(with: .ended)

    // then: its highlight ends
    expect(self.highlightedTitles(in: listView)) == ["a"]
    expect(self.highlightedTitles(in: listView)).toEventually(beEqual(to: []))
  }

  /// The titles of the rows that show a highlight.
  private func highlightedTitles(in listView: ListView) -> [String?] {
    listView.listButtons.filter { !$0.highlightLayers.isEmpty }.map { $0.accessibilityLabel() }
  }
  #endif

  // MARK: - Reuse

  func test_reuse_scroll() {
    // given: a list longer than its view
    var tapped: [String] = []
    let listView = ListView(rows: (0 ..< 100).map { index in
      ListRow(id: "\(index)", title: "\(index)") { tapped.append("\(index)") }
    })
    listView.renderablePool = RenderablePool()
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    let buttons = Set(listView.listButtons)
    expect(buttons.count) == 10

    // when: other rows scroll in
    listView.contentOffset.y = 20 * 48
    listView.layoutIfNeeded()

    // then: they show in the views of the rows that scrolled out
    let expectedTitles = (20 ..< 30).map { "\($0)" }
    expect(Set(listView.listButtons).subtracting(buttons)) == []
    expect(self.titles(in: listView)) == expectedTitles
    expect(listView.listButtons.map { $0.labels.first?.attributedString.string }).toEventually(beEqual(to: expectedTitles))

    #if canImport(AppKit)
    // when: tap one
    listView.listButtons[1].buttonTest.handlePress(with: .began)
    listView.listButtons[1].buttonTest.handlePress(with: .ended)

    // then: its own action is called
    expect(tapped) == ["21"]
    #endif
  }

  func test_reuse_mixedRows() {
    // given: a list longer than its view, whose rows have different parts and all scroll into the views of other rows
    let icons = [CGSize(width: 20, height: 20), CGSize(width: 30, height: 30)].map(makeImage(size:))
    let rows = (0 ..< 100).map { index in
      ListRow(
        id: "\(index)",
        icon: index % 3 == 0 ? nil : icons[index % 2],
        title: "Title \(index)",
        subtitle: index % 4 == 0 ? "Subtitle \(index)" : nil,
        detail: index % 5 == 0 ? "Detail \(index)" : nil,
        accessory: [.arrow, .none, .checkmark][index % 8 / 3],
        action: {}
      )
    }
    func makeList(pool: RenderablePool?) -> (ListView, RouterTestWindow) {
      let listView = ListView(rows: rows)
      listView.renderablePool = pool
      let window = RouterTestWindow(view: listView)
      listView.refresh(animated: false)
      return (listView, window)
    }
    let (listView, window) = makeList(pool: RenderablePool())
    defer { window.close() }
    let (otherListView, otherWindow) = makeList(pool: nil)
    defer { otherWindow.close() }
    let buttons = Set(listView.listButtons)

    for firstRow in [13, 27, 5] {
      // when: both lists scroll
      for listView in [listView, otherListView] {
        listView.contentOffset.y = CGFloat(firstRow) * 48
        listView.layoutIfNeeded()
        listView.listButtons.forEach { $0.layoutIfNeeded() }
      }

      // then: the rows in reused views look like the rows in new ones
      expect(Set(listView.listButtons).subtracting(buttons)) == []
      expect(listView.listButtons.map(\.rowParts)) == otherListView.listButtons.map(\.rowParts)
      expect(listView.listButtons.first?.rowParts.contains { $0.contains("Title \(firstRow)") }) == true
    }
  }

  func test_reuse_icons() {
    // given: a list of rows with icons
    let icon = makeImage(size: CGSize(width: 20, height: 20))
    let listView = ListView(rows: (0 ..< 100).map { ListRow(id: "\($0)", icon: icon, title: "\($0)", action: {}) })
    listView.renderablePool = RenderablePool()
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    listView.listButtons.forEach { $0.layoutIfNeeded() }
    let iconViews = Set(listView.iconViews)
    expect(iconViews.count) == 10

    // when: other rows scroll in
    listView.contentOffset.y = 20 * 48
    listView.layoutIfNeeded()
    listView.listButtons.forEach { $0.layoutIfNeeded() }

    // then: they show their icons in the same views
    expect(Set(listView.iconViews)) == iconViews
  }

  func test_reuse_marks() {
    // given: a list of rows with arrows, then rows with checkmarks
    let rows = (0 ..< 100).map { ListRow(id: "\($0)", title: "\($0)", accessory: $0 < 20 ? .arrow : .checkmark, action: {}) }
    let listView = ListView(rows: rows)
    listView.renderablePool = RenderablePool()
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    listView.listButtons.forEach { $0.layoutIfNeeded() }
    let arrowLayers = listView.markLayers
    expect(arrowLayers.count) == 10

    // when: the rows with checkmarks scroll in
    listView.contentOffset.y = 20 * 48
    listView.layoutIfNeeded()
    listView.listButtons.forEach { $0.layoutIfNeeded() }

    // then: they show their checkmarks in the same layers
    let checkmarkLayers = listView.markLayers
    expect(Set(checkmarkLayers)) == Set(arrowLayers)
    expect(checkmarkLayers.allSatisfy { $0.path == ListRowMark.checkmark.path }) == true
  }

  func test_reuse_slowScroll() {
    // given: lists of rows with icons, and of rows with custom content
    let icon = makeImage(size: CGSize(width: 20, height: 20))
    let makeRows: [(Int) -> ListRow] = [
      { ListRow(id: "\($0)", icon: icon, title: "\($0)", action: {}) },
      { index in
        ListRow(
          id: "\(index)",
          content: { _ in ViewNode<ImageView>(update: { view, _ in view.image = icon }).reuseId("icon").frame(20) },
          action: {}
        )
        .reuseId("icon")
      },
    ]
    for makeRow in makeRows {
      let listView = ListView(rows: (0 ..< 100).map(makeRow))
      listView.renderablePool = RenderablePool()
      let window = RouterTestWindow(view: listView)
      defer { window.close() }
      listView.refresh(animated: false)

      // when: it scrolls by less than a row at a time, so that a button waits for its next row
      var buttons: Set<ButtonView> = []
      var iconViews: Set<ImageView> = []
      for step in 0 ..< 60 {
        listView.contentOffset.y = CGFloat(step) * 16
        listView.layoutIfNeeded()
        wait(timeout: 0.001)
        buttons.formUnion(listView.listButtons)
        iconViews.formUnion(listView.iconViews)
      }

      // then: the rows on the screen, with one that scrolls in, show in the same views
      expect(buttons.count) == 11
      expect(iconViews.count) == 11
    }
  }

  func test_reuse_customContent() {
    // given: a list of rows that each make their own view, also with an id that they share
    for sharesId in [false, true] {
      let listView = ListView(rows: (0 ..< 100).map { index in
        ListRow(
          id: "\(index)",
          content: { _ in
            let node = ViewNode<NamedView>(make: { context in
              NamedView(name: "\(index)", frame: context.initialFrame ?? .zero)
            })
            if sharesId {
              node.fixedId("view").frame(width: .flexible, height: 48)
            } else {
              node.frame(width: .flexible, height: 48)
            }
          },
          action: {}
        )
      })
      listView.renderablePool = RenderablePool()
      let window = RouterTestWindow(view: listView)
      defer { window.close() }
      listView.refresh(animated: false)
      func names() -> [[String]] {
        listView.listButtons.map { $0.allSubviews.compactMap { ($0 as? NamedView)?.name } }
      }
      expect(names()).toEventually(beEqual(to: (0 ..< 10).map { ["\($0)"] }))

      // when: other rows scroll in
      listView.contentOffset.y = 20 * 48
      listView.layoutIfNeeded()

      // then: they show their own views
      expect(names()).toEventually(beEqual(to: (20 ..< 30).map { ["\($0)"] }))
    }
  }

  func test_reuse_customContent_reuseId() {
    // given: a list of two kinds of rows with custom content, whose kinds take turns
    var tapped: [Int] = []
    let listView = ListView(rows: (0 ..< 100).map { index in
      ListRow(
        id: "\(index)",
        accessibilityLabel: "\(index)",
        content: { _ in
          if index % 2 == 0 {
            LabelNode("\(index)").frame(width: .flexible, height: 48)
          } else {
            ViewNode<NamedView>(
              make: { context in NamedView(name: "", frame: context.initialFrame ?? .zero) },
              update: { view, _ in view.name = "\(index)" }
            )
            .reuseId("ListViewTests.NamedView")
            .frame(width: .flexible, height: 48)
          }
        },
        action: { tapped.append(index) }
      )
      .reuseId(index % 2 == 0 ? "label" : "view")
    })
    listView.renderablePool = RenderablePool()
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    listView.listButtons.forEach { $0.layoutIfNeeded() }
    func contentViews() -> [View] {
      listView.listButtons.flatMap(\.allSubviews).filter { $0 is TextLabelView || $0 is NamedView }
    }
    func labelButtons() -> Set<ButtonView> {
      Set(listView.listButtons.filter { !$0.labels.isEmpty })
    }
    let buttons = listView.listButtons
    let oldLabelButtons = labelButtons()
    let oldContentViews = contentViews()
    expect(buttons.count) == 10
    expect(oldLabelButtons.count) == 5
    expect(oldContentViews.count) == 10

    // when: other rows scroll in
    listView.contentOffset.y = 20 * 48
    listView.layoutIfNeeded()
    listView.listButtons.forEach { $0.layoutIfNeeded() }

    // then: each kind shows in the views of its own kind
    expect(Set(listView.listButtons)) == Set(buttons)
    expect(labelButtons()) == oldLabelButtons
    expect(Set(contentViews())) == Set(oldContentViews)
    expect(self.titles(in: listView)) == (20 ..< 30).map { "\($0)" }
    expect(contentViews().map { ($0 as? NamedView)?.name ?? ($0 as? TextLabelView)?.attributedString.string }) == (20 ..< 30).map { "\($0)" }

    #if canImport(AppKit)
    // when: tap one
    listView.listButtons[1].buttonTest.handlePress(with: .began)
    listView.listButtons[1].buttonTest.handlePress(with: .ended)

    // then: its own action is called
    expect(tapped) == [21]
    #endif
  }

  func test_reuse_heldView() {
    // given: rows that show views of the app
    func makeRow(_ id: String, _ view: View, hasAction: Bool = true) -> ListRow {
      ListRow(id: id, content: { _ in ViewNode(view) }, action: hasAction ? {} : nil)
    }
    let views = (0 ..< 2).map { _ in BaseView(frame: CGRect(x: 0, y: 0, width: 20, height: 20)) }
    let listView = ListView(rows: [makeRow("a", views[0]), makeRow("b", views[1])])
    listView.renderablePool = RenderablePool()
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    listView.listButtons.forEach { $0.layoutIfNeeded() }
    expect(views.map { $0.isDescendant(of: listView) }) == [true, true]

    for rows in [
      [makeRow("c", views[0]), makeRow("d", views[1])], // new ids
      [makeRow("c", views[0], hasAction: false), makeRow("d", views[1])], // no action anymore
    ] {
      // when: the rows change, and still show the same views
      let buttons = listView.listButtons
      listView.setRows(rows, animated: false)
      listView.refresh(animated: false)
      (listView.listButtons + buttons).forEach { $0.layoutIfNeeded() }
      wait(timeout: 0.05)

      // then: the views are still in the list
      expect(views.map { $0.isDescendant(of: listView) }) == [true, true]
    }
  }

  func test_reuse_removedRow_customContent() {
    // given: a list of rows whose content reads the current items, and has a button that keeps an object
    var items = ["a", "b"]
    var contentIndexes: [Int] = []
    var aliveCount = 0
    func makeRow(_ index: Int) -> ListRow {
      let object = ReleaseCounter { aliveCount -= 1 }
      aliveCount += 1
      return ListRow(
        id: "\(index)",
        content: { _ in
          contentIndexes.append(index)
          return ButtonNode(content: { _ in LabelNode(items[safe: index] ?? "") }, onTap: { _ = object }).frame(width: 60, height: 20)
        },
        action: {}
      )
      .reuseId("item")
    }
    let listView = ListView()
    listView.renderablePool = RenderablePool()
    autoreleasepool { listView.rows = items.indices.map(makeRow) }
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    autoreleasepool { listView.refresh(animated: false) }
    wait(timeout: 0.05)
    expect(aliveCount) == 2

    // when: the items are removed with their rows
    items = []
    contentIndexes = []
    autoreleasepool {
      listView.setRows([], animated: false)
      listView.refresh(animated: false)
    }

    // then: the views that wait for other rows don't keep the objects, and the content isn't made again
    expect(aliveCount).toEventually(beEqual(to: 0))
    expect(contentIndexes) == []
  }

  func test_reuse_releasesIcons() {
    // given: a list of a row with an icon
    let listView = ListView()
    listView.renderablePool = RenderablePool()
    weak var icon: Image?
    autoreleasepool {
      let image = makeImage(size: CGSize(width: 20, height: 20))
      icon = image
      listView.rows = [ListRow(id: "a", icon: image, title: "a", action: {})]
    }
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    autoreleasepool {
      listView.refresh(animated: false)
      listView.listButtons.forEach { $0.layoutIfNeeded() }
    }
    weak var iconView = listView.iconViews.first
    expect(iconView?.image) === icon
    expect(icon) != nil

    // when: the row is removed
    autoreleasepool {
      listView.setRows([], animated: false)
      listView.refresh(animated: false)
    }

    // then: the view waits for another row without keeping the icon
    expect(icon).toEventually(beNil())
    expect(iconView) != nil
  }

  func test_reuse_releasesRows() {
    // given: a list of rows whose actions keep an object each
    var aliveCount = 0
    let listView = ListView()
    listView.renderablePool = RenderablePool()
    autoreleasepool {
      listView.rows = (0 ..< 5).map { index in
        let object = ReleaseCounter { aliveCount -= 1 }
        aliveCount += 1
        return ListRow(id: "\(index)", title: "\(index)") { _ = object }
      }
    }
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    autoreleasepool { listView.refresh(animated: false) }
    weak var button = listView.listButtons.first
    expect(aliveCount) == 5

    // when: the rows are removed
    autoreleasepool {
      listView.setRows([], animated: false)
      listView.refresh(animated: false)
    }

    // then: their views wait for other rows, without keeping the removed ones
    expect(aliveCount).toEventually(beEqual(to: 0))
    expect(button) != nil
    expect(button?.superview) == nil
  }

  #if canImport(AppKit)
  func test_reuse_highlightedRow() {
    // given: a list whose first row is highlighted
    let listView = ListView(rows: ["a", "b"].map(row))
    listView.renderablePool = RenderablePool()
    listView.rowTransition = .none
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    let button = listView.listButtons[0]
    button.buttonTest.handlePress(with: .began)
    button.buttonTest.handlePress(with: .ended)
    expect(button.buttonTest.shownState).toEventually(beEqual(to: .selected))
    expect(button.highlightLayers.count) == 1

    // when: an animated change replaces the row
    listView.setRows(["c", "b"].map(row), animated: true)
    listView.refresh(animated: true)
    button.layoutIfNeeded()

    // then: the new row shows in its view, without its highlight
    expect(listView.listButtons[0]) === button
    expect(self.titles(in: listView)) == ["c", "b"]
    expect(button.isSelected) == false
    expect(button.highlightLayers) == []
  }

  func test_reuse_highlightedRow_afterTransition() throws {
    // given: a list whose highlighted row is leaving with a transition
    var endTransition: (() -> Void)?
    let listView = ListView(rows: ["a", "b"].map(row))
    listView.renderablePool = RenderablePool()
    listView.rowTransition = RenderableTransition(
      insert: nil,
      remove: RenderableTransition.RemoveTransition(
        animatedKeyPaths: [],
        animate: { _, _, completion in endTransition = completion }
      )
    )
    let window = RouterTestWindow(view: listView)
    defer { window.close() }
    listView.refresh(animated: false)
    let button = listView.listButtons[0]
    button.buttonTest.handlePress(with: .began)
    button.buttonTest.handlePress(with: .ended)
    expect(button.buttonTest.shownState).toEventually(beEqual(to: .selected))
    expect(button.highlightLayers.first?.presentation()).toEventuallyNot(beNil())
    listView.setRows([row("b")], animated: true)
    listView.refresh(animated: true)

    // when: the transition ends, and a new row comes right after the view of the old one is cleared
    try endTransition.unwrap()()
    expect(button.superview) == nil
    button.layoutSubviews()
    listView.setRows(["c", "b"].map(row), animated: true)
    listView.refresh(animated: true)
    button.layoutIfNeeded()

    // then: the new row shows in the view, and the highlight doesn't fade out on it
    expect(listView.listButtons[0]) === button
    expect(self.titles(in: listView)) == ["c", "b"]
    expect(button.highlightLayers) == []
  }
  #endif

  // MARK: - Helpers

  /// Makes a list and lays it out.
  ///
  /// - Parameters:
  ///   - ids: The ids of the rows, which are also their titles.
  ///   - topInset: The height of the bar over the list's top.
  /// - Returns: The list.
  private func makeListView(_ ids: [String], topInset: CGFloat = 0) -> ListView {
    let listView = ListView(rows: ids.map(row))
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    listView.contentInset.top = topInset
    listView.refresh(animated: false)
    return listView
  }

  private func row(_ id: String) -> ListRow {
    ListRow(id: id, title: id) {}
  }

  private func titles(in listView: ListView) -> [String?] {
    #if canImport(AppKit)
    return listView.listButtons.map { $0.accessibilityLabel() }
    #endif
    #if canImport(UIKit)
    return listView.listButtons.map(\.accessibilityLabel)
    #endif
  }
}

/// A view with a name.
private final class NamedView: View {

  var name: String

  init(name: String, frame: CGRect) {
    self.name = name
    super.init(frame: frame)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }
}

/// An object that calls a block when it's released.
private final class ReleaseCounter {

  private let onRelease: () -> Void

  init(onRelease: @escaping () -> Void) {
    self.onRelease = onRelease
  }

  deinit {
    onRelease()
  }
}
