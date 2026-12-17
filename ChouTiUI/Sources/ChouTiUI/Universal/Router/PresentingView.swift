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

  private let rootPage: RouterPageType

  /// The corner radius of the presented pages.
  private let cornerRadius: CGFloat

  /// The presented pages and the dismissed pages that still slide down, from the bottom to the top.
  private var slots: [PageSlot] = []

  /// The presented pages, from the bottom to the top.
  private var presentedSlots: [PageSlot] { slots.filter { !$0.isLeaving } }

  private var appearanceCoordinator: RouterPageAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  // MARK: - Init

  /// Initialize a presenting view.
  ///
  /// - Parameters:
  ///   - rootPage: The page to show until another one is presented.
  ///   - cornerRadius: The corner radius of the presented pages, which isn't negative. Pass the radius of the corners
  ///     that the view fills. The default value is the radius of a standard window's corners on macOS, the radius of
  ///     `NoNotchWindow`'s corners on iOS, and 0 on other platforms.
  public init(rootPage: RouterPageType, cornerRadius: CGFloat = PresentingView.defaultCornerRadius) {
    ChouTi.assert(cornerRadius >= 0, "the corner radius can't be negative", metadata: [
      "cornerRadius": "\(cornerRadius)",
    ])
    self.rootPage = rootPage
    self.cornerRadius = cornerRadius

    super.init(frame: .zero)

    clipsToBounds = true
    appearanceCoordinator = RouterPageAppearanceCoordinator(container: self, page: rootPage)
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

  public var pages: [RouterPageType] {
    [rootPage] + presentedSlots.map(\.page)
  }

  public func present(_ page: RouterPageType, animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    guard page !== rootPage, !presentedSlots.contains(where: { $0.page === page }) else {
      ChouTi.assertFailure("the page is already presented")
      completion?()
      return
    }

    let oldTopPage = topPage
    let slot: PageSlot
    if let index = slots.firstIndex(where: { $0.page === page }) {
      // it still slides down, so it turns around in place
      slot = slots.remove(at: index)
      slot.page = page
      slot.isLeaving = false
    } else {
      slot = PageSlot(page: page, cornerRadius: cornerRadius)
      slot.hostView.frame = bounds.translate(dy: bounds.height)
    }
    slots.append(slot)
    if subviews.last !== slot.hostView {
      addSubview(slot.hostView)
    }
    transition(slot, from: oldTopPage, to: page, animated: animated, completion: completion)
  }

  public func dismiss(animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    guard let slot = presentedSlots.last else {
      completion?()
      return
    }

    slot.isLeaving = true
    transition(slot, from: slot.page, to: topPage, animated: animated, completion: completion)
  }

  // MARK: - Transition

  private var topPage: RouterPageType { presentedSlots.last?.page ?? rootPage }

  /// Slides a page's slot to where it belongs now.
  ///
  /// - Parameters:
  ///   - slot: The slot to slide.
  ///   - leavingPage: The page that the transition hides.
  ///   - arrivingPage: The page that the transition shows.
  ///   - animated: Whether to animate the slide.
  ///   - completion: The block to call once the slide ends.
  private func transition(_ slot: PageSlot,
                          from leavingPage: RouterPageType,
                          to arrivingPage: RouterPageType,
                          animated: Bool,
                          completion: BlockVoid?)
  {
    let slide = slot.slides.begin(end: { [weak self, appearanceCoordinator] in
      self?.updateHierarchy()
      appearanceCoordinator?.end(from: leavingPage, to: arrivingPage)
      completion?()
    })
    updateHierarchy()

    let isAnimated = slot.slides.move(slide, to: frame(of: slot), animated: animated)

    // the pages have their sizes before their observers run
    layoutIfNeeded()

    // the page is where it belongs by now, since an observer can begin another transition
    appearanceCoordinator.begin(from: leavingPage, to: arrivingPage)
    if !isAnimated {
      slot.slides.endAll()
    }
  }

  // MARK: - Hierarchy

  /// Adds the views that can be seen, and removes the others.
  private func updateHierarchy() {
    for slot in slots where slot.isLeaving && !slot.slides.isSliding {
      slot.hostView.removePageView()
      slot.hostView.removeFromSuperview()
    }
    slots.removeAll { $0.isLeaving && !$0.slides.isSliding }

    // from the top down, a presented page covers the presented pages below it once it's in place
    var visibleViews: [View] = []
    var isCovered = false
    for slot in slots.reversed() where slot.isLeaving || !isCovered {
      visibleViews.insert(slot.hostView, at: 0)
      isCovered = isCovered || (!slot.isLeaving && !slot.slides.isSliding)
    }
    if !isCovered {
      visibleViews.insert(rootPage, at: 0)
    }

    updateSubviews(of: [rootPage] + slots.map(\.hostView), visible: visibleViews, willAdd: { $0.frame = bounds })
  }

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    if rootPage.superview === self {
      rootPage.frame = bounds
    }
    for slot in slots where slot.hostView.superview === self {
      slot.hostView.frame = frame(of: slot)
    }
  }

  /// The frame that a slot is in, or slides to.
  ///
  /// A page that slides up fills the view, so it slides relative to the view's top edge. A page that slides down keeps
  /// its height below the view, so it slides relative to the view's bottom edge.
  ///
  /// - Parameter slot: The slot.
  /// - Returns: The frame.
  private func frame(of slot: PageSlot) -> CGRect {
    guard slot.isLeaving else {
      return bounds
    }
    return CGRect(x: bounds.minX, y: bounds.maxY + Constants.overshoot, width: bounds.width, height: slot.hostView.frame.height)
  }

  // MARK: - Constants

  private enum Constants {

    /// How far below the view's bottom edge a dismissed page goes, so that its shadow can't be seen.
    static let overshoot: CGFloat = 16
  }
}
