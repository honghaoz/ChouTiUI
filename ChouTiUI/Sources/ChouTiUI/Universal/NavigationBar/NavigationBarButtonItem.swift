//
//  NavigationBarButtonItem.swift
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

import ComposeUI

/// A button on a navigation bar.
public struct NavigationBarButtonItem {

  /// The content of a button.
  public enum Content {

    /// A text.
    case title(String)

    /// Custom content, with its width. The block is given the button's state.
    case custom(width: CGFloat, _ content: (ButtonState) -> ComposeContent)
  }

  /// The style of a button.
  public enum Style {

    /// A button with a border and a background.
    case bordered

    /// A button that shows only its content.
    case borderless
  }

  /// The button's content.
  public let content: Content

  /// The button's style.
  public let style: Style

  /// The block to call when the button is tapped.
  public let action: () -> Void

  /// Whether the button has the shape of a back button.
  let isBack: Bool

  /// The name of the button for VoiceOver.
  let accessibilityLabel: String?

  /// The width of the title before it's rounded to whole pixels, or 0 for custom content. It's measured only once,
  /// since a layout needs it often.
  let titleWidth: CGFloat

  /// Initialize a button.
  ///
  /// - Parameters:
  ///   - content: The button's content.
  ///   - style: The button's style.
  ///   - action: The block to call when the button is tapped.
  ///   - isBack: Whether the button has the shape of a back button. A back button is wider, so its arrow has space.
  ///   - accessibilityLabel: The name of the button for VoiceOver.
  private init(content: Content, style: Style, action: @escaping () -> Void, isBack: Bool, accessibilityLabel: String?) {
    self.content = content
    self.style = style
    self.action = action
    self.isBack = isBack
    self.accessibilityLabel = accessibilityLabel
    switch content {
    case .title(let title):
      titleWidth = Self.width(of: title)
    case .custom:
      titleWidth = 0
    }
  }

  /// Makes a button with a text.
  ///
  /// - Parameters:
  ///   - title: The text.
  ///   - style: The button's style.
  ///   - action: The block to call when the button is tapped.
  /// - Returns: A button.
  public static func title(_ title: String, style: Style = .bordered, action: @escaping () -> Void) -> NavigationBarButtonItem {
    NavigationBarButtonItem(content: .title(title), style: style, action: action, isBack: false, accessibilityLabel: title)
  }

  /// Makes a button with custom content.
  ///
  /// - Parameters:
  ///   - width: The content's width. The height is the one of a navigation bar button.
  ///   - style: The button's style.
  ///   - accessibilityLabel: The name of the button for VoiceOver.
  ///   - content: The content for the button's state.
  ///   - action: The block to call when the button is tapped.
  /// - Returns: A button.
  public static func custom(width: CGFloat = Sizing.iOS.navigationBarButtonHeight,
                            style: Style = .borderless,
                            accessibilityLabel: String? = nil,
                            @ComposeContentBuilder content: @escaping (ButtonState) -> ComposeContent,
                            action: @escaping () -> Void) -> NavigationBarButtonItem
  {
    NavigationBarButtonItem(content: .custom(width: width, content), style: style, action: action, isBack: false, accessibilityLabel: accessibilityLabel)
  }

  /// Makes a back button.
  ///
  /// - Parameters:
  ///   - title: The text.
  ///   - action: The block to call when the button is tapped.
  /// - Returns: A button.
  static func back(_ title: String, action: @escaping () -> Void) -> NavigationBarButtonItem {
    NavigationBarButtonItem(content: .title(title), style: .bordered, action: action, isBack: true, accessibilityLabel: title)
  }
}
