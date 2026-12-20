//
//  NavigationBarItemsView.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/3/26.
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

/// The title and the buttons of one page on a navigation bar.
final class NavigationBarItemsView: BaseView {

  /// The view of the page that the content is of.
  private(set) weak var pageView: View?

  private var content: NavigationBarContent
  private var backTitle: String?
  private let onBack: () -> Void

  private let leadingView = ComposeView()
  private let titleView = ComposeView()
  private let trailingView = ComposeView()

  /// The buttons in the leading view.
  private var leadingItems: [BarButtonItem] = []

  /// Whether the back button in the leading view is short, or `nil` before the first layout.
  private var usesShortBackTitle: Bool?

  /// Whether the title and the buttons go away.
  private var isLeaving = false

  /// The number of moves away that haven't ended.
  private var pendingLeaveCount = 0

  #if canImport(UIKit)
  /// The block that tells the swipe that holds the title and the buttons where they are after a layout.
  private(set) var onSwipeLayout: (() -> Void)?
  #endif

  // MARK: - Init

  /// Initialize a view for the content of a page.
  ///
  /// - Parameters:
  ///   - content: The content.
  ///   - pageView: The view of the page.
  ///   - backTitle: The title of the previous page, or `nil` for the first page.
  ///   - onBack: The block to call when the back button is tapped.
  init(content: NavigationBarContent, of pageView: View, backTitle: String?, onBack: @escaping () -> Void) {
    self.content = content
    self.pageView = pageView
    self.backTitle = backTitle
    self.onBack = onBack

    super.init(frame: .zero)

    for view in [leadingView, trailingView] {
      view.clippingBehavior = .never
    }
    showContent()
    for view in [leadingView, trailingView, titleView] {
      addSubview(view)
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - Content

  /// Shows other content of the same page at the next layout.
  ///
  /// - Parameter content: The content.
  func update(_ content: NavigationBarContent) {
    self.content = content

    showContent()
    updateLeadingItems()
  }

  /// Shows another title of the previous page in the back button at the next layout.
  ///
  /// - Parameter backTitle: The title of the previous page, or `nil` for the first page.
  func update(backTitle: String?) {
    guard self.backTitle != backTitle else {
      return
    }
    self.backTitle = backTitle

    updateLeadingItems()
  }

  /// Lays out with new buttons on the left side at the next layout, so many changes lay out once.
  private func updateLeadingItems() {
    usesShortBackTitle = nil
    setNeedsLayout()
  }

  /// Shows the title or the title view, and the buttons on the right side. The buttons on the left side depend on the
  /// layout.
  private func showContent() {
    if let customTitleView = content.titleView {
      titleView.setContent { customTitleView.content() }
    } else {
      titleView.setContent { [title = content.title] in
        LabelNode(title)
          .font(NavigationBarStyle.titleFont)
          .textColor(NavigationBarStyle.titleColor)
          .textShadow(Themed(NavigationBarStyle.titleShadow(opacity: 1)))
          // a title that is cut off can be shorter than its space, and starts at the left edge then
          .textAlignment(.left)
          .fixedSize(width: false, height: true)
      }
    }
    titleView.setNeedsRefresh(animated: false)
    setItems(content.trailingItems, in: trailingView)
  }

  // MARK: - Layout

  // the layout rounds to whole pixels, so it depends on the display's scale
  #if canImport(AppKit)
  override func viewDidChangeBackingProperties() {
    super.viewDidChangeBackingProperties()
    setNeedsLayout()
  }
  #endif

  #if canImport(UIKit)
  override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
    super.traitCollectionDidChange(previousTraitCollection)
    if previousTraitCollection?.displayScale != traitCollection.displayScale {
      setNeedsLayout()
    }
  }
  #endif

  override func layoutSubviews() {
    super.layoutSubviews()

    guard bounds.width > 0 else {
      return
    }

    let insets = Self.sideInsets(of: self)
    let fullLeadingWidth = sideWidth(of: makeLeadingItems(isShort: false)) + insets.left
    let shortLeadingWidth = sideWidth(of: makeLeadingItems(isShort: true)) + insets.left
    let trailingWidth = sideWidth(of: content.trailingItems) + insets.right
    let titleHeight = max(0, bounds.height - Constants.topInset)
    let layout = NavigationBarLayout(
      barWidth: bounds.width,
      titleWidth: titleWidth(widths: NavigationBarTitleView.Widths(
        preferred: max(0, bounds.width - max(fullLeadingWidth, trailingWidth) * 2),
        max: max(0, bounds.width - max(shortLeadingWidth, trailingWidth) * 2)
      )),
      leadingWidth: fullLeadingWidth,
      shortLeadingWidth: shortLeadingWidth,
      trailingWidth: trailingWidth
    )

    if usesShortBackTitle != layout.usesShortBackTitle {
      usesShortBackTitle = layout.usesShortBackTitle
      leadingItems = makeLeadingItems(isShort: layout.usesShortBackTitle)
      setItems(leadingItems, in: leadingView)
    }
    let leadingWidth = sideWidth(of: leadingItems) + insets.left
    leadingView.frame = frame(of: leadingItems, x: { _ in Constants.edgeInset + insets.left })
    // the buttons on the left side push the ones on the right side out of a bar that is too narrow for both
    trailingView.frame = frame(of: content.trailingItems, x: { max(bounds.width - Constants.edgeInset - insets.right - $0, leadingView.frame.maxX) })

    let x: CGFloat
    switch layout.titlePlacement {
    case .center:
      x = (bounds.width - layout.titleWidth) / 2
    case .afterLeading:
      x = leadingWidth
    case .beforeTrailing:
      x = bounds.width - trailingWidth - layout.titleWidth
    }
    titleView.frame = CGRect(x: x, y: centeredY(height: titleHeight), width: layout.titleWidth, height: titleHeight)
      .rounded(scaleFactor: displayScale.scale)

    #if canImport(UIKit)
    onSwipeLayout?()
    #endif
  }

  /// The width that the title needs, or that the title view takes.
  ///
  /// - Parameter widths: The widths that a title view can take.
  /// - Returns: The width, in whole pixels.
  private func titleWidth(widths: NavigationBarTitleView.Widths) -> CGFloat {
    guard let customTitleView = content.titleView else {
      return content.title.size(withAttributes: [.font: NavigationBarStyle.titleFont]).width.ceil(nearest: displayScale.pixel)
    }
    // a title view fits next to a short back button, so it stays in the center
    let width = customTitleView.width(widths)
    ChouTi.assert(width <= widths.max, "a title view is wider than it can be", metadata: ["width": "\(width)", "max": "\(widths.max)"])
    return min(max(0, width), widths.max).floor(nearest: displayScale.pixel)
  }

  /// Makes the buttons on the left side, with a back button for a pushed page that has none.
  ///
  /// - Parameter isShort: Whether the back button is short.
  /// - Returns: The buttons.
  private func makeLeadingItems(isShort: Bool) -> [BarButtonItem] {
    guard content.leadingItems.isEmpty, let backTitle else {
      return content.leadingItems
    }
    return [.back(isShort || backTitle.isEmpty ? Constants.shortBackTitle : backTitle, action: onBack)]
  }

  /// Shows buttons in a view.
  ///
  /// - Parameters:
  ///   - items: The buttons.
  ///   - view: The view.
  private func setItems(_ items: [BarButtonItem], in view: ComposeView) {
    view.isHidden = items.isEmpty
    // a press that starts before the buttons go away can still end with a tap, so hit testing alone doesn't stop it.
    // the view keeps the content, so the content can't keep this view.
    let isEnabled = { [weak self] in self?.isLeaving == false }
    view.setContent { view in
      HStack(spacing: Constants.gap) {
        for item in items {
          item.makeNode(scale: view.displayScale, isEnabled: isEnabled)
        }
      }
    }
    view.setNeedsRefresh(animated: false)
  }

  /// The frame of the buttons on a side.
  ///
  /// - Parameters:
  ///   - items: The buttons.
  ///   - x: Provides the left edge for the width.
  /// - Returns: The frame.
  private func frame(of items: [BarButtonItem], x: (_ width: CGFloat) -> CGFloat) -> CGRect {
    let scale = displayScale
    let width = items.reduce(0) { $0 + $1.size(at: scale).width } + Constants.gap * CGFloat(max(0, items.count - 1))
    let height = Sizing.iOS.navigationBarButtonHeight
    return CGRect(x: x(width), y: centeredY(height: height), width: width, height: height)
  }

  /// The width that the buttons on a side take, with the spaces beside them.
  ///
  /// - Parameter items: The buttons.
  /// - Returns: The width.
  private func sideWidth(of items: [BarButtonItem]) -> CGFloat {
    let scale = displayScale
    return items.reduce(Constants.edgeInset) { $0 + $1.size(at: scale).width + Constants.gap }
  }

  /// The top edge of something in the vertical center of the bar, below the window's title bar.
  ///
  /// - Parameter height: The height.
  /// - Returns: The top edge.
  private func centeredY(height: CGFloat) -> CGFloat {
    Constants.topInset + (bounds.height - Constants.topInset - height) / 2
  }

  /// The space at the sides that the bar's buttons leave free.
  ///
  /// - Parameter view: The view.
  /// - Returns: The space on the left and on the right.
  private static func sideInsets(of view: View) -> (left: CGFloat, right: CGFloat) {
    #if os(iOS)
    return (view.safeAreaInsets.left, view.safeAreaInsets.right)
    #else
    return (0, 0)
    #endif
  }

  // MARK: - Animation

  /// Animates the title and the buttons to their places. New ones fade in from hidden. If they go away, they come back
  /// from where they show.
  ///
  /// - Parameter transition: The transition.
  func animateIn(_ transition: NavigationBar.Transition) {
    if !isLeaving {
      for part in Part.allCases {
        let layer = view(of: part).unsafeLayer
        layer.disableActions(for: "opacity") {
          layer.opacity = 0
        }
      }
    }
    let isPush = transition == .push
    let delay = Constants.fadeDuration * 0.25
    let duration = Constants.fadeDuration * 0.75
    animate(.title, from: awayX(of: .title, isArriving: true, isPush: isPush), delay: 0, duration: duration)
    animate(.leading, from: awayX(of: .leading, isArriving: true, isPush: isPush), delay: delay, duration: duration)
    animate(.trailing, from: awayX(of: .trailing, isArriving: true, isPush: isPush), delay: delay, duration: duration)
    setLeaving(false)
  }

  /// Animates the title and the buttons away, and removes this view.
  ///
  /// - Parameter transition: The transition.
  func animateOut(_ transition: NavigationBar.Transition) {
    let isPush = transition == .push
    let duration = Constants.fadeDuration * 0.75
    animate(.title, to: awayX(of: .title, isArriving: false, isPush: isPush), duration: duration)
    animate(.leading, to: awayX(of: .leading, isArriving: false, isPush: isPush), duration: duration)
    animate(.trailing, to: awayX(of: .trailing, isArriving: false, isPush: isPush), duration: Constants.fadeDuration * 0.5)
    setLeaving(true)
  }

  #if canImport(UIKit)
  /// Catches the title and the buttons where they show on screen, for a swipe that drags a pop.
  ///
  /// - Parameters:
  ///   - isArriving: Whether the pop brings them in, or takes them away.
  ///   - onLayout: The block to call with their places after each layout, so the swipe moves them from there.
  /// - Returns: How they move from where the pop starts to where it ends.
  func catchForSwipe(isArriving: Bool, onLayout: @escaping ([SwipeTrack.Layout]) -> Void) -> [SwipeTrack] {
    onSwipeLayout = { [weak self] in
      guard let self else {
        return
      }
      onLayout(self.swipeLayouts(isArriving: isArriving))
    }
    return swipeLayouts(isArriving: isArriving).map {
      .catching($0.layer, x: $0.x, opacity: isArriving ? (0, 1) : (1, 0), restsAway: !isArriving)
    }
  }

  /// Stops telling the swipe where the title and the buttons are, as it ended.
  func endSwipe() {
    onSwipeLayout = nil
  }

  /// The places of the title and the buttons in the layout, for a swipe that drags a pop.
  ///
  /// - Parameter isArriving: Whether the pop brings them in, or takes them away.
  /// - Returns: Where each one is where the pop starts and where it ends.
  private func swipeLayouts(isArriving: Bool) -> [SwipeTrack.Layout] {
    Part.allCases.map { part in
      let view = view(of: part)
      let x = view.unsafeLayer.position.x
      let awayX = x + awayX(of: part, isArriving: isArriving, isPush: false) - view.frame.minX
      return SwipeTrack.Layout(layer: view.unsafeLayer, x: isArriving ? (awayX, x) : (x, awayX))
    }
  }
  #endif

  /// Sets whether the title and the buttons go away. They don't take taps then.
  ///
  /// - Parameter isLeaving: Whether they go away.
  private func setLeaving(_ isLeaving: Bool) {
    self.isLeaving = isLeaving
    #if canImport(UIKit)
    isUserInteractionEnabled = !isLeaving
    #endif
  }

  #if canImport(UIKit)
  /// Takes a tap on a part where it shows, while a transition slides it in, and not on a part that is still mostly
  /// transparent or far from its place. The parts' frames are where the transition ends.
  ///
  /// A button tracks a press by its frame, so a part far from its place would drop the tap as it ends.
  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    guard isUserInteractionEnabled, !isHidden, alpha > 0.01 else {
      return nil
    }
    for view in subviews.reversed() {
      let layer = view.unsafeLayer
      guard !view.isHidden, PageTransition.shownOpacity(of: layer) >= Constants.minimumTappableOpacity else {
        continue
      }
      let shownPosition = PageTransition.shownPosition(of: layer)
      guard abs(shownPosition.x - layer.position.x) <= Constants.maximumTappableOffset else {
        continue
      }
      let shownPoint = CGPoint(x: point.x - shownPosition.x + layer.position.x, y: point.y - shownPosition.y + layer.position.y)
      if let hitView = view.hitTest(convert(shownPoint, to: view), with: event) {
        return hitView
      }
    }
    return self.point(inside: point, with: event) ? self : nil
  }
  #endif

  #if canImport(AppKit)
  /// Takes no clicks while the title and the buttons go away, so a click goes to the buttons that come in under them.
  ///
  /// `ignoreHitTest` isn't enough, as it still lets the buttons take clicks.
  override func hitTest(_ point: NSPoint) -> NSView? {
    isLeaving ? nil : super.hitTest(point)
  }
  #endif

  /// A part of the items, which moves on its own in a transition.
  private enum Part: CaseIterable {
    case title
    case leading
    case trailing
  }

  /// The view of a part.
  ///
  /// - Parameter part: The part.
  /// - Returns: The view.
  private func view(of part: Part) -> View {
    switch part {
    case .title:
      return titleView
    case .leading:
      return leadingView
    case .trailing:
      return trailingView
    }
  }

  /// The left edge of a part when it's away: where it comes from when a transition brings it in, or where it goes when
  /// a transition takes it away.
  ///
  /// - Parameters:
  ///   - part: The part.
  ///   - isArriving: Whether the transition brings the part in.
  ///   - isPush: Whether the transition is a push, or a pop.
  /// - Returns: The left edge.
  private func awayX(of part: Part, isArriving: Bool, isPush: Bool) -> CGFloat {
    let view = view(of: part)
    let titleBesideBackX = Constants.edgeInset + Constants.titlePadding
    let titleOutsideRightX = bounds.width + Constants.titleOutsideGap
    let centeredX = (bounds.width - view.frame.width) / 2
    let outsideLeftX = -view.frame.width - view.frame.minX
    let outsideRightX = bounds.width + (bounds.width - view.frame.maxX)
    switch part {
    case .title:
      if isArriving {
        return isPush ? titleOutsideRightX : titleBesideBackX
      } else {
        return isPush ? titleBesideBackX : titleOutsideRightX
      }
    case .leading:
      if isArriving {
        return isPush ? centeredX : outsideLeftX
      } else {
        return isPush ? outsideLeftX : centeredX - view.frame.minX
      }
    case .trailing:
      if isArriving {
        return isPush ? outsideRightX : centeredX
      } else {
        return isPush ? centeredX : outsideRightX
      }
    }
  }

  /// Moves a part to where it is, and fades it in from what it shows.
  ///
  /// - Parameters:
  ///   - part: The part.
  ///   - x: The left edge to start from.
  ///   - delay: The delay of the fade.
  ///   - duration: The duration of the fade.
  private func animate(_ part: Part, from x: CGFloat, delay: TimeInterval, duration: TimeInterval) {
    let view = view(of: part)
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: x - view.frame.minX, y: 0))
    PageTransition.fade(view.unsafeLayer, to: 1, delay: delay, duration: duration, curve: .easeOut)
  }

  /// Moves a part away, and fades it out.
  ///
  /// - Parameters:
  ///   - part: The part.
  ///   - x: The left edge to end at.
  ///   - duration: The duration of the fade.
  private func animate(_ part: Part, to x: CGFloat, duration: TimeInterval) {
    let view = view(of: part)
    pendingLeaveCount += 1
    PageTransition.slideAway(view.unsafeLayer, to: CGPoint(x: x - view.frame.minX, y: 0), end: { [weak self] in self?.leaveDidEnd() })
    PageTransition.fade(view.unsafeLayer, to: 0, duration: duration, curve: .easeOut)
  }

  private func leaveDidEnd() {
    pendingLeaveCount -= 1
    if pendingLeaveCount == 0, isLeaving {
      removeFromSuperview()
    }
  }

  // MARK: - Constants

  private enum Constants {

    static let edgeInset: CGFloat = Sizing.iOS.navigationBarButtonEdgeInsets
    static let gap: CGFloat = Sizing.iOS.navigationBarButtonEdgeInsets
    static let titlePadding: CGFloat = 8
    static let shortBackTitle = "Back"
    static let fadeDuration: TimeInterval = 0.3

    /// The gap between the bar's right edge and the title when a push brings it in or a pop takes it away, so the title
    /// stays clear of the buttons that slide on the right.
    static let titleOutsideGap: CGFloat = 24

    #if canImport(UIKit)
    /// The opacity below which a part that fades in doesn't take taps yet.
    static let minimumTappableOpacity: Float = 0.5

    /// The distance from its place beyond which a part that slides in doesn't take taps yet, well inside how far past its
    /// frame a button keeps a press.
    static let maximumTappableOffset: CGFloat = 30
    #endif

    #if os(macOS)
    /// The height of the window's title bar, which the bar covers too.
    static let topInset: CGFloat = Sizing.macOS.windowTitleBarHeight
    #else
    static let topInset: CGFloat = 0
    #endif
  }
}
