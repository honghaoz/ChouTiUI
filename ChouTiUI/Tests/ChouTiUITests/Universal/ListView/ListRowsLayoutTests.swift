//
//  ListRowsLayoutTests.swift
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

#if canImport(UIKit)
import UIKit
#endif
import CoreGraphics

@testable import ComposeUI

import ChouTiTest

@testable import ChouTiUI

@MainActor
class ListRowsLayoutTests: XCTestCase {

  func test_noRows() {
    // given: a layout without rows
    let layout = ListRowsLayout(rows: [])
    layout.measureIfNeeded(width: 320, context: ComposeNodeLayoutContext(scaleFactor: 2))

    // then: it has no height
    expect(layout.height) == 0
    expect(layout.rows(fromY: 0, toY: 480)) == 0 ..< 0
  }

  func test_positions() {
    // given: standard rows around custom rows that are higher and lower than them
    let layout = ListRowsLayout(rows: [
      ListRow(id: "a", title: "a"),
      ListRow(id: "b") { _ in Spacer(height: 100) },
      ListRow(id: "c") { _ in Spacer(height: 20) },
      ListRow(id: "d", title: "d"),
    ])

    // when: measure them
    layout.measureIfNeeded(width: 320, context: ComposeNodeLayoutContext(scaleFactor: 2))

    // then: each starts at the end of the one before it
    expect(layout.height) == 244
    expect((0 ..< 4).map { layout.range(ofRowAt: $0).minY }) == [0, 48, 148, 196]
    expect((0 ..< 4).map { layout.range(ofRowAt: $0).maxY }) == [48, 148, 196, 244]
  }

  func test_rowsInRange() {
    // given: rows with different heights, at 0, 48, 148 and up to 196
    let layout = ListRowsLayout(rows: [
      ListRow(id: "a", title: "a"),
      ListRow(id: "b") { _ in Spacer(height: 100) },
      ListRow(id: "c", title: "c"),
    ])
    layout.measureIfNeeded(width: 320, context: ComposeNodeLayoutContext(scaleFactor: 2))

    for (minY, maxY, expected) in [
      (0, 196, 0 ..< 3),
      (0, 48, 0 ..< 1),
      (0, 48.5, 0 ..< 2),
      (47.5, 48, 0 ..< 1),
      (48, 148, 1 ..< 2),
      (60, 70, 1 ..< 2),
      (147, 149, 1 ..< 3),
      (-100, 10, 0 ..< 1),
      (190, 500, 2 ..< 3),
    ] as [(CGFloat, CGFloat, Range<Int>)] {
      // then: the rows that are at least partly in the range are returned
      expect(layout.rows(fromY: minY, toY: maxY)) == expected
    }

    // then: there are none above the first row and below the last one
    expect(layout.rows(fromY: -100, toY: 0).isEmpty) == true
    expect(layout.rows(fromY: 196, toY: 500).isEmpty) == true
  }

  func test_measuresOnce() {
    // given: a custom row whose height follows its width
    var measureCount = 0
    let layout = ListRowsLayout(rows: [
      ListRow(id: "a") { _ in
        measureCount += 1
        return LabelNode("A text that takes more lines in a narrow row").numberOfLines(0).fixedSize(width: false, height: true)
      },
    ])

    // when: measure it twice for the same width
    layout.measureIfNeeded(width: 1000, context: ComposeNodeLayoutContext(scaleFactor: 2))
    layout.measureIfNeeded(width: 1000, context: ComposeNodeLayoutContext(scaleFactor: 2))

    // then: it's measured once
    expect(measureCount) == 1
    expect(layout.height) == 48

    // when: the width changes
    layout.measureIfNeeded(width: 60, context: ComposeNodeLayoutContext(scaleFactor: 2))

    // then: it's measured again
    expect(measureCount) == 2
    expect(layout.height) > 48
  }

  #if canImport(UIKit)
  func test_textSettings() {
    // given: a measured custom row
    var measureCount = 0
    let layout = ListRowsLayout(rows: [ListRow(id: "a") { _ in
      measureCount += 1
      return Spacer()
    }])
    layout.measureIfNeeded(width: 320, context: makeContext(contentSizeCategory: .large, legibilityWeight: .regular))
    expect(measureCount) == 1

    // when: the text size changes, and then the text weight
    layout.measureIfNeeded(width: 320, context: makeContext(contentSizeCategory: .extraLarge, legibilityWeight: .regular))
    expect(measureCount) == 2
    layout.measureIfNeeded(width: 320, context: makeContext(contentSizeCategory: .extraLarge, legibilityWeight: .bold))

    // then: it's measured again for each
    expect(measureCount) == 3
  }

  private func makeContext(contentSizeCategory: UIContentSizeCategory, legibilityWeight: UILegibilityWeight) -> ComposeNodeLayoutContext {
    ComposeNodeLayoutContext(
      scaleFactor: 2,
      contentSizeCategory: contentSizeCategory,
      legibilityWeight: legibilityWeight,
      contentEvaluation: ContentEvaluation()
    )
  }
  #endif
}
