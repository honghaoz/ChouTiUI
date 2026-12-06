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
import ComposeUI

/// A view that shows a page with rounded corners and a shadow.
final class PageHostView: BaseView {

  private let pageView: View
  private let cornerRadius: CGFloat

  /// Draws the shadow around the page, but not under it, so that a page with a clear background doesn't show the shadow.
  private let shadowLayer = DropShadowLayer()

  /// Clips the page to the rounded corners, so that the shadow isn't clipped.
  private let clipView = BaseView()

  init(pageView: View, cornerRadius: CGFloat) {
    self.pageView = pageView
    self.cornerRadius = cornerRadius

    super.init(frame: .zero)

    unsafeLayer.addSublayer(shadowLayer)

    clipView.unsafeLayer.cornerRadius = cornerRadius
    clipView.unsafeLayer.cornerCurve = .continuous
    clipView.unsafeLayer.masksToBounds = true
    addSubview(clipView)
    clipView.addSubview(pageView)

    updateShadow()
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

    shadowLayer.disableActions(for: "position", "bounds") {
      shadowLayer.frame = bounds
    }
    updateShadow()
  }

  /// Updates the shadow for the view's size.
  private func updateShadow() {
    shadowLayer.update(
      color: .black,
      opacity: Constants.shadowOpacity,
      radius: Constants.shadowRadius,
      offset: .zero,
      paths: { [cornerRadius] size in
        // the same shape as the clipped page, which also cuts the shadow out under the page
        let shadowCornerRadius = max(0, min(cornerRadius, size.width / 2, size.height / 2))
        let path = Rectangle(cornerRadius: shadowCornerRadius).path(in: CGRect(origin: .zero, size: size))
        return DropShadowPaths(shadowPath: path, cutoutPath: path)
      }
    )
  }

  /// Shows or hides the shadow.
  ///
  /// - Parameters:
  ///   - isVisible: Whether the shadow is visible.
  ///   - animated: Whether to fade the shadow, along with a slide of this view.
  func setShadowVisible(_ isVisible: Bool, animated: Bool) {
    let opacity: Float = isVisible ? 1 : 0
    guard shadowLayer.opacity != opacity else {
      return
    }

    guard animated else {
      PageTransition.stopFade(shadowLayer)
      shadowLayer.disableActions(for: "opacity") {
        shadowLayer.opacity = opacity
      }
      return
    }
    PageTransition.fade(shadowLayer, to: opacity, duration: PageTransition.slideDuration, curve: .linear)
  }

  /// Lets the page's view go, so that another view can have it.
  func removePageView() {
    if pageView.superview === clipView {
      pageView.removeFromSuperview()
    }
  }

  // MARK: - Constants

  private enum Constants {

    static let shadowOpacity: CGFloat = 0.3
    static let shadowRadius: CGFloat = 8
  }
}
