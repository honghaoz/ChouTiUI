//
//  NavigationViewType.swift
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

/// A view that shows a stack of pages, which a router pushes and pops.
///
/// It must pass the appearance events it gets to its top page, and send the pages that it pushes and pops their events.
/// A `RouterPageAppearanceCoordinator` does both.
@MainActor
public protocol NavigationViewType: RouterPageType {

  /// Pushes a page onto the stack.
  ///
  /// It can be called during other pushes and pops, also with the page that is being popped. A call without animation from
  /// a page's appearance event in the same instant isn't supported. A router's calls are never in the same instant.
  ///
  /// - Parameters:
  ///   - page: The page to push.
  ///   - animated: Whether to animate the push.
  ///   - completion: The block to call once the push finishes. It must always be called exactly once, on the
  ///     main thread.
  func push(_ page: NavigationPageType, animated: Bool, completion: BlockVoid?)

  /// Pops the top page off the stack. Popping the root page does nothing.
  ///
  /// A pop that a swipe drags can be cancelled, and still completes, with the page left on top.
  ///
  /// - Parameters:
  ///   - animated: Whether to animate the pop.
  ///   - completion: The block to call once the pop finishes, or right away if there is nothing to pop. It must always
  ///     be called exactly once, on the main thread.
  func pop(animated: Bool, completion: BlockVoid?)

  /// The pages in the stack, from the root page to the top page. A page that is being popped isn't in it.
  var pages: [NavigationPageType] { get }

  /// The block to call when the user asks to go back, such as with the back button or a swipe.
  ///
  /// It returns whether the router pops, which it does with `pop(animated:completion:)` before it returns. The navigation
  /// view still never pops by itself. Its router sets the block, and pops when it can.
  var onBack: (() -> Bool)? { get set }
}
