//
//  ToolbarDemoPage.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/12/26.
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

#if os(iOS)

import UIKit

import ComposeUI

import ChouTiUI

/// A page with a toolbar at its bottom, under the navigation bar, that switches between sets of toolbar items.
final class ToolbarDemoPage: BaseView, NavigationPageType {

  private let toolbar = Toolbar()

  private let itemSets: [[Toolbar.Item]]

  private var itemSetIndex = 0

  init() {
    itemSets = Self.makeItemSets()

    super.init(frame: .zero)

    navigationTitle = "Toolbar"
    navigationTrailingBarButtonItems = [
      .title("Edit", action: { print("edit") }),
    ]

    let pageView = RouterDemoPageView(title: "Toolbar", color: .systemTeal, buttons: [
      RouterDemoPageView.Button("Next Items", action: { [weak self] in self?.showNextItems() }),
    ])
    addSubview(pageView)
    pageView.makeFullSizeInSuperView()

    toolbar.items = itemSets[itemSetIndex]
    addSubview(toolbar)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    let height = Toolbar.defaultHeight + safeAreaInsets.bottom
    toolbar.frame = CGRect(x: 0, y: bounds.height - height, width: bounds.width, height: height)
  }

  private func showNextItems() {
    itemSetIndex = (itemSetIndex + 1) % itemSets.count
    toolbar.items = itemSets[itemSetIndex]
  }

  /// Makes the sets of items that the page switches between.
  ///
  /// - Returns: The sets: buttons at both ends, shapes spread out, fixed spaces between titles, and one button in the
  ///   center.
  private static func makeItemSets() -> [[Toolbar.Item]] {
    [
      [
        .button(.title("Edit", action: { print("edit") })),
        .flexibleSpace,
        .button(.title("Done", action: { print("done") })),
      ],
      [
        .flexibleSpace,
        .button(.shape(Circle().inset(by: 8), accessibilityLabel: "Circle", action: { print("circle") })),
        .flexibleSpace,
        .button(.shape(Rectangle(cornerRadius: 2).inset(by: 9), accessibilityLabel: "Square", action: { print("square") })),
        .flexibleSpace,
        .button(.shape(Circle().inset(by: 8), style: .bordered, accessibilityLabel: "Bordered", action: { print("bordered") })),
        .flexibleSpace,
      ],
      [
        .button(.title("Reply", style: .borderless, action: { print("reply") })),
        .fixedSpace(16),
        .button(.title("Forward", style: .borderless, action: { print("forward") })),
        .flexibleSpace,
        .button(.title("Delete", action: { print("delete") })),
      ],
      [
        .flexibleSpace,
        .button(.title("Share", action: { print("share") })),
        .flexibleSpace,
      ],
    ]
  }
}

#endif
