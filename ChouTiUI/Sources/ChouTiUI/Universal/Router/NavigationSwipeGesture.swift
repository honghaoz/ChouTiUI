//
//  NavigationSwipeGesture.swift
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

#if os(iOS)

import UIKit

/// The view whose pages a swipe gesture moves, such as a navigation view.
///
/// The view decides which page a touch acts on, from where the pages show, and whether that page can still be swiped,
/// as the pages can move between the touch and the drag. It moves the pages while the finger drags them.
@MainActor
protocol NavigationSwipeContainer: UIView {

  /// Returns the page that a touch acts on, or `nil` for a touch that can't swipe, such as one on the bar.
  ///
  /// - Parameter point: Where the touch starts, in this view.
  /// - Returns: The page that the touch acts on.
  func swipeTarget(at point: CGPoint) -> NavigationSwipeGesture.Target?

  /// Returns whether a swipe can start on a page that a touch acted on, now: the page must still be where the touch
  /// found it, and still be swipeable.
  ///
  /// - Parameter target: The page that the touch acted on.
  /// - Returns: Whether a swipe can start.
  func canSwipe(_ target: NavigationSwipeGesture.Target) -> Bool

  /// Starts a swipe on a page that a touch acted on.
  ///
  /// - Parameter target: The page that the touch acted on.
  /// - Returns: Whether the swipe starts.
  func beginSwipe(_ target: NavigationSwipeGesture.Target) -> Bool

  /// Drags the swipe with the finger.
  ///
  /// - Parameters:
  ///   - translation: How far the finger moved to the right since the swipe began.
  ///   - velocity: How fast the finger moves to the right, in points per second.
  func dragSwipe(by translation: CGFloat, velocity: CGFloat)

  /// Ends the swipe as the finger lets go.
  ///
  /// - Parameters:
  ///   - translation: How far the finger moved to the right since the swipe began.
  ///   - velocity: How fast the finger moves to the right, in points per second, or 0 if it rested before it lifted.
  func endSwipe(by translation: CGFloat, velocity: CGFloat)

  /// Cancels the swipe, such as when the system takes the touch.
  func cancelSwipe()
}

/// The swipe back gesture of a navigation view on iOS.
///
/// It decides which touches and drags start a swipe, and which other gestures go first: the controls that the finger
/// drags, the text being edited, the scroll views that can still scroll back, and the swipes of the navigation views
/// inside. It passes the finger's moves on to its container, which moves the pages.
@MainActor
final class NavigationSwipeGesture: NSObject, UIGestureRecognizerDelegate {

  /// The page that a touch acts on.
  struct Target {

    /// What the page does as the touch lands.
    enum Kind {

      /// The top page at rest, or the page under the pages that slide out, which a drag to the right pops.
      case top

      /// The top page as it slides in, which a sideways drag catches, either way.
      case pushing

      /// The page popped last, where it shows over the other pages, which a sideways drag grabs, either way, without
      /// going back.
      case popping
    }

    /// What the page does as the touch lands.
    let kind: Kind

    /// The slot of the page, which a swipe only starts on while the page is still where the touch found it.
    weak var slot: PageSlot?
  }

  /// How the user swipes back.
  var mode: NavigationView.SwipeBack {
    didSet {
      recognizer.isEnabled = mode != .off
    }
  }

  /// The recognizer of the swipe, which the container adds.
  let recognizer = UIPanGestureRecognizer()

  /// The recognizer's touch.
  private weak var touch: UITouch?

  /// The view that the recognizer's touch started on.
  private weak var touchView: View?

  /// The page that the recognizer's touch acts on.
  private var touchTarget: Target?

  /// When the recognizer last saw the finger move.
  private var moveTime: TimeInterval = 0

  /// The view whose pages the swipe moves: the recognizer's view.
  private var container: NavigationSwipeContainer? {
    recognizer.view as? NavigationSwipeContainer
  }

  /// Initialize a swipe gesture. Its container adds its recognizer.
  ///
  /// - Parameter mode: How the user swipes back.
  init(mode: NavigationView.SwipeBack) {
    self.mode = mode
    super.init()

    recognizer.addTarget(self, action: #selector(handle(_:)))
    recognizer.maximumNumberOfTouches = 1
    recognizer.delegate = self
    recognizer.isEnabled = mode != .off
  }

  /// Stops the recognizer's touch, so it cancels and the finger moves nothing until it lifts.
  func stop() {
    recognizer.isEnabled = false
    recognizer.isEnabled = mode != .off
  }

  // MARK: - Touch

  /// Takes a touch, if it can start a swipe: one on a page, near the left edge for `.edge`, unless it lands on a page
  /// that moves, which can be grabbed anywhere. In `.full`, a touch on a control that the finger drags, or on the text
  /// being edited, stays with it.
  ///
  /// - Parameters:
  ///   - point: Where the touch starts, in the container.
  ///   - view: The view that the touch starts on.
  /// - Returns: Whether the recognizer takes the touch.
  func receiveTouch(at point: CGPoint, on view: View?) -> Bool {
    guard mode != .off, let container, let target = container.swipeTarget(at: point) else {
      return false
    }
    if target.kind == .top, mode == .edge, point.x - container.bounds.minX > Constants.edgeWidth {
      return false
    }
    if mode == .full, hasView(from: view, in: container, where: Self.keepsTouch) {
      return false
    }
    touchView = view
    touchTarget = target
    return true
  }

  /// Returns whether the recognizer can begin as the finger starts to move.
  ///
  /// A touch on a page that moves grabs it when it moves sideways, either way. A touch on the top page swipes it back
  /// when it moves to the right, unless a scroll view under the finger scrolls instead in `.full`. Either way, the
  /// container checks that the page can still be swiped, since it can stop moving after the touch.
  ///
  /// The swipe starts once the recognizer begins, since it can still wait for other recognizers, and fail.
  ///
  /// - Parameter velocity: How fast the finger moves, in points per second.
  /// - Returns: Whether the recognizer can begin.
  func shouldBegin(velocity: CGPoint) -> Bool {
    guard let container, let touchTarget, container.canSwipe(touchTarget) else {
      return false
    }
    switch touchTarget.kind {
    case .top:
      return velocity.x > abs(velocity.y) && (mode != .full || !scrollViewCanScrollBack(from: touchView, in: container))
    case .pushing,
         .popping:
      return abs(velocity.x) > abs(velocity.y)
    }
  }

  /// Returns whether the swipe waits for another recognizer to fail before it starts.
  ///
  /// In `.full`, the drags of the pages go first. A scroll view waits for the swipe instead, which doesn't start while
  /// the scroll view can scroll back.
  ///
  /// - Parameter recognizer: The other recognizer.
  /// - Returns: Whether the swipe waits for it.
  func waits(for recognizer: UIGestureRecognizer) -> Bool {
    guard mode == .full, let container, recognizer is UIPanGestureRecognizer, let view = recognizer.view, view !== container, view.isDescendant(of: container) else {
      return false
    }
    if let scrollView = view as? UIScrollView, recognizer === scrollView.panGestureRecognizer {
      return false
    }
    return true
  }

  /// Returns whether another recognizer waits for the swipe to start or fail: the drag of a scroll view in the
  /// container or around it, so they don't both move with the finger, and the swipe of a container around this one,
  /// so the innermost one swipes back first.
  ///
  /// - Parameter recognizer: The other recognizer.
  /// - Returns: Whether the other recognizer waits for the swipe.
  func isWaited(by recognizer: UIGestureRecognizer) -> Bool {
    guard let container, let view = recognizer.view else {
      return false
    }
    if let scrollView = view as? UIScrollView, recognizer === scrollView.panGestureRecognizer {
      return scrollView.isDescendant(of: container) || container.isDescendant(of: scrollView)
    }
    if (recognizer.delegate as? NavigationSwipeGesture)?.recognizer === recognizer {
      return view !== container && container.isDescendant(of: view)
    }
    return false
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

  /// Returns whether a scroll view that holds a view, in the container, can scroll back to the left.
  ///
  /// - Parameters:
  ///   - view: The view.
  ///   - container: The container.
  /// - Returns: Whether a scroll view can scroll back.
  private func scrollViewCanScrollBack(from view: View?, in container: View) -> Bool {
    hasView(from: view, in: container) { view in
      guard let scrollView = view as? UIScrollView else {
        return false
      }
      return scrollView.isScrollEnabled && scrollView.contentOffset.x > -scrollView.adjustedContentInset.left
    }
  }

  /// Returns whether a view, or a view that holds it in the container, matches a condition.
  ///
  /// - Parameters:
  ///   - view: The view.
  ///   - container: The container.
  ///   - predicate: The condition.
  /// - Returns: Whether a view matches.
  private func hasView(from view: View?, in container: View, where predicate: (View) -> Bool) -> Bool {
    var view = view
    while let current = view, current !== container {
      if predicate(current) {
        return true
      }
      view = current.superview
    }
    return false
  }

  // MARK: - Moves

  /// Follows the recognizer.
  ///
  /// - Parameter recognizer: The recognizer.
  @objc private func handle(_ recognizer: UIPanGestureRecognizer) {
    guard let container else {
      return
    }
    if recognizer.state == .began {
      // the page starts from where it was caught, wherever the finger is
      recognizer.setTranslation(.zero, in: container)
    }
    follow(
      recognizer.state,
      translation: recognizer.translation(in: container).x,
      velocity: recognizer.velocity(in: container).x,
      time: CACurrentMediaTime()
    )
  }

  /// Follows a state of the recognizer, and passes the finger's moves on to the container.
  ///
  /// - Parameters:
  ///   - state: The state.
  ///   - translation: How far the finger moved to the right since the recognizer began.
  ///   - velocity: How fast the finger moves to the right, in points per second.
  ///   - time: The time of the state.
  func follow(_ state: UIGestureRecognizer.State, translation: CGFloat, velocity: CGFloat, time: TimeInterval) {
    guard let container else {
      return
    }
    switch state {
    case .began:
      moveTime = time
      guard let touchTarget, container.beginSwipe(touchTarget) else {
        // the router refuses to go back, or the page has nothing to drag, so the touch goes nowhere
        stop()
        return
      }
      cancelRecognizedGestures(in: container)
    case .changed:
      moveTime = time
      container.dragSwipe(by: translation, velocity: velocity)
    case .ended:
      // the recognizer keeps the last velocity when the finger rests before it lifts
      let isResting = time - moveTime > Constants.restingTime
      container.endSwipe(by: translation, velocity: isResting ? 0 : velocity)
    case .cancelled,
         .failed:
      container.cancelSwipe()
    case .possible:
      break
    @unknown default:
      container.cancelSwipe()
    }
  }

  /// Cancels the gestures in the container that already recognized the touch, as the swipe takes it over.
  ///
  /// A button's press recognizes along with every other gesture, so without this, it would tap as the finger lifts.
  ///
  /// - Parameter container: The container.
  private func cancelRecognizedGestures(in container: View) {
    for recognizer in touch?.gestureRecognizers ?? [] where recognizer.state == .began || recognizer.state == .changed {
      // the swipe itself, and the gestures around the container, go on
      if let view = recognizer.view, container.isDescendant(of: view) {
        continue
      }
      recognizer.isEnabled = false
      recognizer.isEnabled = true
    }
  }

  // MARK: - UIGestureRecognizerDelegate

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    guard let container else {
      return false
    }
    guard receiveTouch(at: touch.location(in: container), on: touch.view) else {
      return false
    }
    self.touch = touch
    return true
  }

  func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard let container else {
      return false
    }
    return shouldBegin(velocity: recognizer.velocity(in: container))
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer) -> Bool {
    waits(for: otherGestureRecognizer)
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
    isWaited(by: otherGestureRecognizer)
  }

  // MARK: - Constants

  private enum Constants {

    /// How far from the left edge a swipe of the top page can start in `.edge`, in points.
    static let edgeWidth: CGFloat = 20

    /// How long the finger must stay still before it lifts for the swipe to end without its last velocity, in seconds.
    static let restingTime: TimeInterval = 0.1
  }
}

#endif
