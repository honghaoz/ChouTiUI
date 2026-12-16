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

import ChouTiUI

/// A view controller that pushes and pops pages with a `Router` on a `NavigationView`.
class NavigationDemoViewController: UIViewController, RouterAppearanceSource {

  private let hostingView = BaseView()
  private var router: Router?

  /// Makes the page that the navigation view starts with.
  private let makeRootPage: (Router) -> NavigationPageType

  /// Makes the router's views.
  private let viewFactory: RouterViewFactory

  private let appearanceSubject = CurrentValueSubject<RouterPageAppearance, Never>(.viewDidDisappear)

  var viewAppearancePublisher: AnyPublisher<RouterPageAppearance, Never> { appearanceSubject.eraseToAnyPublisher() }

  /// Initialize a view controller.
  ///
  /// - Parameters:
  ///   - viewFactory: Makes the router's views.
  ///   - makeRootPage: Makes the page that the navigation view starts with.
  init(viewFactory: RouterViewFactory = DefaultRouterViewFactory(),
       makeRootPage: @escaping (Router) -> NavigationPageType = { NavigationDemoPage(title: "Root", color: .systemTeal, router: $0) })
  {
    self.viewFactory = viewFactory
    self.makeRootPage = makeRootPage
    super.init(nibName: nil, bundle: nil)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func viewDidLoad() {
    super.viewDidLoad()

    view.backgroundColor = .black
    view.addSubview(hostingView)

    let router = Router(hostingView: hostingView, viewFactory: viewFactory, appearanceSource: self)
    router.start(navigationView: makeRootPage(router))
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
