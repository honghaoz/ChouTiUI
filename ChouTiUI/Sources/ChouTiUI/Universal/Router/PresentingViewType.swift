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
/// It must pass the appearance events it gets to its top page. A presented child router gets its parent router's events
/// only this way, since the top page is the child router's hosting view. A
/// `RouterPageAppearanceCoordinator` does this.
@MainActor
public protocol PresentingViewType: RouterPageType {

  /// Presents a page over the current top page, and sends both pages their appearance events.
  ///
  /// It can be called during a dismissal, also with the page that is being dismissed, and from a page's appearance event.
  /// The root page must stay inside the presenting view, or have no superview.
  ///
  /// - Parameters:
  ///   - page: The page to present.
  ///   - animated: Whether to animate the presentation.
  ///   - completion: The block to call once the presentation finishes, after the pages got their events. It must always be
  ///     called exactly once, on the main thread.
  func present(_ page: RouterPageType, animated: Bool, completion: BlockVoid?)

  /// Dismisses the top presented page, removes it, and sends it and the new top page their appearance events.
  ///
  /// It can be called during a presentation, and from a page's appearance event. The presentation of a page completes
  /// before its dismissal does, unless both begin in the same instant, or an event of that presentation dismisses the page
  /// without animation. A router's calls are never in the same instant, and a call without animation from an event in the
  /// same instant isn't supported.
  ///
  /// - Parameters:
  ///   - animated: Whether to animate the dismissal.
  ///   - completion: The block to call once the dismissal finishes, after the pages got their events, or right away if
  ///     nothing is presented. It must always be called exactly once, on the main thread.
  func dismiss(animated: Bool, completion: BlockVoid?)

  /// The root page and the presented pages, from the bottom to the top. A page that is being dismissed isn't in it.
  var pages: [RouterPageType] { get }
}
