//
//  NavigationViewWindow.swift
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

import AppKit

import ChouTi

import ChouTiUI

/// A window that pushes and pops pages with a `Router` on a `NavigationView`.
class NavigationViewWindow: NSWindow {

  private let router: Router

  init() {
    let hostingView = BaseView()
    router = Router(hostingView: hostingView, viewFactory: DemoViewFactory())

    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )

    title = "Navigation View"
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    isReleasedWhenClosed = false
    center()

    contentView = hostingView
    router.start(navigationView: DemoPage(title: "Root", color: .systemTeal, router: router))
  }

  func show() {
    makeKeyAndOrderFront(nil)
  }
}

private struct DemoViewFactory: RouterViewFactory {

  func makePresentingView(rootItem: RouterViewItemType) -> PresentingViewType {
    PresentingView(rootItem: rootItem)
  }

  func makeNavigationView(rootItem: NavigationViewItemType) -> NavigationViewType {
    NavigationView(rootItem: rootItem, bar: NavigationBar())
  }
}

private final class DemoPage: BaseView, NavigationBarItemType {

  private(set) lazy var navigationBarContent = Binding<NavigationBarContent>(wrappedValue: NavigationBarContent(
    title: title,
    trailingItems: [.title("Push", action: { [weak self] in self?.push() })]
  ))

  private weak var router: Router?

  private let title: String
  private let depth: Int
  private let stackView = NSStackView()

  init(title: String, color: NSColor, depth: Int = 0, router: Router) {
    self.title = title
    self.depth = depth
    self.router = router

    super.init(frame: .zero)

    unsafeLayer.backgroundColor = color.cgColor

    let pushButton = NSButton(title: "Push", target: self, action: #selector(push))
    let popButton = NSButton(title: "Pop", target: self, action: #selector(pop))
    popButton.isEnabled = depth > 0
    stackView.orientation = .vertical
    for view in [NSTextField(labelWithString: title), pushButton, popButton] {
      stackView.addArrangedSubview(view)
    }
    addSubview(stackView)
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    let size = stackView.fittingSize
    stackView.frame = CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
  }

  @objc private func push() {
    guard let router else {
      return
    }
    let colors: [NSColor] = [.systemYellow, .systemPink, .systemGreen]
    let page = DemoPage(title: "Page \(depth + 1)", color: colors[depth % colors.count], depth: depth + 1, router: router)
    router.push(page)
  }

  @objc private func pop() {
    router?.pop()
  }
}
