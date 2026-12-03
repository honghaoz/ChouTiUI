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
@_spi(Private) import ComposeUI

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
  private var pages: [PresentedPage] = []

  /// The presented pages, from the bottom to the top.
  private var presentedPages: [PresentedPage] { pages.filter { !$0.isLeaving } }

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
    guard item.view !== rootItem.view, !presentedPages.contains(where: { $0.item.view === item.view }) else {
      ChouTi.assertFailure("the item is already presented")
      completion?()
      return
    }

    let oldTopItem = topItem
    let page: PresentedPage
    if let index = pages.firstIndex(where: { $0.item.view === item.view }) {
      // it still slides down, so it turns around in place
      page = pages.remove(at: index)
      page.item = item
      page.isLeaving = false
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
  private func transition(_ page: PresentedPage,
                          from leavingItem: RouterViewItemType,
                          to arrivingItem: RouterViewItemType,
                          animated: Bool,
                          completion: BlockVoid?)
  {
    slideCount += 1
    let slideKey = "\(Constants.slideKey)-\(slideCount)"
    page.beginSlide(key: slideKey, end: { [weak self, appearanceCoordinator] in
      self?.updateHierarchy()
      appearanceCoordinator?.end(from: leavingItem, to: arrivingItem)
      completion?()
    })
    updateHierarchy()

    appearanceCoordinator.begin(from: leavingItem, to: arrivingItem)

    // an observer can begin another transition, which can end this one
    guard page.hasSlide(key: slideKey) else {
      return
    }

    let hostView = page.hostView
    guard animated, hostView.window != nil else {
      hostView.frame = frame(of: page)
      // earlier slides would keep moving the page
      page.endSlides(through: slideKey)
      return
    }

    let layer = hostView.unsafeLayer
    let oldOrigin = layer.frame.origin
    hostView.frame = frame(of: page)

    // additive, so a page that turns around continues from where it is
    layer.animate(
      key: slideKey,
      keyPath: "position",
      timing: Constants.slideTiming,
      from: { CGPoint(x: oldOrigin.x - $0.frame.origin.x, y: oldOrigin.y - $0.frame.origin.y) },
      to: { _ in .zero },
      model: { $0.position },
      updateAnimation: {
        $0.isAdditive = true
        // begins once it's on screen, so a page that is slow to lay out doesn't skip the start of the slide
        $0.beginTime = 0
        $0.delegate = AnimationDelegate(animationDidStop: { _, _ in page.endSlide(key: slideKey) })
      }
    )
  }

  // MARK: - Hierarchy

  /// Adds the views that can be seen, and removes the others.
  private func updateHierarchy() {
    for page in pages where page.isLeaving && !page.isSliding {
      page.hostView.removePageView()
      page.hostView.removeFromSuperview()
    }
    pages.removeAll { $0.isLeaving && !$0.isSliding }

    // from the top down, a presented page covers the presented pages below it once it's in place
    var visibleViews: [View] = []
    var isCovered = false
    for page in pages.reversed() where page.isLeaving || !isCovered {
      visibleViews.insert(page.hostView, at: 0)
      isCovered = isCovered || (!page.isLeaving && !page.isSliding)
    }
    if !isCovered {
      visibleViews.insert(rootItem.view, at: 0)
    }

    for view in [rootItem.view] + pages.map(\.hostView) where view.superview === self && !visibleViews.contains(view) {
      view.removeFromSuperview()
    }

    // from the bottom up, a view that comes back goes right above the one below it
    var viewBelow: View?
    for view in visibleViews {
      if view.superview !== self {
        view.frame = bounds
        #if canImport(AppKit)
        addSubview(view, positioned: viewBelow == nil ? .below : .above, relativeTo: viewBelow)
        #endif
        #if canImport(UIKit)
        if let viewBelow {
          insertSubview(view, aboveSubview: viewBelow)
        } else {
          insertSubview(view, at: 0)
        }
        #endif
      }
      viewBelow = view
    }
  }

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    if rootItem.view.superview === self {
      rootItem.view.frame = bounds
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
  private func frame(of page: PresentedPage) -> CGRect {
    guard page.isLeaving else {
      return bounds
    }
    return CGRect(x: bounds.minX, y: bounds.maxY + Constants.overshoot, width: bounds.width, height: page.hostView.frame.height)
  }

  // MARK: - Constants

  private enum Constants {

    /// The spring of the slides that present and dismiss pages.
    static let slideSpring = SpringDescriptor(mass: 3, stiffness: 1000, damping: 500)

    /// The timing of the slides, which run until the spring settles so that they don't jump at the end.
    static let slideTiming = AnimationTiming(timing: .spring(slideSpring, duration: slideSpring.settlingDuration()))

    /// How far below the view's bottom edge a dismissed page goes, so that its shadow can't be seen.
    static let overshoot: CGFloat = 16

    static let slideKey = "io.chouti.PresentingView.slide"
  }
}

// MARK: - Presented Page

/// A page that a presenting view presents.
private final class PresentedPage {

  var item: RouterViewItemType

  /// The view that slides, which has the item's view in it.
  let hostView: PresentedPageHostView

  /// Whether the page was dismissed, and still slides down.
  var isLeaving: Bool = false

  /// The slides that haven't ended, in the order that they began.
  private var slides: [(key: String, end: BlockVoid)] = []

  /// Whether a slide hasn't ended.
  var isSliding: Bool { !slides.isEmpty }

  init(item: RouterViewItemType, cornerRadius: CGFloat) {
    self.item = item
    self.hostView = PresentedPageHostView(pageView: item.view, cornerRadius: cornerRadius)
  }

  /// Begins a slide.
  ///
  /// - Parameters:
  ///   - key: The key of the slide's animation.
  ///   - end: The block to call once the slide ends.
  func beginSlide(key: String, end: @escaping BlockVoid) {
    slides.append((key, end))
  }

  /// Whether a slide hasn't ended.
  ///
  /// - Parameter key: The key of the slide's animation.
  /// - Returns: Whether the slide hasn't ended.
  func hasSlide(key: String) -> Bool {
    slides.contains { $0.key == key }
  }

  /// Ends a slide, if it hasn't ended.
  ///
  /// - Parameter key: The key of the slide's animation.
  func endSlide(key: String) {
    guard let index = slides.firstIndex(where: { $0.key == key }) else {
      return
    }
    slides.remove(at: index).end()
  }

  /// Ends a slide and the slides that began before it, in the order that they began, and removes their animations.
  ///
  /// The block of a slide can begin another slide, which isn't ended, or end more slides, which continues the order.
  ///
  /// - Parameter key: The key of the slide's animation.
  func endSlides(through key: String) {
    while hasSlide(key: key) {
      let slide = slides.removeFirst()
      hostView.unsafeLayer.removeAnimation(forKey: slide.key)
      slide.end()
    }
  }
}

/// A view that shows a page with rounded corners and a shadow.
private final class PresentedPageHostView: BaseView {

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

  // MARK: - Constants

  private enum Constants {
    static let shadowOpacity: Float = 0.3
    static let shadowRadius: CGFloat = 8
  }
}
