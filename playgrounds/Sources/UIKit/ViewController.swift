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

import UIKit

import ChouTi
@_spi(Private) import ComposeUI

import ChouTiUI

class ViewController: UIViewController {

  private var label: UILabel!

  override func viewDidLoad() {
    super.viewDidLoad()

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
    #if os(iOS)
    addToolbarButton()
    addFullSwipeNavigationViewButton()
    #endif
    addLayerWithShape()
    testBorderMetalLayer()

    view.onLayoutSubviews { view in
      print("view layout subviews")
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

  #if os(iOS)
  private func addToolbarButton() {
    let button = UIButton(type: .system)
    button.setTitle("Toolbar", for: .normal)
    button.addTarget(self, action: #selector(showToolbar), for: .touchUpInside)
    button.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(button)

    NSLayoutConstraint.activate([
      button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      button.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -96),
    ])
  }

  @objc private func showToolbar() {
    present(NavigationDemoViewController(makeRootPage: { _ in ToolbarDemoPage() }), animated: true)
  }

  private func addFullSwipeNavigationViewButton() {
    let button = UIButton(type: .system)
    button.setTitle("Navigation View, Full Swipe", for: .normal)
    button.addTarget(self, action: #selector(showFullSwipeNavigationView), for: .touchUpInside)
    button.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(button)

    NSLayoutConstraint.activate([
      button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      button.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -136),
    ])
  }

  @objc private func showFullSwipeNavigationView() {
    present(NavigationDemoViewController(viewFactory: DefaultRouterViewFactory(navigationSwipeBack: .full)), animated: true)
  }
  #endif

  private func addLayerWithShape() {
    let layer = BaseCALayer()
    layer.isGeometryFlipped = true
    // layer.borderColor = NSColor.black.cgColor
    // layer.borderWidth = 1
    layer.backgroundColor = Color.red.cgColor
    layer.background = .linearGradient(
      LinearGradientColor([.red, .blue], nil, UnitPoint(0.7, 0), UnitPoint(0.3, 1))
    )
    layer.frame = CGRect(x: 25, y: 100, width: 50, height: 100)
    view.layer.addSublayer(layer)

    layer.shape = SuperEllipse(cornerRadius: 16, roundingCorners: [.topLeft, .bottomRight]) // Rectangle(cornerRadius: 16, roundingCorners: [.topLeft, .bottomRight])

    let layer2 = BaseCALayer()
    layer2.isGeometryFlipped = true
    layer2.frame = layer.frame
    layer2.backgroundColor = Color.yellow.cgColor
    view.layer.insertSublayer(layer2, at: 0)

    // layer.addFullSizeTrackingLayer(layer2)

    onMainAsync(delay: 1) {
//      layer.animateFrame(to: CGRect(x: 100, y: 150, width: 250, height: 150), timing: .spring(response: 3))
//      layer2.animateFrame(to: CGRect(x: 100, y: 150, width: 250, height: 150), timing: .spring(response: 3))

      layer.animateFrame(to: CGRect(x: 100, y: 150, width: 250, height: 150), timing: .easeInEaseOut(duration: 1))
      layer2.animateFrame(to: CGRect(x: 100, y: 150, width: 250, height: 150), timing: .easeInEaseOut(duration: 1))
    }

    onMainAsync(delay: 1.5) {
//      layer.animateFrame(to: CGRect(x: 50, y: 100, width: 100, height: 200), timing: .spring(response: 1))
//      layer2.animateFrame(to: CGRect(x: 50, y: 100, width: 100, height: 200), timing: .spring(response: 1))

      layer.animateFrame(to: CGRect(x: 50, y: 200, width: 100, height: 200), timing: .easeInEaseOut(duration: 0.5))
      layer2.animateFrame(to: CGRect(x: 50, y: 200, width: 100, height: 200), timing: .easeInEaseOut(duration: 0.5))
    }
  }

  func testBorderMetalLayer() {
    let metalLayer = BorderMetalLayer()
    metalLayer.frame = CGRect(x: 10, y: 100, width: 250, height: 150)
    view.layer.addSublayer(metalLayer)

    let shape = CombinedShape(
      mainShape: CombinedShape(
        mainShape: SuperEllipse(cornerRadius: 50, roundingCorners: [.topLeft, .bottomRight]),
        subShape: Circle().inset(by: 20),
        mode: .difference
      ),
      subShape: Circle().inset(by: 40),
      mode: .difference
    )

    metalLayer.updateBorder(
      width: 10,
      content: .linearGradient(
        startColor: .red,
        endColor: .blue,
        startPoint: .left,
        endPoint: .right
      ),
      shape: shape
    )

    delay(2) {
      metalLayer.animateFrame(
        to: CGRect(x: 20, y: 120, width: 200, height: 200),
        timing: .spring(response: 2)
      )
    }

    metalLayer.onLiveFrameChange { layer, rect in
      let metalLayer = layer as! BorderMetalLayer // swiftlint:disable:this force_cast

      metalLayer.updateBorder(
        width: 10,
        content: .linearGradient(
          startColor: .red,
          endColor: .blue,
          startPoint: .left,
          endPoint: .right
        ),
        shape: shape,
        bounds: CGRect(origin: .zero, size: rect.size),
        scale: rect.size == layer.bounds.size ? nil : 1
      )
    }

    metalLayer.backgroundColor = Color.yellow.cgColor
  }
}
