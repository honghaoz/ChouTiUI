//
//  ListRowNodeTests.swift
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
class ListRowNodeTests: XCTestCase {

  func test_height() throws {
    for isSelected in [false, true] {
      // given: a row
      let view = makeRowView(ListRow(id: "a", title: "Title", subtitle: "Subtitle") {}, isSelected: isSelected)

      // then: it has a standard height, also when it's highlighted
      expect(try view.listButtons.first.unwrap().bounds.size) == CGSize(width: 320, height: 48)
    }
  }

  func test_height_custom() throws {
    for (contentHeight, rowHeight) in [(20, 48), (80, 80)] as [(CGFloat, CGFloat)] {
      for isSelected in [false, true] {
        // given: a row with custom content
        let row = ListRow(id: "a", content: { _ in Spacer(height: contentHeight) }, action: {})
        let view = makeRowView(row, isSelected: isSelected)

        // then: it's as high as its content, and at least as high as a standard row
        expect(try view.listButtons.first.unwrap().bounds.size) == CGSize(width: 320, height: rowHeight)
      }
    }
  }

  func test_separator() {
    // given: rows with and without an action
    for action in [nil, {}] as [(() -> Void)?] {
      let view = makeRowView(ListRow(id: "a", title: "Title", action: action))

      // then: the separator is at the bottom of the row
      let rowY = (view.bounds.height - 48) / 2
      expect(view.separatorFrames) == [CGRect(x: 0, y: rowY + 47, width: 320, height: 1)]
    }
  }

  func test_highlight() throws {
    // given: a row that isn't highlighted
    var view = makeRowView(ListRow(id: "a", title: "Title") {})

    // then: it has no blue background
    expect(view.highlightLayers.isEmpty) == true

    // given: a highlighted row
    view = makeRowView(ListRow(id: "a", title: "Title") {}, isSelected: true)

    // then: a gradient from top to bottom covers the row with its separator
    let layer = try view.highlightLayers.first.unwrap()
    expect(view.highlightLayers.count) == 1
    expect(layer.bounds.size) == CGSize(width: 320, height: 48)
    expect(layer.startPoint.y) == 0
    expect(layer.endPoint.y) == 1
  }

  func test_highlight_textColor() {
    for (highlight, textColor) in [(nil, .white), (.color(.red), .black), (.color(.red, textColor: .green), .green), (.off, .black)] as [(ListRowHighlight?, Color)] {
      // given: a highlighted row
      let view = makeRowView(ListRow(id: "a", title: "Title", highlight: highlight) {}, isSelected: true)

      // then: its text has the highlight's color, or its own
      expect(view.textColors) == [textColor]
    }
  }

  func test_highlight_off() {
    // given: a highlighted row whose highlight is off
    let view = makeRowView(ListRow(id: "a", title: "Title", highlight: .off) {}, isSelected: true)

    // then: nothing covers the separator
    expect(view.highlightLayers.isEmpty) == true
    expect(view.listButtons.first?.markLayers.isEmpty) == true
    expect(view.separatorFrames.count) == 1
  }

  func test_highlight_custom() {
    // given: a row with custom content
    var isHighlighted: [Bool] = []
    let row = ListRow(id: "a", highlight: .color(.red)) {
      isHighlighted.append($0)
      return ColorNode($0 ? .green : .black).frame(width: .flexible, height: 80)
    } action: {}

    for isSelected in [false, true] {
      // when: it renders
      let view = makeRowView(row, isSelected: isSelected)

      // then: the content knows whether it's highlighted, and only one copy of it shows
      expect(isHighlighted.last) == isSelected
      expect(view.layers(withColor: .green).count) == (isSelected ? 1 : 0)
      expect(view.layers(withColor: .black).count) == (isSelected ? 0 : 1)

      // then: the highlight covers the row with its separator
      expect(view.layers(withColor: .red).map(\.bounds.size)) == (isSelected ? [CGSize(width: 320, height: 80)] : [])
    }
  }

  func test_highlight_fades() throws {
    // given: a highlighted row in a window
    let host = try RowHost(ListRow(id: "a", title: "Title", accessory: .arrow) {}, isSelected: true)
    defer { host.window.close() }
    let label = try host.view.labels.first.unwrap()

    // when: the highlight ends
    host.isSelected = false
    host.refresh()

    // then: the highlight fades out, while the same label and mark fade to their own colors
    expect(try host.view.highlightLayers.first.unwrap().isFadingOut) == true
    expect(host.view.labels) == [label]
    expect(host.view.textColors) == [.black]
    expect(label.isFading) == true
    expect(host.view.markLayers.first?.animation(forKey: "fillColor") == nil) == false
    expect(host.view.highlightLayers.isEmpty).toEventually(beEqual(to: true))

    // when: the row is highlighted
    host.isSelected = true
    host.refresh()

    // then: it shows at once
    expect(host.view.highlightLayers.first?.isFadingOut) == false
    expect(host.view.textColors) == [.white]
    expect(host.view.markLayers.first?.animation(forKey: "fillColor") == nil) == true
  }

  func test_highlight_againDuringFade() throws {
    // given: a row whose highlight fades out
    let host = try RowHost(ListRow(id: "a", title: "Title", accessory: .arrow) {}, isSelected: true)
    defer { host.window.close() }
    host.isSelected = false
    host.refresh()

    // when: it's highlighted again
    host.isSelected = true
    host.refresh()

    // then: there is one highlight, which shows in full at once
    expect(host.view.highlightLayers.count) == 1
    expect(host.view.highlightLayers.first?.isFadingOut) == false
    expect(host.view.highlightLayers.first?.opacity) == 1
    expect(host.view.textColors) == [.white]
    expect(host.view.markLayers.first?.fillColor) == Color.white.cgColor
    expect(host.view.markLayers.first?.animation(forKey: "fillColor") == nil) == true
  }

  func test_changes_dontFade() throws {
    // given: a row that isn't highlighted
    func makeRow(_ title: String, height: CGFloat) -> ListRow {
      ListRow(id: "a", content: { _ in LabelNode(title).frame(width: .flexible, height: height) }, action: {})
    }
    let host = try RowHost(makeRow("Off", height: 60), isSelected: false)
    defer { host.window.close() }
    let label = try host.view.labels.first.unwrap()

    // when: its text and its height change
    host.row = makeRow("On", height: 100)
    host.refresh()

    // then: the change shows at once
    expect(host.view.labels) == [label]
    expect(label.attributedString.string) == "On"
    expect(host.button.bounds.height) == 100
    expect(label.hasAnimations) == false
  }

  func test_changes_asHighlightEnds() throws {
    // given: a highlighted row
    let host = try RowHost(ListRow(id: "a", title: "Title", detail: "Off") {}, isSelected: true)
    defer { host.window.close() }
    let detail = try host.view.labels.last.unwrap()

    // when: its text changes as its highlight ends
    host.row = ListRow(id: "a", title: "Title", detail: "A longer text") {}
    host.isSelected = false
    host.refresh()

    // then: the texts take their new frames at once, and only fade
    expect(detail.attributedString.string) == "A longer text"
    for label in host.view.labels {
      expect(label.isFading) == true
      expect(label.layer()?.animationKeys()) == [kCATransition]
    }
    expect(host.view.highlightLayers.first?.isFadingOut) == true
  }

  func test_reuse_duringFade() throws {
    // given: a row whose highlight fades out
    let host = try RowHost(ListRow(id: "a", title: "A", accessory: .arrow) {}, isSelected: true)
    defer { host.window.close() }
    host.view.renderablePool = RenderablePool()
    host.isSelected = false
    host.refresh()
    expect(host.view.highlightLayers.first?.isFadingOut) == true

    // when: another row takes its button
    host.row = ListRow(id: "b", title: "B", accessory: .arrow) {}
    host.refresh()

    // then: nothing of the fade is left
    expect(host.view.listButtons) == [host.button]
    expect(host.view.labels.map(\.attributedString.string)) == ["B"]
    expect(host.view.labels.first?.isFading) == false
    expect(host.view.markLayers.count) == 1
    expect(host.view.markLayers.first?.animationKeys()) == nil
    expect(host.view.highlightLayers.filter { $0.isFadingOut || !$0.isTransparent }) == []
    expect(host.view.highlightLayers).toEventually(beEqual(to: []))
  }

  func test_reuse_duringFade_highlightedRow() throws {
    for fadeTime in [0, 0.1] {
      // given: a row whose highlight fades out
      let host = try RowHost(ListRow(id: "a", title: "A", accessory: .arrow) {}, isSelected: true)
      defer { host.window.close() }
      host.view.renderablePool = RenderablePool()
      host.isSelected = false
      host.refresh()
      expect(host.view.highlightLayers.first?.isFadingOut) == true
      wait(timeout: fadeTime)

      // when: a highlighted row takes its button
      host.row = ListRow(id: "b", title: "B", accessory: .arrow) {}
      host.isSelected = true
      host.refresh()

      // then: its highlight shows in full, and stays
      expect(host.view.listButtons) == [host.button]
      for _ in 0 ..< 2 {
        expect(host.view.highlightLayers.map(\.isFadingOut)) == [false]
        expect(host.view.highlightLayers.map(\.isTransparent)) == [false]
        expect(host.view.textColors) == [.white]
        wait(timeout: 0.4)
      }
    }
  }

  func test_heldView() throws {
    // given: a row that shows a view of the app
    let heldView = BaseView(frame: CGRect(x: 0, y: 0, width: 20, height: 20))
    let host = try RowHost(ListRow(id: "a", content: { _ in ViewNode(heldView) }, action: {}), isSelected: false)
    defer { host.window.close() }
    let superview = heldView.superview
    expect(superview == nil) == false

    for isSelected in [true, false, true] {
      // when: the highlight changes, also during its fade
      host.isSelected = isSelected
      host.refresh()

      // then: the view stays where it is
      expect(heldView.superview) === superview
      expect(heldView.frame.size) == CGSize(width: 20, height: 20)
    }
  }

  #if canImport(AppKit)
  func test_press_cancelled() throws {
    // given: a row in a window
    var tapCount = 0
    let host = try RowHost(ListRow(id: "a", title: "Title") { tapCount += 1 }, isSelected: false)
    defer { host.window.close() }

    // when: it's pressed
    host.button.buttonTest.handlePress(with: .began)

    // then: it's highlighted after a moment, without a fade
    expect(host.view.highlightLayers.isEmpty) == true
    expect(host.view.highlightLayers.isEmpty).toEventually(beEqual(to: false))
    expect(host.view.highlightLayers.first?.isFadingOut) == false
    expect(host.view.textColors) == [.white]
    expect(host.view.labels.first?.isFading) == false
    CATransaction.flush()

    // when: the press ends without a tap
    host.button.buttonTest.handlePress(with: .cancelled)

    // then: the highlight and the text fade together
    expect(host.view.highlightLayers.first?.isFadingOut) == true
    expect(host.view.textColors) == [.black]
    expect(host.view.labels.first?.isFading) == true
    expect(host.view.highlightLayers.isEmpty).toEventually(beEqual(to: true))
    expect(tapCount) == 0
  }

  func test_press_cancelledBeforeItShows() throws {
    // given: a row in a window
    let host = try RowHost(ListRow(id: "a", title: "Title", accessory: .arrow) {}, isSelected: false)
    defer { host.window.close() }

    // when: it's pressed, and the press ends as soon as it shows, before the screen updates
    host.button.pressedStateDelay = nil
    host.button.buttonTest.handlePress(with: .began)
    host.button.buttonTest.handlePress(with: .cancelled)

    // then: no highlight flashes, and the mark keeps its color
    expect(host.view.highlightLayers.isEmpty) == true
    let mark = try host.view.markLayers.first.unwrap()
    let animation = mark.animation(forKey: "fillColor") as? CABasicAnimation
    expect(animation.map { $0.fromValue as! CGColor } ?? mark.fillColor) == Color(white: 0.5, alpha: 1).cgColor // swiftlint:disable:this force_cast
  }
  #endif

  func test_noAction() {
    // given: a row without an action
    let view = makeRowView(ListRow(id: "a", title: "Title"))

    // then: it isn't a button
    expect(view.listButtons.isEmpty) == true
  }

  func test_noAction_accessibility() throws {
    // given: a list with a checked row that doesn't take taps
    let listView = ListView(rows: [ListRow(id: "a", title: "Title", detail: "Detail", accessory: .checkmark)])
    listView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    listView.refresh(animated: false)

    // then: its title says that it's selected
    expect(listView.labels.map(\.saysSelected)) == [true, false]

    // when: it's not checked anymore
    listView.setRows([ListRow(id: "a", title: "Title", detail: "Detail")], animated: false)
    listView.refresh(animated: false)

    // then: its title doesn't say so
    expect(listView.labels.map(\.saysSelected)) == [false, false]

    // when: the checked row makes way for another row, which can take over its labels
    listView.setRows([ListRow(id: "a", title: "Title", accessory: .checkmark)], animated: false)
    listView.refresh(animated: false)
    listView.setRows([ListRow(id: "b") { _ in LabelNode("b") }], animated: false)
    listView.refresh(animated: false)

    // then: the new row doesn't say so
    expect(listView.labels.contains { $0.saysSelected }) == false
  }

  func test_accessibility() throws {
    for (accessory, isSelected, saysSelected) in [
      (ListRow.Accessory.arrow, false, false),
      (.arrow, true, true),
      (.checkmark, false, true),
      (.checkmark, true, true),
    ] {
      // given: a row
      let view = makeRowView(ListRow(id: "a", title: "Title", accessory: accessory) {}, isSelected: isSelected)
      let button = try view.listButtons.first.unwrap()

      // then: it's a button with the title, and says when it's selected or checked
      #if canImport(AppKit)
      expect(button.accessibilityRole()) == .button
      expect(button.accessibilityLabel()) == "Title"
      expect(button.isAccessibilitySelected()) == saysSelected
      #endif
      #if canImport(UIKit)
      expect(button.isAccessibilityElement) == true
      expect(button.accessibilityTraits.contains(.button)) == true
      expect(button.accessibilityLabel) == "Title"
      expect(button.accessibilityTraits.contains(.selected)) == saysSelected
      #endif
    }
  }
}

/// Shows a row that changes, in a window.
@MainActor
private final class RowHost {

  var row: ListRow
  var isSelected: Bool

  private(set) var view: ComposeView! // swiftlint:disable:this implicitly_unwrapped_optional
  private(set) var window: RouterTestWindow! // swiftlint:disable:this implicitly_unwrapped_optional
  private(set) var button: ButtonView! // swiftlint:disable:this implicitly_unwrapped_optional

  init(_ row: ListRow, isSelected: Bool) throws {
    self.row = row
    self.isSelected = isSelected
    view = ComposeView { [weak self] in
      if let self {
        self.row.makeNode(isSelected: self.isSelected, listHighlight: .blue, onTap: { [weak self] in self?.row.action?() })
          .frame(width: .flexible, height: self.row.testHeight)
          .fixedId("row-\(self.row.id)")
      }
    }
    window = RouterTestWindow(view: view)
    view.refresh(animated: false)
    button = try view.listButtons.first.unwrap()
    button.refresh(animated: false)
    CATransaction.flush()
  }

  /// Refreshes the row and its button, as a list does.
  func refresh() {
    view.refresh()
    // the button's own refresh waits for its next layout
    button.setNeedsLayout()
    button.layoutIfNeeded()
  }
}

private extension CALayer {

  /// Whether the layer or one around it in the row's button fades.
  var isFadingOut: Bool {
    Swift.sequence(first: self, next: { $0.superlayer }).contains { $0.animation(forKey: "opacity") != nil }
  }

  /// Whether the layer or one around it is fully transparent.
  var isTransparent: Bool {
    Swift.sequence(first: self, next: { $0.superlayer }).contains { $0.opacity == 0 }
  }
}

private extension View {

  /// Whether the view's content fades to a new one.
  var isFading: Bool {
    layer()?.animation(forKey: kCATransition) != nil
  }

  /// Whether VoiceOver says that the view is selected.
  var saysSelected: Bool {
    #if canImport(AppKit)
    return isAccessibilitySelected()
    #endif
    #if canImport(UIKit)
    return accessibilityTraits.contains(.selected)
    #endif
  }

  /// Whether the view has any animations.
  var hasAnimations: Bool {
    layer()?.animationKeys()?.isEmpty == false
  }
}
