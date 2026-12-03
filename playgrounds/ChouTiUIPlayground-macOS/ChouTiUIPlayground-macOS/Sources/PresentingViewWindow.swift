//
//  PresentingViewWindow.swift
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

import AppKit

import ChouTi

import ChouTiUI

/// A window that presents and dismisses pages with a `PresentingView`.
class PresentingViewWindow: NSWindow {

  init() {
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false
    )

    title = "Presenting View"
    isReleasedWhenClosed = false
    center()

    let rootPage = DemoPage(title: "Root", color: .systemTeal)
    let presentingView = PresentingView(rootItem: rootPage)
    rootPage.presentingView = presentingView
    contentView = presentingView
  }

  func show() {
    makeKeyAndOrderFront(nil)
  }
}

private final class DemoPage: BaseView, RouterViewItemType {

  weak var presentingView: PresentingView?

  private let depth: Int
  private let stackView = NSStackView()

  init(title: String, color: NSColor, depth: Int = 0, presentingView: PresentingView? = nil) {
    self.depth = depth
    self.presentingView = presentingView

    super.init(frame: .zero)

    unsafeLayer.backgroundColor = color.cgColor

    let presentButton = NSButton(title: "Present", target: self, action: #selector(present))
    let dismissButton = NSButton(title: "Dismiss", target: self, action: #selector(dismiss))
    dismissButton.isEnabled = depth > 0
    stackView.orientation = .vertical
    for view in [NSTextField(labelWithString: title), presentButton, dismissButton] {
      stackView.addArrangedSubview(view)
    }
    addSubview(stackView)
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    let size = stackView.fittingSize
    stackView.frame = CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
  }

  @objc private func present() {
    let colors: [NSColor] = [.systemYellow, .systemPink, .systemGreen]
    let page = DemoPage(title: "Page \(depth + 1)", color: colors[depth % colors.count], depth: depth + 1, presentingView: presentingView)
    presentingView?.present(page, animated: true, completion: nil)
  }

  @objc private func dismiss() {
    presentingView?.dismiss(animated: true, completion: nil)
  }
}
