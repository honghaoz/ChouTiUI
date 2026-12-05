//
//  RouterDemoPageView.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/4/26.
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

import ComposeUI

import ChouTiUI

/// The view of a router demo page: a color fill with a title and a column of native buttons in the middle.
///
/// `NavigationDemoPage` and `PresentingDemoPage` show it full size, so both demos look the same on every platform.
final class RouterDemoPageView: BaseView {

  /// A button on the page.
  struct Button {

    let title: String
    let isEnabled: Bool
    let action: () -> Void

    init(_ title: String, isEnabled: Bool = true, action: @escaping () -> Void) {
      self.title = title
      self.isEnabled = isEnabled
      self.action = action
    }
  }

  /// The color of the page at `depth`, for the pages after the root.
  static func color(depth: Int) -> Color {
    let colors: [Color] = [.systemYellow, .systemPink, .systemGreen]
    return colors[depth % colors.count]
  }

  private let buttons: [Button]

  init(title: String, color: Color, buttons: [Button]) {
    self.buttons = buttons

    super.init(frame: .zero)

    let label = Self.makeLabel(title)
    let controls = buttons.enumerated().map { index, button in
      makeControl(button, tag: index)
    }
    let composeView = ComposeView {
      ZStack {
        ColorNode(color)
        VStack(spacing: Constants.spacing) {
          ViewNode(label)
          for control in controls {
            ViewNode(control)
          }
        }
      }
    }
    addSubview(composeView)
    composeView.makeFullSizeInSuperView()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  // MARK: - Native Views

  private static func makeLabel(_ title: String) -> View {
    #if canImport(AppKit)
    let label = NSTextField(labelWithString: title)
    #endif
    #if canImport(UIKit)
    let label = UILabel()
    label.text = title
    #endif
    label.sizeToFit()
    return label
  }

  /// Makes a native button that calls the action of the button at `tag` in `buttons`.
  private func makeControl(_ button: Button, tag: Int) -> View {
    #if canImport(AppKit)
    let control = NSButton(title: button.title, target: self, action: #selector(controlPressed(_:)))
    #endif
    #if canImport(UIKit)
    let control = UIButton(type: .system)
    control.setTitle(button.title, for: .normal)
    control.addTarget(self, action: #selector(controlPressed(_:)), for: .touchUpInside)
    #endif
    control.tag = tag
    control.isEnabled = button.isEnabled
    control.sizeToFit()
    return control
  }

  @objc private func controlPressed(_ sender: View) {
    buttons[sender.tag].action()
  }
}

private enum Constants {

  /// The spacing between the title and the buttons: NSStackView's default on AppKit, the demos' usual 12 on UIKit.
  #if canImport(AppKit)
  static let spacing: CGFloat = 8
  #endif
  #if canImport(UIKit)
  static let spacing: CGFloat = 12
  #endif
}
