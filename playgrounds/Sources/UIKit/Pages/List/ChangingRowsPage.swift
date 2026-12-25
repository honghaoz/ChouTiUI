//
//  ChangingRowsPage.swift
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

#if os(iOS)

import UIKit

import ComposeUI

import ChouTiUI

/// Rows that are added, removed and shuffled, on tap or all the time.
final class ChangingRowsPage: ListPage {

  /// A choice for the transition of the added and removed rows.
  private struct TransitionChoice {

    let title: String
    let transition: RenderableTransition
  }

  private static let slideTransition = RenderableTransition.slide(from: .left, to: .right, timing: .easeInEaseOut(duration: 0.3))

  private let transitionChoices = [
    TransitionChoice(title: "Fade", transition: .opacity()),
    TransitionChoice(title: "Slide", transition: ChangingRowsPage.slideTransition),
    TransitionChoice(title: "Scale", transition: .scale(timing: .easeInEaseOut(duration: 0.3))),
    TransitionChoice(title: "None", transition: .none),
  ]

  private var transitionIndex = 0

  private let toolbar = Toolbar()

  private var nextNumber = 1

  /// Changes the rows again and again, also during a scroll.
  private var changeTimer: Timer?

  init(router: Router) {
    super.init(title: "Changing Rows", router: router)

    listView.rows = (0 ..< 40).map { _ in makeRow() }
    listView.contentInset.bottom = Toolbar.defaultHeight
    addSubview(toolbar)
    updateItems()

    viewAppearance.observe { [weak self] appearance in
      if !appearance.isAppearing {
        self?.stopChanges()
      }
    }.store(in: bindingObservationStorage)
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    let height = Toolbar.defaultHeight
    toolbar.frame = CGRect(x: 0, y: bounds.height - height, width: bounds.width, height: height)
  }

  private func updateItems() {
    navigationTrailingBarButtonItems = [
      changeTimer == nil
        ? .title("Start", action: { [weak self] in self?.startChanges() })
        : .title("Stop", action: { [weak self] in self?.stopChanges() }),
    ]
    toolbar.items = [
      .button(.title("Add", action: { [weak self] in self?.addRow() })),
      .button(.title("Remove", action: { [weak self] in self?.removeRow() })),
      .button(.title("Shuffle", action: { [weak self] in self?.listView.rows.shuffle() })),
      .flexibleSpace,
      .button(.title(transitionChoices[transitionIndex].title, action: { [weak self] in self?.showNextTransition() })),
    ]
  }

  private func showNextTransition() {
    transitionIndex = (transitionIndex + 1) % transitionChoices.count
    listView.rowTransition = transitionChoices[transitionIndex].transition
    updateItems()
  }

  // MARK: - Changes

  private func startChanges() {
    let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
      self?.addRow()
      self?.removeRow()
    }
    RunLoop.main.add(timer, forMode: .common)
    changeTimer = timer
    updateItems()
  }

  private func stopChanges() {
    changeTimer?.invalidate()
    changeTimer = nil
    updateItems()
  }

  private func addRow() {
    listView.rows.insert(makeRow(isNew: true), at: indicesNearView.randomElement() ?? 0)
  }

  private func removeRow() {
    if let index = indicesNearView.randomElement(), index < listView.rows.count {
      listView.rows.remove(at: index)
    }
  }

  /// The indices of the visible rows and of a few above them, up to the number of rows.
  private var indicesNearView: Range<Int> {
    let rowCount = listView.rows.count
    let rowHeight: CGFloat = 48
    let firstVisibleRow = Int((listView.contentOffset.y + listView.contentInset.top) / rowHeight)
    let visibleRowCount = Int(listView.bounds.height / rowHeight)
    let start = min(max(firstVisibleRow - 5, 0), rowCount)
    return start ..< min(max(firstVisibleRow, 0) + visibleRowCount, rowCount) + 1
  }

  private func makeRow(isNew: Bool = false) -> ListRow {
    defer { nextNumber += 1 }
    let title = "Row \(nextNumber)"
    // some of the added rows have their own transition
    let slides = isNew && nextNumber.isMultiple(of: 3)
    let row = ListRow(id: title, title: title, detail: slides ? "Always Slides" : isNew ? "New" : nil, accessory: .arrow) { [weak self] in
      self?.pushDetail(title)
    }
    return slides ? row.transition(Self.slideTransition) : row
  }
}

#endif
