//
//  RouterViewItemAppearanceProvider.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 6/21/22.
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

import Combine
import Foundation

/// Provides the appearance events that a router forwards to its top item.
final class RouterViewItemAppearanceProvider {

  /// The appearance events.
  let viewAppearancePublisher: AnyPublisher<RouterViewItemAppearance, Never>

  #if canImport(AppKit)
  /// The source that this provider makes, which nothing else keeps alive.
  private let windowSource: WindowAppearanceSource?
  #endif

  /// Provides the events of an appearance source.
  ///
  /// It keeps only the source's publisher, so a view controller that owns the router isn't retained by it.
  init(source: RouterAppearanceSource) {
    viewAppearancePublisher = source.viewAppearancePublisher
    #if canImport(AppKit)
    windowSource = nil
    #endif
  }

  /// Provides the events that a container view sends to an item, such as a child router's hosting view.
  init(item: RouterViewItemType) {
    viewAppearancePublisher = item.viewAppearance.publisher
    #if canImport(AppKit)
    windowSource = nil
    #endif
  }

  #if canImport(AppKit)
  /// Provides the events of a hosting view that appears when it enters a window and disappears when it leaves.
  init(hostingView: View) {
    let source = WindowAppearanceSource(view: hostingView)
    viewAppearancePublisher = source.viewAppearancePublisher
    windowSource = source
  }
  #else
  /// Provides the events of a view that is always visible: each subscriber gets `viewDidAppear` as the current state,
  /// which never changes.
  init() {
    viewAppearancePublisher = Just(.viewDidAppear).eraseToAnyPublisher()
  }
  #endif
}
