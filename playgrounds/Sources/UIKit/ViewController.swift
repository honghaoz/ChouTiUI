//
//  ViewController.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/28/24.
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

#if os(tvOS)

import UIKit

import ChouTi

import ChouTiUI

/// The root view controller on tvOS, whose system buttons can take the focus.
class ViewController: UIViewController {

  private var label: UILabel!

  override func viewDidLoad() {
    super.viewDidLoad()

    view.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? .black : .white }

    label = UILabel()
    label.text = "Current OS theme: \(view.theme)"
    label.textAlignment = .center
    label.textColor = .label

    label.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(label)

    NSLayoutConstraint.activate([
      label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
    ])

    if #available(iOS 17.0, *) {
      view.themeBinding.observe { [weak self] theme in
        print("theme changed to \(theme)")
        self?.label.text = "Current OS theme: \(theme)"
      }.store(in: bindingObservationStorage)
    } else {
      ThemeMonitor.shared.themeBinding.observe { [weak self] theme in
        print("theme changed to \(theme)")
        self?.label.text = "Current OS theme: \(theme)"
      }.store(in: bindingObservationStorage)
    }

    addPresentingViewButton()
    addNavigationViewButton()

    // each page goes behind the last one
    for page in [BorderMetalLayerPage(), LayerShapePage()] {
      view.insertSubview(page, at: 0)
      page.makeFullSizeInSuperView()
    }
  }

  private func addPresentingViewButton() {
    let button = UIButton(type: .system)
    button.setTitle("Presenting View", for: .normal)
    button.addTarget(self, action: #selector(showPresentingView), for: .touchUpInside)
    button.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(button)

    NSLayoutConstraint.activate([
      button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      button.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
    ])
  }

  @objc private func showPresentingView() {
    present(PresentingViewController(), animated: true)
  }

  private func addNavigationViewButton() {
    let button = UIButton(type: .system)
    button.setTitle("Navigation View", for: .normal)
    button.addTarget(self, action: #selector(showNavigationView), for: .touchUpInside)
    button.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(button)

    NSLayoutConstraint.activate([
      button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      button.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -56),
    ])
  }

  @objc private func showNavigationView() {
    present(NavigationDemoViewController(), animated: true)
  }
}

#endif
