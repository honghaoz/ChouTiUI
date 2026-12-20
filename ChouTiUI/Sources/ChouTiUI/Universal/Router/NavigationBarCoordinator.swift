//
//  NavigationBarCoordinator.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/19/26.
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

import ChouTi

/// Keeps a navigation bar in sync with the top two pages of a stack.
///
/// The top page's `navigationBarContent` gives the bar its title and buttons, and the previous page's title goes in the
/// back button. Each page shows the bar's shadow over its top while its own content has one, so the shadow slides along
/// with the page.
///
/// Only the bindings of the pages that it shows last are observed: a page that moves to another place, or leaves the top
/// two, no longer changes the bar or its shadow.
@MainActor
final class NavigationBarCoordinator {

  /// The bar that shows the content.
  private let bar: NavigationBar

  /// Observe the content of the top page, and of the previous page.
  private var observations: [BindingObservation] = []

  /// Initialize a coordinator.
  ///
  /// - Parameter bar: The bar that shows the content.
  init(bar: NavigationBar) {
    self.bar = bar
  }

  /// Shows the content of the top two pages of a stack, and follows its changes.
  ///
  /// Call it after the bar has its frame, so the shadow over the pages is as tall as the bar.
  ///
  /// - Parameters:
  ///   - top: The slot of the top page.
  ///   - previous: The slot of the page under it, or `nil` for the first page, which has no back button.
  ///   - transition: How the bar goes to the content.
  func show(top: PageSlot, previous: PageSlot?, transition: NavigationBar.Transition) {
    let content = barContent(of: top)
    let previousContent = previous.flatMap { barContent(of: $0) }
    let backTitle = previous.map { _ in previousContent?.value.title ?? "" }
    let shownContent = content?.value ?? NavigationBarContent()
    bar.show(shownContent, of: top.page, backTitle: backTitle, transition: transition)
    showShadow(shownContent, over: top)
    if let previous, let previousContent {
      showShadow(previousContent.value, over: previous)
    }
    observations = [
      content?.observe { [weak self, weak top] content in
        guard let self else {
          return
        }
        bar.update(content)
        if let top {
          showShadow(content, over: top)
        }
      },
      previousContent?.observe { [weak self, weak previous] content in
        guard let self else {
          return
        }
        bar.update(backTitle: content.title)
        if let previous {
          showShadow(content, over: previous)
        }
      },
    ].compactMap { $0 }
  }

  /// Shows the bar's shadow over the top of a page while the page's content has one.
  ///
  /// - Parameters:
  ///   - content: The page's content.
  ///   - slot: The page's slot.
  private func showShadow(_ content: NavigationBarContent, over slot: PageSlot) {
    slot.hostView.barShadowHeight = content.hasShadow ? bar.frame.height : nil
  }

  /// The bar content of a slot's page.
  ///
  /// - Parameter slot: The slot.
  /// - Returns: The bar content, or `nil` if the page isn't a navigation page.
  private func barContent(of slot: PageSlot) -> Binding<NavigationBarContent>? {
    (slot.page as? NavigationPageType)?.navigationBarContent
  }
}
