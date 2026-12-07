//
//  PresentingView.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/2/26.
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi

/// A presenting view that slides a page up over the current one, and slides it down to dismiss it.
///
/// Presentations and dismissals can overlap, and a page turns around in place when it is dismissed while it still slides
/// up, or presented again while it still slides down.
///
/// Only the pages that can be seen are in the view. A covered page leaves the view once the page over it is in place.
public final class PresentingView: BaseView, PresentingViewType {

  private let rootItem: RouterViewItemType

  /// The corner radius of the presented pages.
  private let cornerRadius: CGFloat

  /// The presented pages and the dismissed pages that still slide down, from the bottom to the top.
  private var pages: [ContainerPage] = []

  /// The presented pages, from the bottom to the top.
  private var presentedPages: [ContainerPage] { pages.filter { !$0.isLeaving } }

  private var appearanceCoordinator: RouterViewItemAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  // MARK: - Init

  /// Initialize a presenting view.
  ///
  /// - Parameters:
  ///   - rootItem: The item to show until another one is presented.
  ///   - cornerRadius: The corner radius of the presented pages, which isn't negative. Pass the radius of the corners
  ///     that the view fills. The default value is the radius of a standard window's corners on macOS, the radius of
  ///     `NoNotchWindow`'s corners on iOS, and 0 on other platforms.
  public init(rootItem: RouterViewItemType, cornerRadius: CGFloat = PresentingView.defaultCornerRadius) {
    ChouTi.assert(cornerRadius >= 0, "the corner radius can't be negative", metadata: [
      "cornerRadius": "\(cornerRadius)",
    ])
    self.rootItem = rootItem
    self.cornerRadius = cornerRadius

    super.init(frame: .zero)

    clipsToBounds = true
    appearanceCoordinator = RouterViewItemAppearanceCoordinator(container: self, item: rootItem)
    updateHierarchy()
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  /// The default corner radius of the presented pages.
  public static var defaultCornerRadius: CGFloat {
    #if os(macOS)
    return Sizing.macOS.windowCornerRadius
    #elseif os(iOS)
    return NoNotchWindow.cornerRadius
    #else
    return 0
    #endif
  }

  // MARK: - PresentingViewType

  public func present(_ item: RouterViewItemType, animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    let itemView = item.view
    guard itemView !== rootItem.view, !presentedPages.contains(where: { $0.item.view === itemView }) else {
      ChouTi.assertFailure("the item is already presented")
      completion?()
      return
    }

    let oldTopItem = topItem
    let page: ContainerPage
    if let index = pages.firstIndex(where: { $0.item.view === itemView }) {
      // it still slides down, so it turns around in place
      page = pages.remove(at: index)
      page.item = item
      page.isLeaving = false
    } else {
      page = ContainerPage(item: item, cornerRadius: cornerRadius)
      page.hostView.frame = bounds.translate(dy: bounds.height)
    }
    pages.append(page)
    if subviews.last !== page.hostView {
      addSubview(page.hostView)
    }
    transition(page, from: oldTopItem, to: item, animated: animated, completion: completion)
  }

  public func dismiss(animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    guard let page = presentedPages.last else {
      completion?()
      return
    }

    page.isLeaving = true
    transition(page, from: page.item, to: topItem, animated: animated, completion: completion)
  }

  // MARK: - Transition

  private var topItem: RouterViewItemType { presentedPages.last?.item ?? rootItem }

  /// Slides a page to where it belongs now.
  ///
  /// - Parameters:
  ///   - page: The page to slide.
  ///   - leavingItem: The item that the transition hides.
  ///   - arrivingItem: The item that the transition shows.
  ///   - animated: Whether to animate the slide.
  ///   - completion: The block to call once the slide ends.
  private func transition(_ page: ContainerPage,
                          from leavingItem: RouterViewItemType,
                          to arrivingItem: RouterViewItemType,
                          animated: Bool,
                          completion: BlockVoid?)
  {
    let slide = page.slides.begin(end: { [weak self, appearanceCoordinator] in
      self?.updateHierarchy()
      appearanceCoordinator?.end(from: leavingItem, to: arrivingItem)
      completion?()
    })
    updateHierarchy()

    let isAnimated = page.slides.move(slide, to: frame(of: page), animated: animated)

    // the pages have their sizes before their observers run
    layoutIfNeeded()

    // the page is where it belongs by now, since an observer can begin another transition
    appearanceCoordinator.begin(from: leavingItem, to: arrivingItem)
    if !isAnimated {
      page.slides.endAll()
    }
  }

  // MARK: - Hierarchy

  /// Adds the views that can be seen, and removes the others.
  private func updateHierarchy() {
    for page in pages where page.isLeaving && !page.slides.isSliding {
      page.hostView.removePageView()
      page.hostView.removeFromSuperview()
    }
    pages.removeAll { $0.isLeaving && !$0.slides.isSliding }

    // from the top down, a presented page covers the presented pages below it once it's in place
    var visibleViews: [View] = []
    var isCovered = false
    for page in pages.reversed() where page.isLeaving || !isCovered {
      visibleViews.insert(page.hostView, at: 0)
      isCovered = isCovered || (!page.isLeaving && !page.slides.isSliding)
    }
    let rootView = rootItem.view
    if !isCovered {
      visibleViews.insert(rootView, at: 0)
    }

    updateSubviews(of: [rootView] + pages.map(\.hostView), visible: visibleViews, willAdd: { $0.frame = bounds })
  }

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    let rootView = rootItem.view
    if rootView.superview === self {
      rootView.frame = bounds
    }
    for page in pages where page.hostView.superview === self {
      page.hostView.frame = frame(of: page)
    }
  }

  /// The frame that a page is in, or slides to.
  ///
  /// A page that slides up fills the view, so it slides relative to the view's top edge. A page that slides down keeps
  /// its height below the view, so it slides relative to the view's bottom edge.
  ///
  /// - Parameter page: The page.
  /// - Returns: The frame.
  private func frame(of page: ContainerPage) -> CGRect {
    guard page.isLeaving else {
      return bounds
    }
    return CGRect(x: bounds.minX, y: bounds.maxY + Constants.overshoot, width: bounds.width, height: page.hostView.frame.height)
  }

  // MARK: - Constants

  private enum Constants {

    /// How far below the view's bottom edge a dismissed page goes, so that its shadow can't be seen.
    static let overshoot: CGFloat = 16
  }
}
