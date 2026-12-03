//
//  PresentingViewType.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 11/3/21.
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

import Foundation

import ChouTi

/// A view type that can be used as a presenting view.
///
/// It must pass the appearance events it gets to its top item. A presented child router gets its parent router's events
/// only this way, since the top item is the child router's hosting view. A
/// `RouterViewItemAppearanceCoordinator` does this.
@MainActor
public protocol PresentingViewType: View, RouterViewItemType {

  /// Presents an item over the current top item, and sends both items their appearance events.
  ///
  /// It can be called during a dismissal, also with the item that is being dismissed, and from an item's appearance event.
  /// The root item's view must stay inside the presenting view, or have no superview.
  ///
  /// - Parameters:
  ///   - item: The item to present.
  ///   - animated: Whether to animate the presentation.
  ///   - completion: The block to call once the presentation finishes, after both items got their last events. An item
  ///     that an overlapping call still moves gets its last event with that call. The block must always be called exactly
  ///     once, on the main thread, since a router takes its root view back only after that.
  func present(_ item: RouterViewItemType, animated: Bool, completion: BlockVoid?)

  /// Dismisses the top presented item, removes its view, and sends it and the new top item their appearance events.
  ///
  /// It can be called during a presentation, and from an item's appearance event.
  ///
  /// - Parameters:
  ///   - animated: Whether to animate the dismissal.
  ///   - completion: The block to call once the dismissal finishes, after both items got their last events, or right
  ///     away if nothing is presented. An item that an overlapping call still moves gets its last event with that call.
  ///     The block must always be called exactly once, on the main thread, since a router takes its root view back only
  ///     after that.
  func dismiss(animated: Bool, completion: BlockVoid?)
}
