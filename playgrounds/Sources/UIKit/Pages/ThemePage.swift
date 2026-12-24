//
//  ThemePage.swift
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

/// A page that shows the current theme.
final class ThemePage: BaseView, NavigationPageType {

  private let label = UILabel()

  init() {
    super.init(frame: .zero)

    navigationTitle = "Theme"
    backgroundColor = .systemBackground

    label.textAlignment = .center
    addSubview(label)
    label.makeFullSizeInSuperView()

    let binding: any BindingType<Theme>
    if #available(iOS 17.0, *) {
      binding = themeBinding
    } else {
      binding = ThemeMonitor.shared.themeBinding
    }
    showTheme(binding.value)
    binding.observe { [weak self] theme in
      self?.showTheme(theme)
    }.store(in: bindingObservationStorage)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  private func showTheme(_ theme: Theme) {
    label.text = "Current theme: \(theme)"
  }
}

#endif
