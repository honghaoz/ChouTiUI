//
//  ListRowTests.swift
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
class ListRowTests: XCTestCase {

  func test_texts() {
    // given: a row with all texts
    let row = ListRow(id: "a", title: "Title", subtitle: "Subtitle", detail: "Detail")

    // then: VoiceOver reads all of them, and the row doesn't take taps
    expect(row.id) == "a"
    expect(row.accessibilityLabel) == "Title, Subtitle, Detail"
    expect(row.action == nil) == true
  }

  func test_texts_empty() {
    // given: a row with empty texts
    let row = ListRow(id: "a", title: "Title", subtitle: "", detail: "")

    // then: it shows and reads only its title
    expect(makeRowView(row).labels.map(\.attributedString.string)) == ["Title"]
    expect(row.accessibilityLabel) == "Title"
  }

  func test_action() {
    // given: a row with an action
    var tapCount = 0
    let row = ListRow(id: "a", title: "Title") { tapCount += 1 }

    // when: call the action
    row.action?()

    // then: it's the row's block
    expect(row.accessibilityLabel) == "Title"
    expect(tapCount) == 1
  }

  func test_isChecked() {
    expect(ListRow(id: "a", title: "Title").isChecked) == false
    expect(ListRow(id: "a", title: "Title", accessory: .arrow).isChecked) == false
    expect(ListRow(id: "a", title: "Title", accessory: .checkmark).isChecked) == true
    expect(ListRow(id: "a") { _ in Spacer() }.isChecked) == false
  }

  func test_custom() {
    // given: a row with only custom content
    let row = ListRow(id: "a") { _ in Spacer() }

    // then: the block is the content, not an action
    expect(row.accessibilityLabel) == nil
    expect(row.action == nil) == true
  }

  func test_custom_action() {
    // given: a row with custom content and an action
    var tapCount = 0
    let row = ListRow(id: "a", accessibilityLabel: "Label") { _ in Spacer() } action: { tapCount += 1 }

    // when: its action is called
    row.action?()

    // then: the last block is the action
    expect(row.accessibilityLabel) == "Label"
    expect(tapCount) == 1
  }

  func test_custom_isHighlighted() {
    // given: a row with custom content
    var isHighlighted: [Bool] = []
    let row = ListRow(id: "a") {
      isHighlighted.append($0)
      return Spacer()
    }

    // when: make the content without and with a highlight, also one that shows nothing
    _ = row.content(nil)
    _ = row.content(.blue)
    _ = row.content(.off)

    // then: the block is told
    expect(isHighlighted) == [false, true, true]
  }

  func test_highlight() {
    // then: a row has a highlight only if it's set
    expect(ListRow(id: "a", title: "Title").highlight == nil) == true
    expect(ListRow(id: "a", title: "Title", highlight: .off).highlight == nil) == false
    expect(ListRow(id: "a") { _ in Spacer() }.highlight == nil) == true
    expect(ListRow(id: "a", highlight: .off) { _ in Spacer() }.highlight == nil) == false
  }

  func test_reuseId() {
    // given: a row with texts and one with custom content
    let textRow = ListRow(id: "a", title: "Title")
    let customRow = ListRow(id: "a") { _ in Spacer() }

    // then: only the one with texts has a reuse id
    expect(textRow.reuseId == nil) == false
    expect(customRow.reuseId) == nil

    for row in [textRow, customRow] {
      // when: it gets a reuse id
      let newRow = row.reuseId("message")

      // then: only rows with the same id share it
      expect(newRow.reuseId == nil) == false
      expect(newRow.reuseId) == customRow.reuseId("message").reuseId
      expect(newRow.reuseId) != customRow.reuseId("photo").reuseId
      expect(newRow.reuseId) != textRow.reuseId
    }
  }

  func test_transition() {
    // given: a row with texts and one with custom content
    let rows = [ListRow(id: "a", title: "Title", highlight: .off) {}, ListRow(id: "a", highlight: .off) { _ in Spacer() } action: {}]
    for row in rows {
      // when: it gets a transition, also one that doesn't animate
      let fadingRow = row.transition(.opacity())
      let stillRow = fadingRow.transition(.none)

      // then: the new row has it, and is the same otherwise
      expect(row.transition == nil) == true
      expect(fadingRow.transition?.insert == nil) == false
      expect(fadingRow.transition?.remove == nil) == false
      expect(stillRow.transition == nil) == false
      expect(stillRow.transition?.insert == nil) == true
      expect(stillRow.transition?.remove == nil) == true
      expect(fadingRow.id) == row.id
      expect(fadingRow.highlight == nil) == false
      expect(fadingRow.action == nil) == false
      expect(fadingRow.fixedHeight) == row.fixedHeight
    }
  }
}
