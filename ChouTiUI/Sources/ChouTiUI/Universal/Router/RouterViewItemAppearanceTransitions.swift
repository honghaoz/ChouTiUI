//
//  RouterViewItemAppearanceTransitions.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/1/26.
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

/// Tracks the appearance of the items that a container view moves in and out, while their transitions overlap.
///
/// A transition starts an item's appearing or disappearing. When the last transition that involves an item ends, the
/// item settles into the "did" state of the way it last headed, so an item that is turned around mid-transition ends
/// where the latest transition sends it.
public final class RouterViewItemAppearanceTransitions {

  /// The number of unfinished transitions of each item, keyed by the item's view.
  private var pendingCounts: [ObjectIdentifier: Int] = [:]

  /// Whether no transition is pending.
  public var isEmpty: Bool { pendingCounts.isEmpty }

  public init() {}

  /// Starts a transition that makes the item disappear.
  ///
  /// The item gets `viewWillDisappear` unless it is already disappearing or disappeared.
  ///
  /// - Parameter item: The item.
  public func beginDisappearing(_ item: RouterViewItemType) {
    item.updateViewAppearance(to: .viewWillDisappear)
    pendingCounts[ObjectIdentifier(item.view), default: 0] += 1
  }

  /// Starts a transition that makes the item appear.
  ///
  /// The item gets `viewWillAppear` unless it is already appearing or appeared.
  ///
  /// - Parameter item: The item.
  public func beginAppearing(_ item: RouterViewItemType) {
    item.updateViewAppearance(to: .viewWillAppear)
    pendingCounts[ObjectIdentifier(item.view), default: 0] += 1
  }

  /// Ends one transition of the item.
  ///
  /// When it is the item's last pending transition, an appearing item gets `viewDidAppear` and a disappearing item
  /// gets `viewDidDisappear`.
  ///
  /// - Parameter item: The item.
  public func end(_ item: RouterViewItemType) {
    let key = ObjectIdentifier(item.view)
    guard let count = pendingCounts[key] else {
      ChouTi.assertFailure("ending a transition that didn't begin")
      return
    }

    guard count == 1 else {
      pendingCounts[key] = count - 1
      return
    }

    pendingCounts[key] = nil
    item.updateViewAppearance(to: item.viewAppearance.value.isAppearingOrAppeared ? .viewDidAppear : .viewDidDisappear)
  }
}
