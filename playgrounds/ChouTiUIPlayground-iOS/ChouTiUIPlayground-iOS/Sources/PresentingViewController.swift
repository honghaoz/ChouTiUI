//
//  PresentingViewController.swift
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

import UIKit

import ChouTi

import ChouTiUI

/// A view controller that presents and dismisses pages with a `PresentingView`.
class PresentingViewController: UIViewController {

  override func viewDidLoad() {
    super.viewDidLoad()

    let rootPage = DemoPage(title: "Root", color: .systemTeal)
    let presentingView = PresentingView(rootItem: rootPage, cornerRadius: 12)
    rootPage.presentingView = presentingView
    view.addSubview(presentingView)
    presentingView.makeFullSizeInSuperView()
  }
}

private final class DemoPage: BaseView, RouterViewItemType {

  weak var presentingView: PresentingView?

  private let depth: Int
  private let stackView = UIStackView()

  init(title: String, color: UIColor, depth: Int = 0, presentingView: PresentingView? = nil) {
    self.depth = depth
    self.presentingView = presentingView

    super.init(frame: .zero)

    backgroundColor = color

    let label = UILabel()
    label.text = title
    let presentButton = UIButton(type: .system)
    presentButton.setTitle("Present", for: .normal)
    presentButton.addTarget(self, action: #selector(present), for: .touchUpInside)
    let dismissButton = UIButton(type: .system)
    dismissButton.setTitle("Dismiss", for: .normal)
    dismissButton.addTarget(self, action: #selector(dismiss), for: .touchUpInside)
    dismissButton.isEnabled = depth > 0

    stackView.axis = .vertical
    stackView.alignment = .center
    stackView.spacing = 12
    for view in [label, presentButton, dismissButton] {
      stackView.addArrangedSubview(view)
    }
    addSubview(stackView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    let size = stackView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
    stackView.frame = CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
  }

  @objc private func present() {
    let colors: [UIColor] = [.systemYellow, .systemPink, .systemGreen]
    let page = DemoPage(title: "Page \(depth + 1)", color: colors[depth % colors.count], depth: depth + 1, presentingView: presentingView)
    presentingView?.present(page, animated: true, completion: nil)
  }

  @objc private func dismiss() {
    presentingView?.dismiss(animated: true, completion: nil)
  }
}
