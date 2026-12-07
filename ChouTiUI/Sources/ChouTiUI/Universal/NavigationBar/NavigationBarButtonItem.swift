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

    /// A shape cut into the bar, such as an icon, which glows when pressed or selected.
    case shape(any Shape)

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

  /// Whether the button shows its selected look, such as a button that turns a mode on. A press still shows the pressed
  /// look. A title without a border has no selected look.
  public let isSelected: Bool

  /// Whether the button keeps its pressed look for a moment after a tap, so it stays pressed while the page that it
  /// opens slides in.
  public let holdsPressedLook: Bool

  /// The keyboard shortcuts that tap the button on macOS.
  public let keyEquivalents: [KeyEquivalent]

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
  ///   - isSelected: Whether the button shows its selected look.
  ///   - holdsPressedLook: Whether the button keeps its pressed look for a moment after a tap.
  ///   - keyEquivalents: The keyboard shortcuts that tap the button on macOS.
  ///   - isBack: Whether the button has the shape of a back button. A back button is wider, so its arrow has space.
  ///   - accessibilityLabel: The name of the button for VoiceOver.
  ///   - action: The block to call when the button is tapped.
  private init(content: Content,
               style: Style,
               isSelected: Bool = false,
               holdsPressedLook: Bool = false,
               keyEquivalents: [KeyEquivalent] = [],
               isBack: Bool = false,
               accessibilityLabel: String?,
               action: @escaping () -> Void)
  {
    self.content = content
    self.style = style
    self.isSelected = isSelected
    self.holdsPressedLook = holdsPressedLook
    self.keyEquivalents = keyEquivalents
    self.isBack = isBack
    self.accessibilityLabel = accessibilityLabel
    self.action = action
    switch content {
    case .title(let title):
      titleWidth = Self.width(of: title)
    case .shape,
         .custom:
      titleWidth = 0
    }
  }

  /// Makes a button with a text.
  ///
  /// - Parameters:
  ///   - title: The text.
  ///   - style: The button's style.
  ///   - accessibilityLabel: The name of the button for VoiceOver. Defaults to the text.
  ///   - isSelected: Whether the button shows its selected look, such as a button that turns a mode on. A selected
  ///     button with a border looks pressed. A title without a border has no selected look.
  ///   - holdsPressedLook: Whether the button keeps its pressed look for a moment after a tap, so it stays pressed while
  ///     the page that it opens slides in.
  ///   - keyEquivalents: The keyboard shortcuts that tap the button on macOS. Holding a key taps it only once. An arrow
  ///     key without Command or Control taps it only when no view that has the keyboard focus takes the key. Another
  ///     key without them, such as a letter, taps it only when the window or a view around the bar has the keyboard
  ///     focus.
  ///   - action: The block to call when the button is tapped.
  /// - Returns: A button.
  public static func title(_ title: String,
                           style: Style = .bordered,
                           accessibilityLabel: String? = nil,
                           isSelected: Bool = false,
                           holdsPressedLook: Bool = false,
                           keyEquivalents: [KeyEquivalent] = [],
                           action: @escaping () -> Void) -> NavigationBarButtonItem
  {
    NavigationBarButtonItem(
      content: .title(title),
      style: style,
      isSelected: isSelected,
      holdsPressedLook: holdsPressedLook,
      keyEquivalents: keyEquivalents,
      accessibilityLabel: accessibilityLabel ?? title,
      action: action
    )
  }

  /// Makes a button that shows a shape cut into the bar, such as an icon. The shape glows when the button is pressed or
  /// selected.
  ///
  /// - Parameters:
  ///   - shape: The shape, which fills a square as high as a navigation bar button.
  ///   - style: The button's style. A button with a border has the shape on its background, and looks pressed while
  ///     it's selected.
  ///   - accessibilityLabel: The name of the button for VoiceOver.
  ///   - isSelected: Whether the button shows its selected look, such as a button that turns a mode on.
  ///   - holdsPressedLook: Whether the button keeps its pressed look for a moment after a tap, so it stays pressed while
  ///     the page that it opens slides in.
  ///   - keyEquivalents: The keyboard shortcuts that tap the button on macOS. Holding a key taps it only once. An arrow
  ///     key without Command or Control taps it only when no view that has the keyboard focus takes the key. Another
  ///     key without them, such as a letter, taps it only when the window or a view around the bar has the keyboard
  ///     focus.
  ///   - action: The block to call when the button is tapped.
  /// - Returns: A button.
  public static func shape(_ shape: some Shape,
                           style: Style = .borderless,
                           accessibilityLabel: String?,
                           isSelected: Bool = false,
                           holdsPressedLook: Bool = false,
                           keyEquivalents: [KeyEquivalent] = [],
                           action: @escaping () -> Void) -> NavigationBarButtonItem
  {
    NavigationBarButtonItem(
      content: .shape(shape),
      style: style,
      isSelected: isSelected,
      holdsPressedLook: holdsPressedLook,
      keyEquivalents: keyEquivalents,
      accessibilityLabel: accessibilityLabel,
      action: action
    )
  }

  /// Makes a button with custom content.
  ///
  /// - Parameters:
  ///   - width: The content's width. The height is the one of a navigation bar button.
  ///   - style: The button's style.
  ///   - accessibilityLabel: The name of the button for VoiceOver.
  ///   - isSelected: Whether the content is given the selected state, such as for a button that turns a mode on.
  ///   - holdsPressedLook: Whether the content keeps the pressed state for a moment after a tap, so it stays pressed
  ///     while the page that it opens slides in.
  ///   - keyEquivalents: The keyboard shortcuts that tap the button on macOS. Holding a key taps it only once. An arrow
  ///     key without Command or Control taps it only when no view that has the keyboard focus takes the key. Another
  ///     key without them, such as a letter, taps it only when the window or a view around the bar has the keyboard
  ///     focus.
  ///   - content: The content for the button's state.
  ///   - action: The block to call when the button is tapped.
  /// - Returns: A button.
  public static func custom(width: CGFloat = Sizing.iOS.navigationBarButtonHeight,
                            style: Style = .borderless,
                            accessibilityLabel: String? = nil,
                            isSelected: Bool = false,
                            holdsPressedLook: Bool = false,
                            keyEquivalents: [KeyEquivalent] = [],
                            @ComposeContentBuilder content: @escaping (ButtonState) -> ComposeContent,
                            action: @escaping () -> Void) -> NavigationBarButtonItem
  {
    NavigationBarButtonItem(
      content: .custom(width: width, content),
      style: style,
      isSelected: isSelected,
      holdsPressedLook: holdsPressedLook,
      keyEquivalents: keyEquivalents,
      accessibilityLabel: accessibilityLabel,
      action: action
    )
  }

  /// Makes a back button, which the left arrow key also taps on macOS.
  ///
  /// - Parameters:
  ///   - title: The text.
  ///   - action: The block to call when the button is tapped.
  /// - Returns: A button.
  static func back(_ title: String, action: @escaping () -> Void) -> NavigationBarButtonItem {
    NavigationBarButtonItem(
      content: .title(title),
      style: .bordered,
      keyEquivalents: Constants.backKeyEquivalents,
      isBack: true,
      accessibilityLabel: title,
      action: action
    )
  }

  // MARK: - Constants

  private enum Constants {

    #if canImport(AppKit)
    static let backKeyEquivalents: [KeyEquivalent] = [.leftArrow]
    #else
    static let backKeyEquivalents: [KeyEquivalent] = []
    #endif
  }
}
