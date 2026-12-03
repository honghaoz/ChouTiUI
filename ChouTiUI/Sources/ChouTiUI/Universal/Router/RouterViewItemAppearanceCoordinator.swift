//
//  RouterViewItemAppearanceCoordinator.swift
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

/// Sends the items that a container view shows their appearance events.
///
/// An item is never more visible than its container view. For example, an item that is pushed while the container view
/// is hidden gets no event until the container view appears. And an item whose push ends while the container view is
/// disappearing waits for the container view to disappear.
///
/// A container view, such as a presenting view or a navigation view, makes a coordinator with its first item, and tells
/// it when transitions begin and end. Transitions can overlap.
///
/// Example:
/// ```swift
/// appearanceCoordinator.begin(from: oldItem, to: newItem)
/// animate {
///   appearanceCoordinator.end(from: oldItem, to: newItem)
/// }
/// ```
public final class RouterViewItemAppearanceCoordinator {

  /// Where an item is in the container view. The container view's events reach the items in the order of these cases.
  private enum Placement: CaseIterable {
    case leaving
    case arriving
    case shown
  }

  private struct Entry {

    let item: RouterViewItemType
    var placement: Placement
    var pendingTransitionCount: Int

    /// Orders the items by when they came in.
    let order: Int
  }

  /// The items that aren't hidden, keyed by the item's view.
  private var entries: [ObjectIdentifier: Entry] = [:]

  /// The order of the next item that comes in.
  private var nextOrder = 0

  /// The container view's appearance, which doesn't retain the view.
  private let containerAppearance: any BindingType<RouterViewItemAppearance>

  /// The container's view, which tells whether the container is still there. The container item itself can go away.
  private weak var containerView: View?

  private var containerObservation: BindingObservation?

  /// Whether no transition is pending.
  public var isIdle: Bool { entries.values.allSatisfy { $0.pendingTransitionCount == 0 } }

  /// Initialize a coordinator for a container view.
  ///
  /// It doesn't send the first item an event until the container view's appearance changes, since the item can already
  /// be visible in another container view that this one replaces.
  ///
  /// - Parameters:
  ///   - container: The container view. The coordinator doesn't retain it. Its `view` must stay the same.
  ///   - item: The item that the container view shows first.
  public init(container: RouterViewItemType, item: RouterViewItemType) {
    containerAppearance = container.viewAppearance
    containerView = container.view
    setEntry(item, .shown, pendingTransitionCount: 0)
    containerObservation = containerAppearance.observe { [weak self] _ in
      self?.sendContainerAppearance()
    }
  }

  /// Begins a transition from one item to another.
  ///
  /// - Parameters:
  ///   - leavingItem: The item that the transition hides.
  ///   - arrivingItem: The item that the transition shows.
  public func begin(from leavingItem: RouterViewItemType, to arrivingItem: RouterViewItemType) {
    assertOnMainThread()
    // place both items before either gets an event, since its observer can begin another transition
    place(leavingItem, .leaving)
    place(arrivingItem, .arriving)
    sendAppearance(to: leavingItem)
    sendAppearance(to: arrivingItem)
  }

  /// Ends a transition that began with the same items.
  ///
  /// An item that other transitions still move waits for them. Then it ends where the latest transition moves it.
  ///
  /// - Parameters:
  ///   - leavingItem: The item that the transition hides.
  ///   - arrivingItem: The item that the transition shows.
  public func end(from leavingItem: RouterViewItemType, to arrivingItem: RouterViewItemType) {
    assertOnMainThread()
    settle(leavingItem)
    settle(arrivingItem)
    sendAppearance(to: leavingItem)
    sendAppearance(to: arrivingItem)
  }

  /// Shows an item in place of another one, without a transition.
  ///
  /// - Parameters:
  ///   - oldItem: The item to hide. No transition should move it.
  ///   - newItem: The item to show.
  public func replace(_ oldItem: RouterViewItemType, with newItem: RouterViewItemType) {
    assertOnMainThread()
    ChouTi.assert(entries[key(oldItem)]?.pendingTransitionCount ?? 0 == 0, "replacing an item that a transition moves")
    entries[key(oldItem)] = nil
    // a transition can still move the new item
    let count = entries[key(newItem)]?.pendingTransitionCount ?? 0
    setEntry(newItem, .shown, pendingTransitionCount: count)
    sendAppearance(to: oldItem)
    sendAppearance(to: newItem)
  }

  // MARK: - Private

  /// The key of an item's entry, which belongs to the item's view. So items with the same view share an entry.
  ///
  /// - Parameter item: The item.
  /// - Returns: The key.
  private func key(_ item: RouterViewItemType) -> ObjectIdentifier {
    ObjectIdentifier(item.view)
  }

  /// Moves an item for a transition that begins.
  ///
  /// - Parameters:
  ///   - item: The item.
  ///   - placement: Where the transition moves the item.
  private func place(_ item: RouterViewItemType, _ placement: Placement) {
    let count = entries[key(item)]?.pendingTransitionCount ?? 0
    setEntry(item, placement, pendingTransitionCount: count + 1)
  }

  /// Sets an item's entry, and keeps the order of an item that is already there.
  ///
  /// - Parameters:
  ///   - item: The item.
  ///   - placement: Where the item is.
  ///   - pendingTransitionCount: The number of transitions that move the item.
  private func setEntry(_ item: RouterViewItemType, _ placement: Placement, pendingTransitionCount: Int) {
    let order: Int
    if let entry = entries[key(item)] {
      order = entry.order
    } else {
      order = nextOrder
      nextOrder += 1
    }
    entries[key(item)] = Entry(item: item, placement: placement, pendingTransitionCount: pendingTransitionCount, order: order)
  }

  /// Moves an item for a transition that ends. An item that other transitions still move stays where it is.
  ///
  /// - Parameter item: The item.
  private func settle(_ item: RouterViewItemType) {
    guard var entry = entries[key(item)], entry.pendingTransitionCount > 0 else {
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
        entries[key(item)] = nil
        return
      }
    }
    entries[key(item)] = entry
  }

  /// Sends the container view's new appearance on to the items.
  private func sendContainerAppearance() {
    let currentEntries = entries.values.sorted { $0.order < $1.order }
    for placement in Placement.allCases {
      // an item's observer can begin a transition, so `sendAppearance` looks each item up again
      for entry in currentEntries where entry.placement == placement {
        sendAppearance(to: entry.item)
      }
    }
  }

  /// Sends an item the events that bring it to the appearance for where it is now.
  ///
  /// - Parameter item: The item.
  private func sendAppearance(to item: RouterViewItemType) {
    // the items of a container view that went away are hidden
    let containerAppearance = containerView == nil ? .viewDidDisappear : containerAppearance.value
    switch entries[key(item)]?.placement {
    case .shown:
      item.updateViewAppearance(to: containerAppearance)
    case .arriving:
      item.updateViewAppearance(to: containerAppearance.isAppearingOrAppeared ? .viewWillAppear : containerAppearance)
    case .leaving:
      item.updateViewAppearance(to: containerAppearance.isDisappeared ? .viewDidDisappear : .viewWillDisappear)
    case .none:
      item.updateViewAppearance(to: .viewDidDisappear)
    }
  }
}
