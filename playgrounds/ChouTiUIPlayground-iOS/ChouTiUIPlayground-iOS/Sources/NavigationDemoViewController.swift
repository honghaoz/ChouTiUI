//
//  NavigationDemoViewController.swift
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

import Combine
import UIKit

import ChouTi

import ChouTiUI

/// A view controller that pushes and pops pages with a `Router` on a `NavigationView`.
class NavigationDemoViewController: UIViewController, RouterAppearanceSource {

  private let hostingView = BaseView()
  private var router: Router?

  private let appearanceSubject = CurrentValueSubject<RouterViewItemAppearance, Never>(.viewDidDisappear)

  var viewAppearancePublisher: AnyPublisher<RouterViewItemAppearance, Never> { appearanceSubject.eraseToAnyPublisher() }

  override func viewDidLoad() {
    super.viewDidLoad()

    view.backgroundColor = .black
    view.addSubview(hostingView)

    let router = Router(hostingView: hostingView, viewFactory: DemoViewFactory(), appearanceSource: self)
    router.start(navigationView: DemoPage(title: "Root", color: .systemTeal, router: router))
    self.router = router
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()

    // below the round corners of the sheet
    hostingView.frame = view.bounds.inset(by: UIEdgeInsets(top: 48, left: 0, bottom: 0, right: 0))
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    appearanceSubject.send(.viewWillAppear)
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    appearanceSubject.send(.viewDidAppear)
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    appearanceSubject.send(.viewWillDisappear)
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    appearanceSubject.send(.viewDidDisappear)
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
  private let stackView = UIStackView()

  init(title: String, color: UIColor, depth: Int = 0, router: Router) {
    self.title = title
    self.depth = depth
    self.router = router

    super.init(frame: .zero)

    backgroundColor = color

    let label = UILabel()
    label.text = title
    let pushButton = UIButton(type: .system)
    pushButton.setTitle("Push", for: .normal)
    pushButton.addTarget(self, action: #selector(push), for: .touchUpInside)
    let popButton = UIButton(type: .system)
    popButton.setTitle("Pop", for: .normal)
    popButton.addTarget(self, action: #selector(pop), for: .touchUpInside)
    popButton.isEnabled = depth > 0

    stackView.axis = .vertical
    stackView.alignment = .center
    stackView.spacing = 12
    for view in [label, pushButton, popButton] {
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

  @objc private func push() {
    guard let router else {
      return
    }
    let colors: [UIColor] = [.systemYellow, .systemPink, .systemGreen]
    let page = DemoPage(title: "Page \(depth + 1)", color: colors[depth % colors.count], depth: depth + 1, router: router)
    router.push(page)
  }

  @objc private func pop() {
    router?.pop()
  }
}
