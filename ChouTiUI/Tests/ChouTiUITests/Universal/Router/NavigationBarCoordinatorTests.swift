//
//  NavigationBarCoordinatorTests.swift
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

import ComposeUI
@testable import ChouTi

import ChouTiTest

@testable import ChouTiUI

@MainActor
class NavigationBarCoordinatorTests: XCTestCase {

  // MARK: - Show

  func test_show_firstPage() {
    // given: a bar, and the first page of a stack
    let (bar, coordinator) = makeCoordinator()
    let a = PageSlot(page: OwnContentPage(title: "A"), cornerRadius: 0)

    // when: show it
    coordinator.show(top: a, previous: nil, transition: .none)

    // then: the bar shows its title without a back button, and the page shows the bar's shadow
    expect(bar.itemsViews.map(\.pageView)) == [a.page]
    expect(bar.itemsViews.first?.shownTexts).toEventually(beEqual(to: ["A"]))
    expect(a.hostView.barShadowHeight) == bar.frame.height
  }

  func test_show_previousPageWithoutTitle() {
    // given: a bar, and a page over a page without a title
    let (bar, coordinator) = makeCoordinator()
    let a = PageSlot(page: OwnContentPage(title: ""), cornerRadius: 0)
    let b = PageSlot(page: OwnContentPage(title: "B"), cornerRadius: 0)

    // when: show them
    coordinator.show(top: b, previous: a, transition: .none)

    // then: the bar has a back button, with a short title
    expect(bar.itemsViews.first?.shownTexts).toEventually(beEqual(to: ["Back", "B"]))
  }

  func test_show_shadows() {
    // given: a bar, and a page without a shadow over a page with one
    let (bar, coordinator) = makeCoordinator()
    let aPage = OwnContentPage(title: "A")
    let bPage = OwnContentPage(title: "B")
    bPage.navigationBarContent.value.hasShadow = false
    let a = PageSlot(page: aPage, cornerRadius: 0)
    let b = PageSlot(page: bPage, cornerRadius: 0)

    // when: show them
    coordinator.show(top: b, previous: a, transition: .none)

    // then: each page shows the shadow by its own content
    expect(b.hostView.barShadowHeight) == nil
    expect(a.hostView.barShadowHeight) == bar.frame.height

    // when: both change their shadows
    aPage.navigationBarContent.value.hasShadow = false
    bPage.navigationBarContent.value.hasShadow = true

    // then: each page's shadow follows its own content
    expect(b.hostView.barShadowHeight) == bar.frame.height
    expect(a.hostView.barShadowHeight) == nil
  }

  // MARK: - Observations

  func test_show_replacedBinding() {
    // given: a bar that shows B over A
    let (bar, coordinator) = makeCoordinator()
    let (aPage, bPage, cPage) = (OwnContentPage(title: "A"), OwnContentPage(title: "B"), OwnContentPage(title: "C"))
    let (a, b, c) = (PageSlot(page: aPage, cornerRadius: 0), PageSlot(page: bPage, cornerRadius: 0), PageSlot(page: cPage, cornerRadius: 0))
    coordinator.show(top: b, previous: a, transition: .none)
    let oldBinding = bPage.navigationBarContent

    // when: B replaces its binding, and C is shown over it
    bPage.navigationBarContent = Binding(wrappedValue: NavigationBarContent(title: "B2"))
    coordinator.show(top: c, previous: b, transition: .none)

    // then: the bar shows C, with B's new title in the back button
    expect(bar.itemsViews.last?.pageView) === cPage
    expect(bar.itemsViews.last?.shownTexts).toEventually(beEqual(to: ["B2", "C"]))

    // when: B's old binding and A's content change, and the bar lays out
    oldBinding.value = NavigationBarContent(title: "Old", hasShadow: false)
    aPage.navigationBarContent.value = NavigationBarContent(title: "A2", hasShadow: false)
    bar.layoutIfNeeded()

    // then: neither changes the bar or the shadows of B and C
    expect(bar.itemsViews.last?.shownTexts).toEventually(beEqual(to: ["B2", "C"]))
    expect(b.hostView.barShadowHeight) == bar.frame.height
    expect(c.hostView.barShadowHeight) == bar.frame.height

    // when: B's new binding changes, and the bar lays out
    bPage.navigationBarContent.value = NavigationBarContent(title: "B3", hasShadow: false)
    bar.layoutIfNeeded()

    // then: the back button and B's shadow follow it, and C keeps its own
    expect(bar.itemsViews.last?.shownTexts).toEventually(beEqual(to: ["B3", "C"]))
    expect(b.hostView.barShadowHeight) == nil
    expect(c.hostView.barShadowHeight) == bar.frame.height
  }

  func test_show_pageMovesToTop() {
    // given: a bar that shows C over B
    let (bar, coordinator) = makeCoordinator()
    let (aPage, bPage, cPage) = (OwnContentPage(title: "A"), OwnContentPage(title: "B"), OwnContentPage(title: "C"))
    let (a, b, c) = (PageSlot(page: aPage, cornerRadius: 0), PageSlot(page: bPage, cornerRadius: 0), PageSlot(page: cPage, cornerRadius: 0))
    coordinator.show(top: c, previous: b, transition: .none)

    // when: B comes back to the top, over A, C's content changes, and the bar lays out
    coordinator.show(top: b, previous: a, transition: .none)
    cPage.navigationBarContent.value = NavigationBarContent(title: "C2", hasShadow: false)
    bar.layoutIfNeeded()

    // then: the bar shows B, and C's change goes nowhere
    expect(bar.itemsViews.last?.shownTexts).toEventually(beEqual(to: ["A", "B"]))
    expect(c.hostView.barShadowHeight) == bar.frame.height

    // when: B's title changes, and the bar lays out
    bPage.navigationTitle = "B2"
    bar.layoutIfNeeded()

    // then: the bar shows it as the title, not in the back button
    expect(bar.itemsViews.last?.shownTexts).toEventually(beEqual(to: ["A", "B2"]))
  }

  // MARK: - Lifetime

  func test_lifetime() {
    // given: a coordinator that shows B over A, whose bindings the test keeps
    let bar = NavigationBar()
    bar.frame = CGRect(x: 0, y: 0, width: 320, height: NavigationBar.defaultHeight)
    weak var weakCoordinator: NavigationBarCoordinator?
    var weakSlots: [WeakBox<PageSlot>] = []
    var weakPages: [WeakBox<View>] = []
    var bindings: [Binding<NavigationBarContent>] = []
    autoreleasepool {
      let coordinator = NavigationBarCoordinator(bar: bar)
      weakCoordinator = coordinator
      let (aPage, bPage) = (OwnContentPage(title: "A"), OwnContentPage(title: "B"))
      bindings = [aPage.navigationBarContent, bPage.navigationBarContent]
      let (a, b) = (PageSlot(page: aPage, cornerRadius: 0), PageSlot(page: bPage, cornerRadius: 0))
      weakSlots = [WeakBox(a), WeakBox(b)]
      weakPages = [WeakBox(aPage), WeakBox(bPage)]
      coordinator.show(top: b, previous: a, transition: .none)

      // when: let the coordinator go
    }

    withExtendedLifetime(bindings) {
      // then: the coordinator, the slots and the pages go away, while the bindings stay
      expect(weakCoordinator) == nil
      expect(weakSlots.map { $0.object == nil }) == [true, true]
      expect(weakPages.map { $0.object == nil }) == [true, true]
    }
  }

  func test_removedPageReleasedWhileCoordinatorAlive() {
    // given: a coordinator that shows A
    let (bar, coordinator) = makeCoordinator()
    let aPage = OwnContentPage(title: "A")
    let a = PageSlot(page: aPage, cornerRadius: 0)
    weak var weakSlot: PageSlot?
    weak var weakPage: View?
    var bBinding: Binding<NavigationBarContent>?
    autoreleasepool {
      // when: show B over A, keep B's binding, then show A alone
      let bPage = OwnContentPage(title: "B")
      let b = PageSlot(page: bPage, cornerRadius: 0)
      weakSlot = b
      weakPage = bPage
      bBinding = bPage.navigationBarContent
      coordinator.show(top: b, previous: a, transition: .none)
      coordinator.show(top: a, previous: nil, transition: .none)
    }

    withExtendedLifetime(coordinator) {
      // then: B's slot and page go away while the coordinator stays
      expect(weakSlot) == nil
      expect(weakPage) == nil

      // when: B's kept binding changes, and the bar lays out
      bBinding?.value.title = "B2"
      bar.layoutIfNeeded()

      // then: the bar still shows A
      expect(bar.itemsViews.last?.shownTexts).toEventually(beEqual(to: ["A"]))

      // when: A's title changes, and the bar lays out
      aPage.navigationTitle = "A2"
      bar.layoutIfNeeded()

      // then: the bar shows it
      expect(bar.itemsViews.last?.shownTexts).toEventually(beEqual(to: ["A2"]))
    }
  }

  // MARK: - Helpers

  /// Makes a coordinator of a bar that has its frame.
  ///
  /// - Returns: The bar, and the coordinator.
  private func makeCoordinator() -> (bar: NavigationBar, coordinator: NavigationBarCoordinator) {
    let bar = NavigationBar()
    bar.frame = CGRect(x: 0, y: 0, width: 320, height: NavigationBar.defaultHeight)
    return (bar, NavigationBarCoordinator(bar: bar))
  }
}

/// A page that keeps its own bar content, which it can replace.
private final class OwnContentPage: BaseView, NavigationPageType {

  var navigationBarContent: Binding<NavigationBarContent>

  init(title: String) {
    navigationBarContent = Binding(wrappedValue: NavigationBarContent(title: title))
    super.init(frame: .zero)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }
}
