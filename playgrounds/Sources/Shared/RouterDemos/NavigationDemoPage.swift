//
//  NavigationDemoPage.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/4/26.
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
#endif
import Foundation

import ChouTi
import ComposeUI

import ChouTiUI

/// A page that pushes and pops pages with a `Router` on a `NavigationView`, from its buttons and its navigation bar.
final class NavigationDemoPage: BaseView, NavigationPageType {

  private weak var router: Router?

  private let depth: Int

  /// The title of the page, without the swipe back state.
  private let title: String

  #if os(iOS)
  /// A row of tiles wider than the page, to try a swipe back over a sideways scroll view.
  private let scrollView = UIScrollView()

  /// The view between the bar and the tiles, which scrolls if its buttons don't fit, such as in landscape.
  private var pageView: RouterDemoPageView?
  #endif

  init(title: String, color: Color, depth: Int = 0, router: Router) {
    self.depth = depth
    self.title = title
    self.router = router

    super.init(frame: .zero)

    navigationTitle = title
    // every other page starts without the bar's shadow, so pushes and pops show the shadow moving with its page
    navigationBarHasShadow = depth.isMultiple(of: 2)
    navigationTrailingBarButtonItems = [
      .title("Push", keyEquivalents: Constants.pushKeyEquivalents, action: { [weak self] in self?.push() }),
    ]

    let pageView = RouterDemoPageView(title: title, color: color, buttons: [
      RouterDemoPageView.Button("Push", action: { [weak self] in self?.push() }),
      RouterDemoPageView.Button("Pop", isEnabled: depth > 0, action: { [weak self] in self?.pop() }),
      RouterDemoPageView.Button("Title View", action: { [weak self] in self?.toggleTitleView() }),
      RouterDemoPageView.Button("Shadow", action: { [weak self] in self?.navigationBarHasShadow.toggle() }),
    ] + Self.swipeBackButtons(page: self))
    addSubview(pageView)

    #if os(iOS)
    self.pageView = pageView
    backgroundColor = color
    updateTitle()

    for index in 0 ..< Constants.tileCount {
      let tile = UILabel(frame: CGRect(x: CGFloat(index) * Constants.tileSize, y: 0, width: Constants.tileSize, height: Constants.tileSize))
      tile.text = "\(index + 1)"
      tile.textAlignment = .center
      tile.backgroundColor = UIColor.white.withAlphaComponent(index.isMultiple(of: 2) ? 0.5 : 0.25)
      scrollView.addSubview(tile)
    }
    scrollView.contentSize = CGSize(width: CGFloat(Constants.tileCount) * Constants.tileSize, height: Constants.tileSize)
    addSubview(scrollView)
    #else
    pageView.makeFullSizeInSuperView()
    #endif
  }

  #if os(iOS)
  override func layoutSubviews() {
    super.layoutSubviews()

    let scrollViewY = bounds.height - Constants.tileSize - Constants.scrollViewBottomInset
    scrollView.frame = CGRect(x: 0, y: scrollViewY, width: bounds.width, height: Constants.tileSize)
    let pageViewY = NavigationBar.defaultHeight
    pageView?.frame = CGRect(x: 0, y: pageViewY, width: bounds.width, height: scrollViewY - pageViewY)
  }
  #endif

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  private func push() {
    guard let router else {
      return
    }
    let page = NavigationDemoPage(title: "Page \(depth + 1)", color: RouterDemoPageView.color(depth: depth), depth: depth + 1, router: router)
    router.push(page)
  }

  private func pop() {
    router?.pop()
  }

  /// The buttons that change the swipe back, on iOS.
  ///
  /// - Parameter page: The page.
  /// - Returns: The buttons.
  private static func swipeBackButtons(page: NavigationDemoPage) -> [RouterDemoPageView.Button] {
    #if os(iOS)
    return [
      RouterDemoPageView.Button("Swipe Back", action: { [weak page] in page?.toggleSwipeBack() }),
      RouterDemoPageView.Button("Full Swipe", action: { [weak page] in page?.toggleFullSwipe() }),
    ]
    #else
    return []
    #endif
  }

  #if os(iOS)
  /// Turns the swipe back from this page off, or on again.
  private func toggleSwipeBack() {
    navigationCanSwipeBack.toggle()
    updateTitle()
  }

  /// Lets a swipe back start anywhere on a page, or only at its left edge again. It changes all pages.
  private func toggleFullSwipe() {
    if let navigationView = router?.navigationView as? NavigationView {
      navigationView.swipeBack = navigationView.swipeBack == .full ? .edge : .full
      // the back button shows the title of the page below
      navigationView.pages.forEach { ($0 as? NavigationDemoPage)?.updateTitle() }
    }
  }

  /// Shows how the user can swipe back in the title.
  private func updateTitle() {
    if !navigationCanSwipeBack {
      navigationTitle = "\(title) (No Swipe)"
    } else if (router?.navigationView as? NavigationView)?.swipeBack == .full {
      navigationTitle = "\(title) (Full Swipe)"
    } else {
      navigationTitle = title
    }
  }
  #endif

  /// Shows a title view instead of the title, or the title again.
  private func toggleTitleView() {
    if navigationTitleView == nil {
      navigationTitleView = NavigationBarTitleView {
        LabelNode("Title View")
          .textColor(.white)
          .fixedSize()
          .frame(width: .flexible, height: 30)
          .background { ColorNode(.systemBlue) }
          .cornerRadius(6)
      }
    } else {
      navigationTitleView = nil
    }
  }

  // MARK: - Constants

  private enum Constants {

    #if canImport(AppKit)
    /// The right arrow key pushes a page, as the left arrow key pops it.
    static let pushKeyEquivalents: [KeyEquivalent] = [.rightArrow]
    #else
    static let pushKeyEquivalents: [KeyEquivalent] = []
    #endif

    #if os(iOS)
    /// The number of tiles in the scroll view.
    static let tileCount = 10

    /// The width and the height of a tile.
    static let tileSize: CGFloat = 80

    /// The distance from the scroll view to the bottom of the page.
    static let scrollViewBottomInset: CGFloat = 20
    #endif
  }
}
