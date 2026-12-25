//
//  LayerShapePage.swift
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

/// A page with a layer whose shape follows its size, over a yellow layer with the same frame.
final class LayerShapePage: BaseView, NavigationPageType {

  private let shapeLayer = BaseCALayer()
  private let frameLayer = BaseCALayer()

  init() {
    super.init(frame: .zero)

    navigationTitle = "Layer Shape"
    #if !os(tvOS)
    backgroundColor = .systemBackground
    #endif

    shapeLayer.background = .linearGradient(
      LinearGradientColor([.red, .blue], nil, UnitPoint(0.7, 0), UnitPoint(0.3, 1))
    )
    shapeLayer.shape = SuperEllipse(cornerRadius: 16, roundingCorners: [.topLeft, .bottomRight])
    frameLayer.backgroundColor = UIColor.yellow.cgColor

    for sublayer in [frameLayer, shapeLayer] {
      sublayer.isGeometryFlipped = true
      sublayer.frame = CGRect(x: 25, y: 100, width: 50, height: 100)
      layer.addSublayer(sublayer)
    }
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

    // the second change starts before the first one ends
    delay(1) { [weak self] in
      self?.animateFrames(to: CGRect(x: 100, y: 150, width: 250, height: 150), duration: 1)
    }
    delay(1.5) { [weak self] in
      self?.animateFrames(to: CGRect(x: 50, y: 200, width: 100, height: 200), duration: 0.5)
    }
  }

  private func animateFrames(to frame: CGRect, duration: TimeInterval) {
    shapeLayer.animateFrame(to: frame, timing: .easeInEaseOut(duration: duration))
    frameLayer.animateFrame(to: frame, timing: .easeInEaseOut(duration: duration))
  }
}
