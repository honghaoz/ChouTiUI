//
//  NavigationView.swift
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

/// A navigation view that slides a pushed page in from the right, and slides it out to pop it.
///
/// Pushes and pops can overlap, and a page turns around in place when it is popped while it still slides in, or pushed
/// again while it still slides out.
///
/// Only the pages that can be seen are in the view. A covered page leaves the view once the page over it is in place.
///
/// On iOS, the user can swipe back from the left edge, or from anywhere on the page, see `swipeBack`. The swipe asks to
/// go back with `onBack`, and the pop follows the finger, also when the page still moves.
public final class NavigationView: BaseView, NavigationViewType {

  /// The pages in the stack and the popped pages that still slide out, from the bottom to the top.
  private var slots: [PageSlot] = []

  /// The pages in the stack, from the bottom to the top.
  private var stackSlots: [PageSlot] { slots.filter { !$0.isLeaving } }

  private var appearanceCoordinator: RouterPageAppearanceCoordinator! // swiftlint:disable:this implicitly_unwrapped_optional

  /// The navigation bar, over the top of the pages.
  private let barView: NavigationBar?

  /// Observe the bar content of the top page, and of the previous page for the back button's title.
  private var barContentObservations: [BindingObservation] = []

  #if os(iOS)
  /// How the user swipes back to the previous page.
  public enum SwipeBack: Sendable {

    /// The user can't swipe back.
    case off

    /// A swipe from the left edge.
    case edge

    /// A swipe from anywhere on the page, which goes after the page's own drags: a drag that the page takes doesn't
    /// swipe back. Over a scroll view that can still scroll back to the left, the swipe scrolls it instead, until it's at
    /// its left end. A touch on a slider, a switch, a segmented control or the text being edited stays with it.
    case full
  }

  /// How the user swipes back to the previous page.
  public var swipeBack: SwipeBack {
    didSet {
      swipeRecognizer.isEnabled = swipeBack != .off
    }
  }

  /// The recognizer of the swipe back.
  let swipeRecognizer = UIPanGestureRecognizer()

  private let swipeRecognizerDelegate = SwipeRecognizerDelegate()

  /// The swipe that drags a pop, until the finger lets go.
  private(set) var swipe: NavigationSwipe? {
    didSet {
      updateSwipeDisplayLink()
    }
  }

  /// The display link that asks for the frame rate of ComposeUI's animations while a swipe follows the finger, see
  /// `Animations.preferredFrameRateRange`. The swipe moves the pages without animations, so nothing else asks for it.
  /// The display link also moves the swipe's parts on with a page that the swipe caught on its way in from the left.
  private(set) var swipeDisplayLink: CADisplayLink?

  /// When the swipe recognizer last saw the finger move.
  private var swipeMoveTime: TimeInterval = 0

  /// The view that the swipe recognizer's touch started on.
  private weak var swipeTouchView: View?

  /// The slot of the page popped last, until a page is pushed.
  private weak var poppedSlot: PageSlot?

  /// The page that the swipe recognizer's touch started on.
  private var swipeTouchPage = SwipeTouchPage.top

  /// The page popped last, if the swipe recognizer's touch started on it.
  private weak var swipeTouchPoppingSlot: PageSlot?
  #endif

  // MARK: - Init

  #if os(iOS)
  /// Initialize a navigation view.
  ///
  /// - Parameters:
  ///   - rootPage: The first page, which can't be popped.
  ///   - bar: The navigation bar to show over the top of the pages. It shows the top page's `navigationBarContent`,
  ///     and its back button calls `onBack`. It can't be hidden.
  ///   - swipeBack: How the user swipes back to the previous page.
  public init(rootPage: NavigationPageType, bar: NavigationBar? = nil, swipeBack: SwipeBack = .edge) {
    self.barView = bar
    self.swipeBack = swipeBack

    super.init(frame: .zero)

    setUp(rootPage: rootPage)

    swipeRecognizer.addTarget(self, action: #selector(handleSwipe(_:)))
    swipeRecognizer.maximumNumberOfTouches = 1
    swipeRecognizerDelegate.navigationView = self
    swipeRecognizer.delegate = swipeRecognizerDelegate
    swipeRecognizer.isEnabled = swipeBack != .off
    addGestureRecognizer(swipeRecognizer)
  }
  #else
  /// Initialize a navigation view.
  ///
  /// - Parameters:
  ///   - rootPage: The first page, which can't be popped.
  ///   - bar: The navigation bar to show over the top of the pages. It shows the top page's `navigationBarContent`,
  ///     and its back button calls `onBack`. It can't be hidden.
  public init(rootPage: NavigationPageType, bar: NavigationBar? = nil) {
    self.barView = bar

    super.init(frame: .zero)

    setUp(rootPage: rootPage)
  }
  #endif

  /// Sets up the root page and the bar.
  ///
  /// - Parameter rootPage: The first page.
  private func setUp(rootPage: NavigationPageType) {
    clipsToBounds = true
    slots = [PageSlot(page: rootPage, cornerRadius: 0)]
    appearanceCoordinator = RouterPageAppearanceCoordinator(container: self, page: rootPage)
    updateHierarchy()

    if let bar = barView {
      addSubview(bar)
      bar.onBack = { [weak self] in
        _ = self?.onBack?()
      }
      #if canImport(AppKit)
      bar.isLeaving = { [weak self] in
        self?.viewAppearance.value.isDisappearing == true
      }
      #endif
      updateBar(.none)
    }
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - NavigationViewType

  public var pages: [NavigationPageType] {
    stackSlots.compactMap { $0.page as? NavigationPageType }
  }

  /// The block that the bar's back button and a swipe back call.
  ///
  /// A router sets it when it starts with the navigation view. Without a router, set it to pop the navigation view and
  /// return `true`, or going back does nothing.
  public var onBack: (() -> Bool)?

  public func push(_ page: NavigationPageType, animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    #if os(iOS)
    finishSwipe()
    #endif
    guard !stackSlots.contains(where: { $0.page === page }) else {
      ChouTi.assertFailure("the page is already in the stack")
      completion?()
      return
    }

    #if os(iOS)
    poppedSlot = nil
    #endif
    let coveredSlot = topSlot
    let slot: PageSlot
    if let index = slots.firstIndex(where: { $0.page === page }) {
      // it still slides out, so it turns around where it is, under the pages that slide out over it, unless it's under
      // the top page, which it goes over
      slot = slots[index]
      slot.page = page
      slot.isLeaving = false
      if let coveredIndex = slots.firstIndex(where: { $0 === coveredSlot }), index < coveredIndex {
        slots.remove(at: index)
        slots.append(slot)
        moveToTop(slot.hostView)
      }
    } else {
      slot = PageSlot(page: page, cornerRadius: 0)
      slot.hostView.frame = bounds.translate(dx: bounds.width)
      slots.append(slot)
      moveToTop(slot.hostView)
    }
    updateBar(animated ? .push : .none)
    transition(slot, over: coveredSlot, from: coveredSlot.page, to: page, animated: animated, completion: completion)
  }

  public func pop(animated: Bool = true, completion: BlockVoid?) {
    assertOnMainThread()
    #if os(iOS)
    finishSwipe()
    #endif
    guard stackSlots.count > 1 else {
      completion?()
      return
    }

    let slot = topSlot
    slot.isLeaving = true
    #if os(iOS)
    poppedSlot = slot
    #endif
    let newTopSlot = topSlot
    updateBar(animated ? .pop : .none)
    transition(slot, over: newTopSlot, from: slot.page, to: newTopSlot.page, animated: animated, completion: completion)
  }

  // MARK: - Transition

  /// The top page of the stack, which always has the first page.
  private var topSlot: PageSlot {
    let stackSlots = stackSlots
    return stackSlots[stackSlots.count - 1]
  }

  /// Slides a page's slot, and the slot below it, to where they belong now.
  ///
  /// - Parameters:
  ///   - slot: The slot to slide.
  ///   - slotBelow: The slot below it.
  ///   - leavingPage: The page that the transition hides.
  ///   - arrivingPage: The page that the transition shows.
  ///   - animated: Whether to animate the slides.
  ///   - completion: The block to call once the slides end.
  private func transition(_ slot: PageSlot,
                          over slotBelow: PageSlot,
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
    slotBelow.slides.moveAlong(to: frame(of: slotBelow), animated: animated)
    // a popped page ends right at the view's edge, where its shadow must not be seen anymore
    slot.hostView.setShadowVisible(!slot.isLeaving, animated: isAnimated)

    // the pages have their sizes before their observers run
    layoutIfNeeded()

    // the pages are where they belong by now, since an observer can begin another transition
    appearanceCoordinator.begin(from: leavingPage, to: arrivingPage)
    if !isAnimated {
      slot.slides.endAll()
    }
  }

  // MARK: - Swipe

  #if os(iOS)
  /// Whether a page moves: a swipe drags it, or the page on top slides. A page that slides out under a page at rest
  /// doesn't count, since it can't be touched.
  var isMoving: Bool {
    swipe != nil || slots.last?.slides.isSliding == true
  }

  override public func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    let view = super.hitTest(point, with: event)
    guard let view, isMoving else {
      return view
    }
    // the bar's buttons take taps where they show, also while a page slides, unless a swipe drags the pages
    if swipe == nil, let barView, view.isDescendant(of: barView) {
      return view
    }
    // while a page moves, a touch on the pages is the navigation view's, whose swipe can catch the page, and the pages'
    // controls don't get it, so a tap that follows another one doesn't go to the page that slides away
    return self
  }

  /// Returns whether a touch can start a swipe: one on the pages, and near the left edge for `.edge`, unless it lands on
  /// the page popped last where it shows, or the top page slides in, which can be grabbed anywhere.
  ///
  /// - Parameter point: Where the touch starts, in this view.
  /// - Returns: Whether the touch can start a swipe.
  func canSwipe(from point: CGPoint) -> Bool {
    guard swipeBack != .off, bounds.contains(point), barView?.frame.contains(point) != true else {
      return false
    }
    return swipeBack == .full || isPushing || poppingSlot(at: point) != nil || point.x - bounds.minX <= Constants.swipeEdgeWidth
  }

  /// Takes a touch for the swipe recognizer, if it can start a swipe back.
  ///
  /// - Parameters:
  ///   - point: Where the touch starts, in this view.
  ///   - view: The view that the touch starts on.
  /// - Returns: Whether the recognizer takes the touch.
  func receiveSwipeTouch(at point: CGPoint, on view: View?) -> Bool {
    guard canSwipe(from: point) else {
      return false
    }
    if swipeBack == .full, hasView(from: view, where: Self.keepsTouch) {
      return false
    }
    swipeTouchView = view
    swipeTouchPoppingSlot = poppingSlot(at: point)
    swipeTouchPage = swipeTouchPoppingSlot != nil ? .popping : isPushing ? .pushing : .top
    return true
  }

  /// Returns whether the swipe recognizer can begin as the finger starts to move.
  ///
  /// A touch on the page popped last, or one that started while the top page slid in, grabs that page when it moves
  /// sideways either way, while the page still moves. Any other touch swipes the top page back when it moves to the
  /// right, unless a scroll view under the finger scrolls instead.
  ///
  /// The swipe starts once the recognizer begins, since it can still wait for other recognizers, and fail.
  ///
  /// - Parameter velocity: How fast the finger moves, in points per second.
  /// - Returns: Whether the recognizer can begin.
  func shouldBeginSwipe(velocity: CGPoint) -> Bool {
    guard swipe == nil else {
      return false
    }
    let isSideways = abs(velocity.x) > abs(velocity.y)
    switch swipeTouchPage {
    case .popping:
      guard let slot = swipeTouchPoppingSlot else {
        return false
      }
      return isSideways && slot === poppingSlot
    case .pushing:
      return isSideways && isPushing && canBeginSwipe
    case .top:
      guard velocity.x > abs(velocity.y), canBeginSwipe else {
        return false
      }
      return swipeBack != .full || !scrollViewCanScrollBack(from: swipeTouchView)
    }
  }

  /// Returns whether the swipe waits for another recognizer to fail before it starts.
  ///
  /// In `.full`, the drags of the pages go first. A scroll view waits for the swipe instead, which doesn't start while
  /// the scroll view can scroll back.
  ///
  /// - Parameter recognizer: The other recognizer.
  /// - Returns: Whether the swipe waits for it.
  func swipeWaits(for recognizer: UIGestureRecognizer) -> Bool {
    guard swipeBack == .full, recognizer is UIPanGestureRecognizer, let view = recognizer.view, view !== self, view.isDescendant(of: self) else {
      return false
    }
    if let scrollView = view as? UIScrollView, recognizer === scrollView.panGestureRecognizer {
      return false
    }
    return true
  }

  /// Returns whether a view keeps a touch from a full swipe: a control that's dragged without a recognizer, or the text
  /// being edited.
  ///
  /// - Parameter view: The view.
  /// - Returns: Whether the view keeps the touch.
  private static func keepsTouch(_ view: View) -> Bool {
    if let control = view as? UIControl, control.isEnabled, control is UISlider || control is UISwitch || control is UISegmentedControl {
      return true
    }
    return view is UITextInput && view.isFirstResponder
  }

  /// Returns whether a scroll view that holds a view, in this view, can scroll back to the left.
  ///
  /// - Parameter view: The view.
  /// - Returns: Whether a scroll view can scroll back.
  private func scrollViewCanScrollBack(from view: View?) -> Bool {
    hasView(from: view) { view in
      guard let scrollView = view as? UIScrollView else {
        return false
      }
      return scrollView.isScrollEnabled && scrollView.contentOffset.x > -scrollView.adjustedContentInset.left
    }
  }

  /// Returns whether a view, or a view that holds it in this view, matches a condition.
  ///
  /// - Parameters:
  ///   - view: The view.
  ///   - predicate: The condition.
  /// - Returns: Whether a view matches.
  private func hasView(from view: View?, where predicate: (View) -> Bool) -> Bool {
    var view = view
    while let current = view, current !== self {
      if predicate(current) {
        return true
      }
      view = current.superview
    }
    return false
  }

  /// Whether a swipe back can start: there's no swipe yet, `onBack` is set, and the top page isn't the root page, and
  /// doesn't opt out with `navigationCanSwipeBack`.
  private var canBeginSwipe: Bool {
    guard swipe == nil, onBack != nil, stackSlots.count > 1 else {
      return false
    }
    return (topSlot.page as? NavigationPageType)?.navigationCanSwipeBack != false
  }

  /// The page popped last, while it still slides out from over the top page of the stack, which a swipe can grab
  /// without going back. A page popped before it can't come back without it.
  private var poppingSlot: PageSlot? {
    guard let slot = poppedSlot, slot.isLeaving, slot.slides.isSliding, slots.contains(where: { $0 === slot }) else {
      return nil
    }
    return slot
  }

  /// Returns the page popped last if a point is on it where it shows, over the other pages.
  ///
  /// - Parameter point: The point, in this view.
  /// - Returns: The page's slot.
  private func poppingSlot(at point: CGPoint) -> PageSlot? {
    guard let poppingSlot else {
      return nil
    }
    // the pages under it, also ones that aren't in the view, only show where it doesn't
    let shownSlot = slots.last { slot in
      let layer = slot.hostView.unsafeLayer
      let position = PageTransition.shownPosition(of: layer)
      return slot.hostView.frame.offsetBy(dx: position.x - layer.position.x, dy: position.y - layer.position.y).contains(point)
    }
    return shownSlot === poppingSlot ? poppingSlot : nil
  }

  /// Whether the top page of the stack slides in, such as after a push.
  private var isPushing: Bool {
    topSlot.slides.isSliding
  }

  /// Starts a swipe, which follows the finger.
  ///
  /// A touch on the page popped last grabs it where it shows, without going back. Any other touch asks to go back with
  /// `onBack`, and catches the pop where it shows, also of a page that is pushed, which goes back from where it shows.
  /// The root page and a page that opts out with `navigationCanSwipeBack` don't swipe back.
  ///
  /// - Returns: Whether the swipe starts.
  func beginSwipe() -> Bool {
    if swipe == nil, swipeTouchPage == .popping, let slot = swipeTouchPoppingSlot, slot === poppingSlot {
      catchPop(of: slot, over: topSlot, arrival: nil)
      return true
    }
    guard canBeginSwipe else {
      return false
    }

    let slot = topSlot
    let slotBelow = stackSlots[stackSlots.count - 2]
    // where the page would be without the pop, such as on its way in after the page over it was popped
    let arrival = PageTransition.slidingPosition(of: slot.hostView.unsafeLayer)
    guard onBack?() == true else {
      return false
    }
    guard slot.isLeaving else {
      ChouTi.assertFailure("onBack returned true without popping")
      return false
    }
    guard slot.slides.isSliding, topSlot === slotBelow else {
      // the pop ended without animation, so there is nothing to drag, or a page pushed or popped as it appeared
      return false
    }
    catchPop(of: slot, over: slotBelow, arrival: arrival)
    return true
  }

  /// Catches the pop of a page where it shows, for the swipe to follow the finger.
  ///
  /// - Parameters:
  ///   - slot: The slot of the page that the pop takes away.
  ///   - slotBelow: The slot of the page that the pop shows.
  ///   - arrival: The block that returns the position that the page would show without the pop that the swipe started, or
  ///     `nil` for a page that the swipe grabs as it leaves.
  private func catchPop(of slot: PageSlot, over slotBelow: PageSlot, arrival: (() -> CGPoint)?) {
    // the bar lays out the content that the pages set as they started to appear, so its items are caught where they belong
    barView?.layoutIfNeeded()

    swipe = NavigationSwipe(
      size: bounds.size,
      slot: slot,
      page: catchForSwipe(slot, from: bounds),
      pageArrival: arrival.map { arrival in { arrival().x } },
      tracks: [catchForSwipe(slotBelow, from: coveredFrame), slot.hostView.catchShadowForSwipe()]
        + (barView?.catchForSwipe(poppedPage: slot.page, onLayout: { [weak self] in self?.swipe?.relayout($0) }) ?? [])
    )
  }

  /// Catches a page where it shows on screen, for a swipe.
  ///
  /// - Parameters:
  ///   - slot: The page's slot.
  ///   - startFrame: The frame of the page where the pop starts. The pop ends where the page slides to now.
  /// - Returns: How the page moves with the swipe.
  private func catchForSwipe(_ slot: PageSlot, from startFrame: CGRect) -> SwipeTrack {
    let layer = slot.hostView.unsafeLayer
    let start = layer.position(from: startFrame).x
    let end = layer.position.x
    let position = slot.slides.catchForSwipe()
    return SwipeTrack(
      layer: layer,
      y: position.y,
      x: SwipeTrack.Line(start: start, caught: position.x, end: end),
      opacity: nil,
      release: { _ in slot.slides.release() }
    )
  }

  /// Drags the swipe with the finger.
  ///
  /// - Parameters:
  ///   - translation: How far the finger moved to the right since the swipe began.
  ///   - velocity: How fast the finger moves to the right, in points per second.
  func dragSwipe(by translation: CGFloat, velocity: CGFloat) {
    swipe?.drag(by: translation, velocity: velocity)
  }

  /// Ends the swipe as the finger lets go: the pop finishes, or is cancelled, by where the page is and how fast it moves.
  ///
  /// - Parameters:
  ///   - translation: How far the finger moved to the right since the swipe began.
  ///   - velocity: How fast the finger moves to the right, in points per second.
  func endSwipe(by translation: CGFloat, velocity: CGFloat) {
    guard let swipe else {
      return
    }
    swipe.drag(by: translation, velocity: velocity)
    letGo(of: swipe, isFinishing: swipe.isFinishing)
  }

  /// Cancels the swipe, such as when the system takes the touch, so the page goes back.
  func cancelSwipe() {
    guard let swipe else {
      return
    }
    letGo(of: swipe, isFinishing: false)
  }

  override public func didMoveToWindow() {
    super.didMoveToWindow()
    if window == nil {
      // a finger can't drag a page outside the window, and the page comes back there without a slide, which ends the
      // slides that the swipe stopped, so they don't keep the pages
      cancelSwipe()
    }
  }

  /// Finishes the swipe before a push or a pop from code, so the swiped pop finishes by itself, and the recognizer
  /// stops following the finger.
  private func finishSwipe() {
    guard let swipe else {
      return
    }
    letGo(of: swipe, isFinishing: true)
    stopSwipeRecognizer()
  }

  /// Stops the swipe recognizer's touch, so it cancels.
  private func stopSwipeRecognizer() {
    swipeRecognizer.isEnabled = false
    swipeRecognizer.isEnabled = swipeBack != .off
  }

  /// Lets go of the parts of the swiped pop, which go on as fast as the finger moved them.
  ///
  /// - Parameters:
  ///   - swipe: The swipe.
  ///   - isFinishing: Whether the pop finishes, or the page comes back.
  private func letGo(of swipe: NavigationSwipe, isFinishing: Bool) {
    self.swipe = nil
    barView?.endSwipe()
    swipe.letGo()
    if !isFinishing, let page = swipe.slot.page as? NavigationPageType {
      // the page turns around, as when it's pushed again while it slides out, which lets go of what the push moves
      push(page, animated: true, completion: nil)
    }
    swipe.release()
  }

  /// Runs the swipe's display link while there is a swipe.
  private func updateSwipeDisplayLink() {
    guard swipe != nil else {
      swipeDisplayLink?.invalidate()
      swipeDisplayLink = nil
      return
    }
    guard swipeDisplayLink == nil else {
      return
    }
    let displayLink = CADisplayLink(target: SwipeDisplayLinkTarget(navigationView: self), selector: #selector(SwipeDisplayLinkTarget.step(_:)))
    if #available(iOS 15.0, *) {
      displayLink.preferredFrameRateRange = Animations.preferredFrameRateRange
    }
    displayLink.add(to: .main, forMode: .common)
    swipeDisplayLink = displayLink
  }

  /// Follows the swipe recognizer.
  ///
  /// - Parameter recognizer: The recognizer.
  @objc private func handleSwipe(_ recognizer: UIPanGestureRecognizer) {
    if recognizer.state == .began {
      // the page starts from where it was caught, wherever the finger is
      recognizer.setTranslation(.zero, in: self)
    }
    followSwipe(
      recognizer.state,
      translation: recognizer.translation(in: self).x,
      velocity: recognizer.velocity(in: self).x,
      time: CACurrentMediaTime()
    )
  }

  /// Follows a state of the swipe recognizer.
  ///
  /// - Parameters:
  ///   - state: The state.
  ///   - translation: How far the finger moved to the right since the swipe began.
  ///   - velocity: How fast the finger moves to the right, in points per second.
  ///   - time: The time of the state.
  func followSwipe(_ state: UIGestureRecognizer.State, translation: CGFloat, velocity: CGFloat, time: TimeInterval) {
    switch state {
    case .changed:
      swipeMoveTime = time
      dragSwipe(by: translation, velocity: velocity)
    case .ended:
      // the recognizer keeps the last velocity when the finger rests before it lifts
      let isResting = time - swipeMoveTime > Constants.swipeRestingTime
      endSwipe(by: translation, velocity: isResting ? 0 : velocity)
    case .cancelled,
         .failed:
      cancelSwipe()
    case .began:
      swipeMoveTime = time
      guard beginSwipe() else {
        // the router refuses to go back, or the pop has nothing to drag, so the touch goes nowhere
        stopSwipeRecognizer()
        return
      }
    case .possible:
      break
    @unknown default:
      cancelSwipe()
    }
  }
  #endif

  // MARK: - Bar

  /// Shows the top page's content in the bar, and follows its changes.
  ///
  /// - Parameter transition: How the bar goes to the content.
  private func updateBar(_ transition: NavigationBar.Transition) {
    guard let barView else {
      return
    }

    let slot = topSlot
    let content = barContent(of: slot)
    let previousSlot = stackSlots.dropLast().last
    let previousContent = previousSlot.flatMap { barContent(of: $0) }
    let backTitle = previousSlot.map { _ in previousContent?.value.title ?? "" }
    let shownContent = content?.value ?? NavigationBarContent()
    barView.frame = barFrame // the bar animates at its size, even before the first layout
    barView.show(shownContent, of: slot.page, backTitle: backTitle, transition: transition)
    showBarShadow(shownContent, over: slot)
    if let previousSlot, let previousContent {
      showBarShadow(previousContent.value, over: previousSlot)
    }
    barContentObservations = [
      content?.observe { [weak self, weak barView, weak slot] content in
        barView?.update(content)
        if let self, let slot {
          showBarShadow(content, over: slot)
        }
      },
      previousContent?.observe { [weak self, weak barView, weak previousSlot] content in
        barView?.update(backTitle: content.title)
        if let self, let previousSlot {
          showBarShadow(content, over: previousSlot)
        }
      },
    ].compactMap { $0 }
  }

  /// Shows the bar's shadow over the top of a page while the page's bar content has one, so the shadow slides along
  /// with the page.
  ///
  /// - Parameters:
  ///   - content: The bar's content for the page.
  ///   - slot: The page's slot.
  private func showBarShadow(_ content: NavigationBarContent, over slot: PageSlot) {
    slot.hostView.barShadowHeight = content.hasShadow ? barFrame.height : nil
  }

  /// The bar content of a slot's page.
  ///
  /// - Parameter slot: The slot.
  /// - Returns: The bar content, or `nil` if the page isn't a navigation page.
  private func barContent(of slot: PageSlot) -> Binding<NavigationBarContent>? {
    (slot.page as? NavigationPageType)?.navigationBarContent
  }

  // MARK: - Hierarchy

  /// Adds the pages that can be seen, and removes the others.
  private func updateHierarchy() {
    for slot in slots where slot.isLeaving && !slot.slides.isSliding {
      slot.hostView.removePageView()
      slot.hostView.removeFromSuperview()
    }
    slots.removeAll { $0.isLeaving && !$0.slides.isSliding }

    // from the top down, a page in the stack covers the pages below it once it's in place
    var visibleViews: [View] = []
    var isCovered = false
    for slot in slots.reversed() where slot.isLeaving || !isCovered {
      visibleViews.insert(slot.hostView, at: 0)
      isCovered = isCovered || (!slot.isLeaving && !slot.slides.isSliding)
    }
    // a page that comes back slides in from under the page over it
    updateSubviews(of: slots.map(\.hostView), visible: visibleViews, willAdd: { $0.frame = coveredFrame })
  }

  /// Moves a page's view over the other pages, and under the bar.
  ///
  /// - Parameter hostView: The page's view.
  private func moveToTop(_ hostView: View) {
    guard let barView else {
      if subviews.last !== hostView {
        addSubview(hostView)
      }
      return
    }
    if subviews.dropLast().last !== hostView {
      #if canImport(AppKit)
      addSubview(hostView, positioned: .below, relativeTo: barView)
      #endif
      #if canImport(UIKit)
      insertSubview(hostView, belowSubview: barView)
      #endif
    }
  }

  // MARK: - Keys

  #if canImport(AppKit)
  /// Presses the bar's button that the left arrow key is a shortcut of, such as the back button, with the key that the
  /// focused view and the views around it inside pass on.
  ///
  /// AppKit's window turns a key that no view takes into an action, which goes up from the focused view. So a list
  /// that scrolls left and right keeps the key, also at its left edge, while a list that scrolls only up and down
  /// passes it on.
  override public func moveLeft(_ sender: Any?) {
    pressBarButton(orPass: #selector(moveLeft(_:)), sender)
  }

  /// Presses the bar's button that the right arrow key is a shortcut of, with the key that the focused view and the
  /// views around it inside pass on.
  override public func moveRight(_ sender: Any?) {
    pressBarButton(orPass: #selector(moveRight(_:)), sender)
  }

  /// Presses the bar's button that the up arrow key is a shortcut of, with the key that the focused view and the views
  /// around it inside pass on.
  override public func moveUp(_ sender: Any?) {
    pressBarButton(orPass: #selector(moveUp(_:)), sender)
  }

  /// Presses the bar's button that the down arrow key is a shortcut of, with the key that the focused view and the
  /// views around it inside pass on.
  override public func moveDown(_ sender: Any?) {
    pressBarButton(orPass: #selector(moveDown(_:)), sender)
  }

  /// Presses the bar's button that the current key is a shortcut of, or passes the key's action on to the views around.
  ///
  /// - Parameters:
  ///   - action: The action of the key.
  ///   - sender: The sender of the action.
  private func pressBarButton(orPass action: Selector, _ sender: Any?) {
    if let event = NSApp?.currentEvent, event.type == .keyDown, barView?.pressButton(with: event) == true {
      return
    }
    nextResponder?.tryToPerform(action, with: sender)
  }
  #endif

  // MARK: - Layout

  override public func layoutSubviews() {
    super.layoutSubviews()

    #if os(iOS)
    if let swipe, swipe.size != bounds.size {
      // the swipe's tracks are for the old size, so the pop finishes before the parts get their new frames, which they
      // then slide with
      finishSwipe()
    }
    #endif

    for slot in slots where slot.hostView.superview === self {
      slot.hostView.frame = frame(of: slot)
    }
    #if os(iOS)
    // the swipe moves the pages that it caught
    swipe?.apply()
    #endif
    barView?.frame = barFrame
    ChouTi.assert(barView?.isHidden != true, "the navigation bar can't be hidden")
  }

  /// The frame that the bar is in.
  private var barFrame: CGRect {
    CGRect(x: bounds.minX, y: bounds.minY, width: bounds.width, height: NavigationBar.defaultHeight)
  }

  /// The frame that a slot is in, or slides to.
  ///
  /// A page that slides in fills the view, so it slides relative to the view's left edge. A page that slides out keeps
  /// its width beyond the view, so it slides relative to the view's right edge.
  ///
  /// - Parameter slot: The slot.
  /// - Returns: The frame.
  private func frame(of slot: PageSlot) -> CGRect {
    if slot.isLeaving {
      return CGRect(x: bounds.maxX, y: bounds.minY, width: slot.hostView.frame.width, height: bounds.height)
    }
    return slot === topSlot ? bounds : coveredFrame
  }

  /// The frame of a page that is under another one.
  private var coveredFrame: CGRect { bounds.translate(dx: -bounds.width / 3) }

  // MARK: - Swipe Touch

  #if os(iOS)
  /// The page that a touch that can start a swipe lands on.
  private enum SwipeTouchPage {

    /// The top page at rest, or a page under the ones that move, which the swipe pops.
    case top

    /// The top page as it slides in, which the swipe catches.
    case pushing

    /// The page popped last, where it shows, which the swipe grabs.
    case popping
  }
  #endif

  // MARK: - Constants

  #if os(iOS)
  private enum Constants {

    /// How far from the left edge a swipe back can start, in points.
    static let swipeEdgeWidth: CGFloat = 20

    /// How long the finger must stay still before it lifts for the swipe to end without its last velocity, in seconds.
    static let swipeRestingTime: TimeInterval = 0.1
  }
  #endif
}

#if os(iOS)
/// The target of a swipe's display link, which asks for a frame rate, and moves the swipe on with a page that it caught on
/// its way in.
@MainActor
private final class SwipeDisplayLinkTarget: NSObject {

  /// The navigation view whose swipe the display link runs for.
  private weak var navigationView: NavigationView?

  /// Initialize a target.
  ///
  /// - Parameter navigationView: The navigation view whose swipe the display link runs for.
  init(navigationView: NavigationView) {
    self.navigationView = navigationView
  }

  /// Moves the swipe's parts on with a page that it caught on its way in, or stops the display link once the navigation
  /// view is gone, as its swipe then never ends.
  ///
  /// - Parameter displayLink: The display link.
  @objc func step(_ displayLink: CADisplayLink) {
    guard let navigationView else {
      displayLink.invalidate()
      return
    }
    navigationView.swipe?.step()
  }
}

/// Lets a navigation view's swipe recognizer start only with a touch that can start a swipe back, and only when the
/// finger moves to the right and the top page can swipe back. The scroll views in the pages and around the navigation
/// view wait for it, and so does the swipe of a navigation view around it. In `.full`, it waits for the other drags of
/// the pages.
private final class SwipeRecognizerDelegate: NSObject, UIGestureRecognizerDelegate {

  weak var navigationView: NavigationView?

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    guard let navigationView else {
      return false
    }
    return navigationView.receiveSwipeTouch(at: touch.location(in: navigationView), on: touch.view)
  }

  func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard let navigationView, let recognizer = gestureRecognizer as? UIPanGestureRecognizer else {
      return false
    }
    return navigationView.shouldBeginSwipe(velocity: recognizer.velocity(in: navigationView))
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer) -> Bool {
    navigationView?.swipeWaits(for: otherGestureRecognizer) ?? false
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
    guard let navigationView, let otherView = otherGestureRecognizer.view else {
      return false
    }
    if let scrollView = otherView as? UIScrollView, otherGestureRecognizer === scrollView.panGestureRecognizer {
      // a scroll view waits for the swipe to start or fail, so they don't both move with the finger
      return scrollView.isDescendant(of: navigationView) || navigationView.isDescendant(of: scrollView)
    }
    if let outerView = otherView as? NavigationView, otherGestureRecognizer === outerView.swipeRecognizer {
      // the innermost navigation view swipes back first
      return outerView !== navigationView && navigationView.isDescendant(of: outerView)
    }
    return false
  }
}
#endif
