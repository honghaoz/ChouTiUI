//
//  NavigationBarButtonNode.swift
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
import Carbon.HIToolbox.Events
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi
import ComposeUI

extension NavigationBarButtonItem {

  /// Makes the node that shows the button.
  ///
  /// On macOS, the left arrow key also taps a back button, as in the old bar. The bar decides when the button gets it.
  ///
  /// - Parameters:
  ///   - scale: The scale of the display.
  ///   - isEnabled: Returns whether the button takes taps and keys now.
  /// - Returns: The node.
  func makeNode(scale: DisplayScale, isEnabled: @escaping () -> Bool = { true }) -> some ComposeNode {
    ButtonNode(content: { makeContent(state: $0, scale: scale) }, onTap: { [action] in
      if isEnabled() {
        action()
      }
    })
    #if canImport(AppKit)
    .shouldPerformKeyEquivalent { [isBack] event in
      isBack && isEnabled() && Self.isBackKey(event)
    }
    #endif
    .onUpdate { renderable, _ in
      #if canImport(AppKit)
      renderable.view?.setAccessibilityLabel(accessibilityLabel)
      #endif
      #if canImport(UIKit)
      renderable.view?.accessibilityLabel = accessibilityLabel
      #endif
    }
    .frame(size(at: scale))
  }

  #if canImport(AppKit)
  /// Returns whether a key event goes back: a press of the left arrow key with no modifier keys other than Caps Lock.
  /// A held key's repeats don't, so holding it goes back only once.
  ///
  /// - Parameter event: The key event.
  /// - Returns: Whether the event goes back.
  static func isBackKey(_ event: NSEvent) -> Bool {
    let modifierFlags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock])
    return event.type == .keyDown && !event.isARepeat && event.keyCode == UInt16(kVK_LeftArrow) && modifierFlags.isEmpty
  }
  #endif

  /// Makes the button's content.
  ///
  /// - Parameters:
  ///   - state: The button's state.
  ///   - scale: The scale of the display.
  /// - Returns: The content.
  @ComposeContentBuilder
  func makeContent(state: ButtonState, scale: DisplayScale) -> ComposeContent {
    switch style {
    case .bordered:
      ZStack {
        makeBackground(state: state, scale: scale)
        makeLabel(state: state, scale: scale)
        makeInnerShadows(isPressed: state == .pressed, scale: scale)
      }
      .frame(size(at: scale))
    case .borderless:
      makeLabel(state: state, scale: scale)
        .frame(size(at: scale))
    }
  }

  // MARK: - Size

  /// The size of the button, with a title's width rounded up to whole pixels.
  ///
  /// - Parameter scale: The scale of the display.
  /// - Returns: The size.
  func size(at scale: DisplayScale) -> CGSize {
    var width: CGFloat
    switch content {
    case .title:
      // a short title gets the width of the back button, so the button isn't too small
      width = max(titleWidth, Constants.minTitleWidth).ceil(nearest: scale.pixel) + Constants.titlePadding * 2
    case .custom(let contentWidth, _):
      width = contentWidth
    }
    if isBack {
      width += Constants.arrowContentOffset
    }
    return CGSize(width: width, height: Sizing.iOS.navigationBarButtonHeight)
  }

  // MARK: - Private

  /// The shape of the button.
  ///
  /// - Parameter scale: The scale of the display.
  /// - Returns: The shape.
  private func shape(at scale: DisplayScale) -> any Shape {
    isBack ? NavigationBackButtonShape(scale: scale) : Rectangle(cornerRadius: Sizing.iOS.navigationBarButtonCornerRadius)
  }

  /// Makes the title or the custom content, moved away from the arrow of a back button.
  ///
  /// - Parameters:
  ///   - state: The button's state.
  ///   - scale: The scale of the display.
  /// - Returns: The node.
  private func makeLabel(state: ButtonState, scale: DisplayScale) -> some ComposeNode {
    HStack {
      if isBack {
        SpacerNode(width: Constants.arrowContentOffset)
      }
      ZStack {
        switch content {
        case .title(let title):
          LabelNode(title)
            .font(NavigationBarStyle.buttonFont)
            .textColor(NavigationBarStyle.titleColor)
            .textShadow(Themed(NavigationBarStyle.titleShadow(opacity: state == .pressed ? 0.5 : 1)))
            .textAlignment(Constants.textAlignment)
            .fixedSize()
            // a label can be a bit wider than its text
            .frame(width: .fixed(titleWidth.ceil(nearest: scale.pixel)), height: .flexible, alignment: Constants.labelAlignment)
            .offset(y: -NavigationBarStyle.buttonTitleOffset(at: scale))
        case .custom(_, let content):
          content(state)
        }
      }
      .frame(width: .flexible, height: .flexible)
    }
  }

  /// Makes the background with its border, and the light line below it.
  ///
  /// - Parameters:
  ///   - state: The button's state.
  ///   - scale: The scale of the display.
  /// - Returns: The node.
  private func makeBackground(state: ButtonState, scale: DisplayScale) -> some ComposeNode {
    let shape = shape(at: scale)
    return UnifiedColorNode(Constants.backgroundColor(state: state))
      .onUpdate { renderable, _ in
        renderable.layer.shape = shape
      }
      .onRemove { renderable, _ in
        renderable.layer.shape = nil
      }
      .overlay {
        LayerNode<BorderLayer>(update: { layer, _ in
          layer.borderWidth = Constants.borderWidth(at: scale)
          layer.borderContent = .gradient(.linearGradient(Constants.borderColor))
          layer.borderMask = .shape(shape)
        })
      }
      .dropShadow(
        color: Constants.gray(0.97),
        opacity: 1,
        radius: 0,
        offset: CGSize(width: 0, height: state == .pressed ? 1 : scale.halfPoint),
        path: { shape.path(in: CGRect(origin: .zero, size: $0)) }
      )
  }

  /// Makes the shadows inside the button, which make it look pushed into the bar.
  ///
  /// - Parameters:
  ///   - isPressed: Whether the button is pressed.
  ///   - scale: The scale of the display.
  /// - Returns: The content.
  @ComposeContentBuilder
  private func makeInnerShadows(isPressed: Bool, scale: DisplayScale) -> ComposeContent {
    let shape = shape(at: scale)
    let path: (CGSize) -> CGPath = { shape.path(in: CGRect(origin: .zero, size: $0)) }

    #if os(macOS)
    InnerShadowNode(color: Constants.gray(0.55), opacity: 1, radius: 1 + (isPressed ? 1 : 0), offset: CGSize(width: 0, height: 1), path: path)
    InnerShadowNode(color: Constants.gray(0.5), opacity: 0.3, radius: 1, offset: CGSize(width: 0, height: -1), path: path)
    #else
    let halfPoint = scale.halfPoint
    InnerShadowNode(color: Constants.gray(0.5), opacity: 1, radius: halfPoint + (isPressed ? 1 : 0), offset: CGSize(width: 0, height: 1), path: path)
    // the line along the top edge
    InnerShadowNode(
      color: Constants.gray(isPressed ? 0.5 : 0.6),
      opacity: 1,
      radius: isPressed ? 1 : 0,
      offset: CGSize(width: 0, height: isPressed ? 1 + halfPoint : 1),
      path: path
    )
    InnerShadowNode(color: Constants.gray(0.5), opacity: 0.3, radius: 1, offset: CGSize(width: 0, height: -halfPoint), path: path)
    #endif
  }

  /// The width of a title.
  ///
  /// - Parameter title: The title.
  /// - Returns: The width.
  static func width(of title: String) -> CGFloat {
    title.size(withAttributes: [.font: NavigationBarStyle.buttonFont]).width
  }

  // MARK: - Constants

  private enum Constants {

    /// The width that a title has at least.
    static let minTitleWidth = NavigationBarButtonItem.width(of: "Back")

    /// The space beside a title.
    static let titlePadding: CGFloat = 8

    /// How far the content of a back button is moved away from the arrow.
    static let arrowContentOffset: CGFloat = 7

    #if os(macOS)
    // a label on macOS is in whole points, so its text starts at the left edge
    static let textAlignment: NSTextAlignment = .left
    static let labelAlignment: Layout.Alignment = .left
    #else
    static let textAlignment: NSTextAlignment = .center
    static let labelAlignment: Layout.Alignment = .center
    #endif

    #if os(macOS)
    static func borderWidth(at scale: DisplayScale) -> CGFloat {
      1
    }

    static let borderColor = LinearGradientColor([gray(0.55), gray(0.65)])
    #else
    static func borderWidth(at scale: DisplayScale) -> CGFloat {
      scale.halfPoint
    }

    static let borderColor = LinearGradientColor([gray(0.4), gray(0.6)])
    #endif

    /// The color of the background.
    ///
    /// - Parameter state: The button's state.
    /// - Returns: The color.
    static func backgroundColor(state: ButtonState) -> LinearGradientColor {
      switch state {
      case .hovered:
        return LinearGradientColor([.whiteBlue(0.9), .whiteBlue(0.78)])
      case .pressed:
        return LinearGradientColor([.whiteBlue(0.7), .whiteBlue(0.83)])
      case .normal,
           .selected,
           .disabled:
        return LinearGradientColor([.whiteBlue(0.95), .whiteBlue(0.83)])
      }
    }

    /// Makes a gray.
    ///
    /// - Parameter white: The brightness.
    /// - Returns: The gray.
    static func gray(_ white: CGFloat) -> Color {
      Color(hue: 0, saturation: 0, brightness: white, alpha: 1)
    }
  }
}
