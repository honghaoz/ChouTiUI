//
//  RouterPageAppearanceCoordinator.swift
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

import ChouTi

/// Sends the pages that a container view shows their appearance events.
///
/// A page is never more visible than its container view. For example, a page that is pushed while the container view
/// is hidden gets no event until the container view appears. And a page whose push ends while the container view is
/// disappearing waits for the container view to disappear.
///
/// A container view, such as a presenting view or a navigation view, makes a coordinator with its first page, and tells
/// it when transitions begin and end. Transitions can overlap.
///
/// Example:
/// ```swift
/// appearanceCoordinator.begin(from: oldPage, to: newPage)
/// animate {
///   appearanceCoordinator.end(from: oldPage, to: newPage)
/// }
/// ```
public final class RouterPageAppearanceCoordinator {

  /// Where a page is in the container view. The container view's events reach the pages in the order of these cases.
  private enum Placement: CaseIterable {
    case leaving
    case arriving
    case shown
  }

  private struct Entry {

    let page: RouterPageType
    var placement: Placement
    var pendingTransitionCount: Int

    /// Orders the pages by when they came in.
    let order: Int
  }

  /// The pages that aren't hidden, keyed by the page.
  private var entries: [ObjectIdentifier: Entry] = [:]

  /// The order of the next page that comes in.
  private var nextOrder = 0

  /// The container view's appearance, which doesn't retain the view.
  private let containerAppearance: any BindingType<RouterPageAppearance>

  /// The container view, which the coordinator doesn't retain.
  private weak var container: RouterPageType?

  private var containerObservation: BindingObservation?

  /// Whether no transition is pending.
  public var isIdle: Bool { entries.values.allSatisfy { $0.pendingTransitionCount == 0 } }

  /// Initialize a coordinator for a container view.
  ///
  /// It doesn't send the first page an event until the container view's appearance changes, since the page can already
  /// be visible in another container view that this one replaces.
  ///
  /// - Parameters:
  ///   - container: The container view. The coordinator doesn't retain it.
  ///   - page: The page that the container view shows first.
  public init(container: RouterPageType, page: RouterPageType) {
    containerAppearance = container.viewAppearance
    self.container = container
    setEntry(page, .shown, pendingTransitionCount: 0)
    containerObservation = containerAppearance.observe { [weak self] _ in
      self?.sendContainerAppearance()
    }
  }

  /// Begins a transition from one page to another.
  ///
  /// - Parameters:
  ///   - leavingPage: The page that the transition hides.
  ///   - arrivingPage: The page that the transition shows.
  public func begin(from leavingPage: RouterPageType, to arrivingPage: RouterPageType) {
    assertOnMainThread()
    // place both pages before either gets an event, since its observer can begin another transition
    place(leavingPage, .leaving)
    place(arrivingPage, .arriving)
    sendAppearance(to: leavingPage)
    sendAppearance(to: arrivingPage)
  }

  /// Ends a transition that began with the same pages.
  ///
  /// A page that other transitions still move waits for them. Then it ends where the latest transition moves it.
  ///
  /// - Parameters:
  ///   - leavingPage: The page that the transition hides.
  ///   - arrivingPage: The page that the transition shows.
  public func end(from leavingPage: RouterPageType, to arrivingPage: RouterPageType) {
    assertOnMainThread()
    settle(leavingPage)
    settle(arrivingPage)
    sendAppearance(to: leavingPage)
    sendAppearance(to: arrivingPage)
  }

  /// Shows a page in place of another one, without a transition.
  ///
  /// - Parameters:
  ///   - oldPage: The page to hide. No transition should move it.
  ///   - newPage: The page to show.
  public func replace(_ oldPage: RouterPageType, with newPage: RouterPageType) {
    assertOnMainThread()
    ChouTi.assert(entries[key(oldPage)]?.pendingTransitionCount ?? 0 == 0, "replacing a page that a transition moves")
    entries[key(oldPage)] = nil
    // a transition can still move the new page
    let count = entries[key(newPage)]?.pendingTransitionCount ?? 0
    setEntry(newPage, .shown, pendingTransitionCount: count)
    sendAppearance(to: oldPage)
    sendAppearance(to: newPage)
  }

  // MARK: - Private

  /// The key of a page's entry.
  ///
  /// - Parameter page: The page.
  /// - Returns: The key.
  private func key(_ page: RouterPageType) -> ObjectIdentifier {
    ObjectIdentifier(page)
  }

  /// Moves a page for a transition that begins.
  ///
  /// - Parameters:
  ///   - page: The page.
  ///   - placement: Where the transition moves the page.
  private func place(_ page: RouterPageType, _ placement: Placement) {
    let count = entries[key(page)]?.pendingTransitionCount ?? 0
    setEntry(page, placement, pendingTransitionCount: count + 1)
  }

  /// Sets a page's entry, and keeps the order of a page that is already there.
  ///
  /// - Parameters:
  ///   - page: The page.
  ///   - placement: Where the page is.
  ///   - pendingTransitionCount: The number of transitions that move the page.
  private func setEntry(_ page: RouterPageType, _ placement: Placement, pendingTransitionCount: Int) {
    let order: Int
    if let entry = entries[key(page)] {
      order = entry.order
    } else {
      order = nextOrder
      nextOrder += 1
    }
    entries[key(page)] = Entry(page: page, placement: placement, pendingTransitionCount: pendingTransitionCount, order: order)
  }

  /// Moves a page for a transition that ends. A page that other transitions still move stays where it is.
  ///
  /// - Parameter page: The page.
  private func settle(_ page: RouterPageType) {
    guard var entry = entries[key(page)], entry.pendingTransitionCount > 0 else {
      ChouTi.assertFailure("ending a transition that didn't begin")
      return
    }

    entry.pendingTransitionCount -= 1
    if entry.pendingTransitionCount == 0 {
      switch entry.placement {
      case .arriving,
           .shown:
        entry.placement = .shown
      case .leaving:
        entries[key(page)] = nil
        return
      }
    }
    entries[key(page)] = entry
  }

  /// Sends the container view's new appearance on to the pages.
  private func sendContainerAppearance() {
    let currentEntries = entries.values.sorted { $0.order < $1.order }
    for placement in Placement.allCases {
      // a page's observer can begin a transition, so `sendAppearance` looks each page up again
      for entry in currentEntries where entry.placement == placement {
        sendAppearance(to: entry.page)
      }
    }
  }

  /// Sends a page the events that bring it to the appearance for where it is now.
  ///
  /// - Parameter page: The page.
  private func sendAppearance(to page: RouterPageType) {
    // the pages of a container view that went away are hidden
    let containerAppearance = container == nil ? .viewDidDisappear : containerAppearance.value
    switch entries[key(page)]?.placement {
    case .shown:
      page.updateViewAppearance(to: containerAppearance)
    case .arriving:
      page.updateViewAppearance(to: containerAppearance.isAppearingOrAppeared ? .viewWillAppear : containerAppearance)
    case .leaving:
      page.updateViewAppearance(to: containerAppearance.isDisappeared ? .viewDidDisappear : .viewWillDisappear)
    case .none:
      page.updateViewAppearance(to: .viewDidDisappear)
    }
  }
}
