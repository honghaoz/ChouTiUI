//
//  BorderMetalLayerPage.swift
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

import UIKit

import ChouTi
@_spi(Private) import ComposeUI

import ChouTiUI

/// A page with a gradient border that follows the frame of a layer as it animates.
final class BorderMetalLayerPage: BaseView, NavigationPageType {

  private let metalLayer = BorderMetalLayer()

  init() {
    super.init(frame: .zero)

    navigationTitle = "Border Metal Layer"
    #if !os(tvOS)
    backgroundColor = .systemBackground
    #endif

    metalLayer.frame = CGRect(x: 10, y: 100, width: 250, height: 150)
    metalLayer.backgroundColor = UIColor.yellow.cgColor
    metalLayer.updateBorder(width: Constants.borderWidth, content: Constants.borderContent, shape: Constants.shape)
    metalLayer.onLiveFrameChange { layer, frame in
      let metalLayer = layer as! BorderMetalLayer // swiftlint:disable:this force_cast
      metalLayer.updateBorder(
        width: Constants.borderWidth,
        content: Constants.borderContent,
        shape: Constants.shape,
        bounds: CGRect(origin: .zero, size: frame.size),
        scale: frame.size == layer.bounds.size ? nil : 1
      )
    }
    layer.addSublayer(metalLayer)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()

    guard window != nil else {
      return
    }
    delay(2) { [weak self] in
      self?.metalLayer.animateFrame(to: CGRect(x: 20, y: 120, width: 200, height: 200), timing: .spring(response: 2))
    }
  }

  // MARK: - Constants

  private enum Constants {

    static let borderWidth: CGFloat = 10

    static let borderContent: CIImage.BorderContent = .linearGradient(startColor: .red, endColor: .blue, startPoint: .left, endPoint: .right)

    static let shape = CombinedShape(
      mainShape: CombinedShape(
        mainShape: SuperEllipse(cornerRadius: 50, roundingCorners: [.topLeft, .bottomRight]),
        subShape: Circle().inset(by: 20),
        mode: .difference
      ),
      subShape: Circle().inset(by: 40),
      mode: .difference
    )
  }
}
