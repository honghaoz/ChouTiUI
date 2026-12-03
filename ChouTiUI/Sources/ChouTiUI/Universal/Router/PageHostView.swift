//
//  PageHostView.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi
@_spi(Private) import ComposeUI

/// A view that shows a page with rounded corners and a shadow.
final class PageHostView: BaseView {

  private let pageView: View
  private let cornerRadius: CGFloat

  /// Clips the page to the rounded corners, so that the shadow of this view isn't clipped.
  private let clipView = BaseView()

  init(pageView: View, cornerRadius: CGFloat) {
    self.pageView = pageView
    self.cornerRadius = cornerRadius

    super.init(frame: .zero)

    let layer = unsafeLayer
    layer.shadowColor = Color.black.cgColor
    layer.shadowOpacity = Constants.shadowOpacity
    layer.shadowRadius = Constants.shadowRadius
    layer.shadowOffset = .zero

    clipView.unsafeLayer.cornerRadius = cornerRadius
    clipView.unsafeLayer.cornerCurve = .continuous
    clipView.unsafeLayer.masksToBounds = true
    addSubview(clipView)
    clipView.addSubview(pageView)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    clipView.frame = bounds
    if pageView.superview === clipView {
      pageView.frame = clipView.bounds
    }
    unsafeLayer.shadowPath = CGPath(roundedRect: bounds, cornerWidth: shadowCornerRadius, cornerHeight: shadowCornerRadius, transform: nil)
  }

  /// The corner radius of the shadow, which can't be more than half of a side.
  private var shadowCornerRadius: CGFloat {
    max(0, min(cornerRadius, bounds.width / 2, bounds.height / 2))
  }

  /// Shows or hides the shadow.
  ///
  /// - Parameters:
  ///   - isVisible: Whether the shadow is visible.
  ///   - animated: Whether to fade the shadow, along with a slide of this view.
  func setShadowVisible(_ isVisible: Bool, animated: Bool) {
    let layer = unsafeLayer
    let opacity = isVisible ? Constants.shadowOpacity : 0
    guard layer.shadowOpacity != opacity else {
      return
    }

    guard animated else {
      layer.removeAnimation(forKey: Constants.shadowOpacityKeyPath)
      layer.shadowOpacity = opacity
      return
    }
    layer.animate(
      keyPath: Constants.shadowOpacityKeyPath,
      timing: .linear(duration: ViewSlides.duration),
      from: { $0.presentation()?.shadowOpacity ?? $0.shadowOpacity },
      to: { _ in opacity },
      model: { _ in opacity },
      // begins once it's on screen, as a slide does
      updateAnimation: { $0.beginTime = 0 }
    )
  }

  /// Lets the page's view go, so that another view can have it.
  func removePageView() {
    if pageView.superview === clipView {
      pageView.removeFromSuperview()
    }
  }

  // MARK: - Constants

  private enum Constants {
    static let shadowOpacity: Float = 0.3
    static let shadowRadius: CGFloat = 8
    static let shadowOpacityKeyPath = "shadowOpacity"
  }
}
