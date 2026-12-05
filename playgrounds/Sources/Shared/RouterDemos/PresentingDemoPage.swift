//
//  PresentingDemoPage.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/4/26.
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
import ComposeUI

import ChouTiUI

/// A page that presents and dismisses pages with a `PresentingView`.
final class PresentingDemoPage: BaseView, RouterViewItemType {

  /// The presenting view that shows the page. Set it on the root page after making the presenting view.
  weak var presentingView: PresentingView?

  private let depth: Int

  init(title: String, color: Color, depth: Int = 0, presentingView: PresentingView? = nil) {
    self.depth = depth
    self.presentingView = presentingView

    super.init(frame: .zero)

    let pageView = RouterDemoPageView(title: title, color: color, buttons: [
      RouterDemoPageView.Button("Present", action: { [weak self] in self?.present() }),
      RouterDemoPageView.Button("Dismiss", isEnabled: depth > 0, action: { [weak self] in self?.dismiss() }),
    ])
    addSubview(pageView)
    pageView.makeFullSizeInSuperView()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  private func present() {
    let page = PresentingDemoPage(title: "Page \(depth + 1)", color: RouterDemoPageView.color(depth: depth), depth: depth + 1, presentingView: presentingView)
    presentingView?.present(page, animated: true, completion: nil)
  }

  private func dismiss() {
    presentingView?.dismiss(animated: true, completion: nil)
  }
}
