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

  func test_heights() {
    // given: standard rows around custom rows that are higher and lower than them
    let layout = ListRowsLayout(rows: [
      ListRow(id: "a", title: "a"),
      ListRow(id: "b") { _ in Spacer(height: 100) },
      ListRow(id: "c") { _ in Spacer(height: 20) },
      ListRow(id: "d", title: "d"),
    ])

    // when: measure them
    let positions = layout.positions(width: 320, context: ComposeNodeLayoutContext(scaleFactor: 2))

    // then: a row is at least as high as a standard one
    expect((0 ..< 4).map { positions.range(ofRowAt: $0).maxY }) == [48, 148, 196, 244]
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
    let context = ComposeNodeLayoutContext(scaleFactor: 2)

    // when: measure it for two widths in turn, as with a scroll bar that takes space
    let widePositions = layout.positions(width: 1000, context: context)
    let narrowPositions = layout.positions(width: 60, context: context)

    // then: it's measured once for each
    expect(layout.positions(width: 1000, context: context)) === widePositions
    expect(layout.positions(width: 60, context: context)) === narrowPositions
    expect(measureCount) == 2
    expect(widePositions.height) == 48
    expect(narrowPositions.height) > 48

    // when: the wide measurement is used again, and then it's measured for a third width
    _ = layout.positions(width: 1000, context: context)
    _ = layout.positions(width: 200, context: context)

    // then: the last two used measurements are kept
    expect(layout.positions(width: 1000, context: context)) === widePositions
    expect(measureCount) == 3
    expect(layout.positions(width: 60, context: context)) !== narrowPositions
    expect(measureCount) == 4
  }

  #if canImport(UIKit)
  func test_textSettings() {
    // given: a measured custom row
    var measureCount = 0
    let layout = ListRowsLayout(rows: [ListRow(id: "a") { _ in
      measureCount += 1
      return Spacer()
    }])
    _ = layout.positions(width: 320, context: makeContext(contentSizeCategory: .large, legibilityWeight: .regular))
    expect(measureCount) == 1

    // when: the text size changes, and then the text weight
    _ = layout.positions(width: 320, context: makeContext(contentSizeCategory: .extraLarge, legibilityWeight: .regular))
    expect(measureCount) == 2
    _ = layout.positions(width: 320, context: makeContext(contentSizeCategory: .extraLarge, legibilityWeight: .bold))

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
