//
//  ListPage.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

#if !os(tvOS)

import UIKit

import ChouTi

import ChouTiUI

/// A page with a list under the navigation bar.
class ListPage: BaseView, NavigationPageType {

  let listView = ListView()

  /// The router, which keeps the page.
  private weak var router: Router?

  init(title: String, router: Router) {
    self.router = router

    super.init(frame: .zero)

    navigationTitle = title
    listView.contentInset.top = NavigationBar.defaultHeight
    addSubview(listView)
    listView.makeFullSizeInSuperView()

    // the tapped row's highlight fades out as the user comes back
    viewAppearance.observe { [weak self] appearance in
      if appearance.isAppearing {
        self?.listView.deselectRow()
      }
    }.store(in: bindingObservationStorage)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  /// Makes a row that opens a page.
  ///
  /// - Parameters:
  ///   - title: The title of the row.
  ///   - makePage: Makes the page.
  /// - Returns: The row.
  func pageRow(_ title: String, makePage: @escaping (Router) -> NavigationPageType) -> ListRow {
    ListRow(id: title, title: title, accessory: .arrow) { [weak self] in
      if let router = self?.router {
        router.push(makePage(router))
      }
    }
  }

  /// Pushes a page that shows only a title.
  ///
  /// - Parameter title: The title.
  func pushDetail(_ title: String) {
    router?.push(DetailPage(title: title))
  }
}

/// A page that shows only its title.
private final class DetailPage: BaseView, NavigationPageType {

  init(title: String) {
    super.init(frame: .zero)

    navigationTitle = title
    backgroundColor = .systemBackground

    let label = UILabel()
    label.text = title
    label.textAlignment = .center
    label.numberOfLines = 0
    addSubview(label)
    label.makeFullSizeInSuperView()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }
}

#endif
