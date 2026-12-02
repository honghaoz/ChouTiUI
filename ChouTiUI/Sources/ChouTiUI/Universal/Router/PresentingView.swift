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

  private enum Constants {

    /// The spring that presents and dismisses pages.
    static let springMass: CGFloat = 3
    static let springStiffness: CGFloat = 1000
    static let springDamping: CGFloat = 500

    /// How far below the view's bottom edge a dismissed page goes, so that its shadow can't be seen.
    static let overshoot: CGFloat = 16

    static let slideKey = "io.chouti.PresentingView.slide"
  }

  private let rootItem: RouterViewItemType

  /// The corner radius of the presented pages.
  private let cornerRadius: CGFloat

  /// The presented pages, from the bottom to the top.
  private var pages: [PresentedPage] = []

  /// The dismissed pages that still slide down.
  private var leavingPages: [PresentedPage] = []

  /// The number of slides so far, which gives each slide its own animation key.
  private var slideCount = 0

  private var appearanceCoordinator: RouterViewItemAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  // MARK: - Init

  /// Initialize a presenting view.
  ///
  /// - Parameters:
  ///   - rootItem: The item to show until another one is presented.
  ///   - cornerRadius: The corner radius of the presented pages. Pass the radius of the corners that the view fills. The
  ///     default value is the radius of a standard window's corners on macOS, and 0 on other platforms.
  public init(rootItem: RouterViewItemType, cornerRadius: CGFloat = PresentingView.defaultCornerRadius) {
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
  public nonisolated static var defaultCornerRadius: CGFloat {
    #if os(macOS)
    return Sizing.macOS.windowCornerRadius
    #else
    return 0
    #endif
  }

  // MARK: - PresentingViewType

  public func present(_ item: RouterViewItemType, animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    guard !pages.contains(where: { $0.item.view === item.view }) else {
      ChouTi.assertFailure("the item is already presented")
      completion?()
      return
    }

    let oldTopItem = topItem
    let page: PresentedPage
    if let index = leavingPages.firstIndex(where: { $0.item.view === item.view }) {
      // it still slides down, so it turns around in place
      page = leavingPages.remove(at: index)
      page.item = item
    } else {
      page = PresentedPage(item: item, cornerRadius: cornerRadius)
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
    guard let page = pages.popLast() else {
      completion?()
      return
    }

    leavingPages.append(page)
    transition(page, from: page.item, to: topItem, animated: animated, completion: completion)
  }

  // MARK: - Transition

  private var topItem: RouterViewItemType { pages.last?.item ?? rootItem }

  /// The frame of a page that is all the way down.
  private var belowFrame: CGRect {
    bounds.translate(dy: bounds.height + Constants.overshoot)
  }

  /// Slides a page to where it belongs now.
  ///
  /// - Parameters:
  ///   - page: The page to slide.
  ///   - leavingItem: The item that the transition hides.
  ///   - arrivingItem: The item that the transition shows.
  ///   - animated: Whether to animate the slide.
  ///   - completion: The block to call once the slide ends.
  private func transition(_ page: PresentedPage,
                          from leavingItem: RouterViewItemType,
                          to arrivingItem: RouterViewItemType,
                          animated: Bool,
                          completion: BlockVoid?)
  {
    page.pendingTransitionCount += 1
    updateHierarchy()

    let end: BlockVoid = { [weak self, appearanceCoordinator] in
      page.pendingTransitionCount -= 1
      self?.updateHierarchy()
      appearanceCoordinator?.end(from: leavingItem, to: arrivingItem)
      completion?()
    }

    appearanceCoordinator.begin(from: leavingItem, to: arrivingItem)

    let hostView = page.hostView
    guard animated, hostView.window != nil else {
      hostView.frame = frame(of: page)
      end()
      return
    }

    let layer = hostView.unsafeLayer
    let oldPosition = layer.position
    hostView.frame = frame(of: page)

    // additive, so a page that turns around continues from where it is
    let animation = CASpringAnimation(keyPath: "position")
    animation.mass = Constants.springMass
    animation.stiffness = Constants.springStiffness
    animation.damping = Constants.springDamping
    animation.duration = animation.settlingDuration
    animation.isAdditive = true
    animation.fromValue = CGPoint(x: oldPosition.x - layer.position.x, y: oldPosition.y - layer.position.y)
    animation.toValue = CGPoint.zero
    animation.delegate = AnimationDelegate(animationDidStop: { _, _ in end() })
    slideCount += 1
    layer.add(animation, forKey: "\(Constants.slideKey)-\(slideCount)")
  }

  // MARK: - Hierarchy

  /// Adds the views that can be seen, and removes the others.
  private func updateHierarchy() {
    for page in leavingPages where page.pendingTransitionCount == 0 {
      page.hostView.removePageView()
      page.hostView.removeFromSuperview()
    }
    leavingPages.removeAll { $0.pendingTransitionCount == 0 }

    // from the top down, a page covers the views below it once it's in place
    var visibleViews: [View] = []
    var isCovered = false
    for page in pages.reversed() where !isCovered {
      visibleViews.append(page.hostView)
      isCovered = page.pendingTransitionCount == 0
    }
    if !isCovered {
      visibleViews.append(rootItem.view)
    }

    for view in [rootItem.view] + pages.map(\.hostView) where view.superview === self && !visibleViews.contains(view) {
      view.removeFromSuperview()
    }

    // a covered view comes back below the others, since whatever is in the view was above it
    for view in visibleViews where view.superview !== self {
      view.frame = bounds
      #if canImport(AppKit)
      addSubview(view, positioned: .below, relativeTo: nil)
      #endif
      #if canImport(UIKit)
      insertSubview(view, at: 0)
      #endif
    }
  }

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    if rootItem.view.superview === self {
      rootItem.view.frame = bounds
    }
    for page in pages + leavingPages where page.hostView.superview === self {
      page.hostView.frame = frame(of: page)
    }
  }

  private func frame(of page: PresentedPage) -> CGRect {
    leavingPages.contains { $0 === page } ? belowFrame : bounds
  }
}

// MARK: - Presented Page

/// A page that a presenting view presents.
private final class PresentedPage {

  var item: RouterViewItemType

  /// The view that slides, which has the item's view in it.
  let hostView: PresentedPageHostView

  /// The number of slides that haven't ended.
  var pendingTransitionCount: Int = 0

  init(item: RouterViewItemType, cornerRadius: CGFloat) {
    self.item = item
    self.hostView = PresentedPageHostView(pageView: item.view, cornerRadius: cornerRadius)
  }
}

/// A view that shows a page with rounded corners and a shadow.
private final class PresentedPageHostView: BaseView {

  private enum Constants {
    static let shadowOpacity: Float = 0.3
    static let shadowRadius: CGFloat = 8
  }

  private let pageView: View
  private let cornerRadius: CGFloat

  /// Clips the page to the rounded corners, so that the shadow of this view isn't clipped.
  private let clipView = BaseView()

  init(pageView: View, cornerRadius: CGFloat) {
    self.pageView = pageView
    self.cornerRadius = cornerRadius

    super.init(frame: .zero)

    let layer = unsafeLayer
    layer.shadowColor = Color.black.cgColor
    layer.shadowOpacity = Constants.shadowOpacity
    layer.shadowRadius = Constants.shadowRadius
    layer.shadowOffset = .zero

    clipView.unsafeLayer.cornerRadius = cornerRadius
    clipView.unsafeLayer.cornerCurve = .continuous
    clipView.unsafeLayer.masksToBounds = true
    addSubview(clipView)
    clipView.addSubview(pageView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    clipView.frame = bounds
    if pageView.superview === clipView {
      pageView.frame = clipView.bounds
    }
    unsafeLayer.shadowPath = CGPath(roundedRect: bounds, cornerWidth: shadowCornerRadius, cornerHeight: shadowCornerRadius, transform: nil)
  }

  /// The corner radius of the shadow, which can't be more than half of a side.
  private var shadowCornerRadius: CGFloat {
    max(0, min(cornerRadius, bounds.width / 2, bounds.height / 2))
  }

  /// Lets the page's view go, so that another view can have it.
  func removePageView() {
    if pageView.superview === clipView {
      pageView.removeFromSuperview()
    }
  }
}
