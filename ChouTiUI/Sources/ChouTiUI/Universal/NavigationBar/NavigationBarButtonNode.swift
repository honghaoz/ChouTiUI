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
  /// On macOS, the left arrow key also taps a back button. The bar decides when the button gets it.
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
    .selected(isSelected)
    .pressedStateDurationAfterTap(holdsPressedLook ? Constants.pressedLookDurationAfterTap : nil)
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
      // a selected button with a border looks pressed, and its custom content still gets the selected state
      let looksPressed = state == .pressed || state == .selected
      ZStack {
        makeBackground(state: looksPressed ? .pressed : state, scale: scale)
        makeLabel(state: state, looksPressed: looksPressed, scale: scale)
        makeInnerShadows(isPressed: looksPressed, scale: scale)
      }
      .frame(size(at: scale))
    case .borderless:
      makeLabel(state: state, looksPressed: state == .pressed, scale: scale)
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
    case .shape:
      width = Sizing.iOS.navigationBarButtonHeight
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

  /// Makes the title, the shape or the custom content, moved away from the arrow of a back button.
  ///
  /// - Parameters:
  ///   - state: The button's state.
  ///   - looksPressed: Whether the title looks pressed.
  ///   - scale: The scale of the display.
  /// - Returns: The node.
  private func makeLabel(state: ButtonState, looksPressed: Bool, scale: DisplayScale) -> some ComposeNode {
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
            .textShadow(Themed(NavigationBarStyle.titleShadow(opacity: looksPressed ? 0.5 : 1)))
            .textAlignment(Constants.textAlignment)
            .fixedSize()
            // a label can be a bit wider than its text
            .frame(width: .fixed(titleWidth.ceil(nearest: scale.pixel)), height: .flexible, alignment: Constants.labelAlignment)
            .offset(y: -NavigationBarStyle.buttonTitleOffset(at: scale))
        case .shape(let shape):
          makeShape(shape, state: state, scale: scale)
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

  /// Makes a shape cut into the bar, which glows white while pressed and blue while selected.
  ///
  /// - Parameters:
  ///   - shape: The shape.
  ///   - state: The button's state.
  ///   - scale: The scale of the display.
  /// - Returns: The node.
  private func makeShape(_ shape: any Shape, state: ButtonState, scale: DisplayScale) -> some ComposeNode {
    let look = ShapeLook(state: state, scale: scale)
    let path: (CGSize) -> CGPath = { shape.path(in: CGRect(origin: .zero, size: $0)) }
    return UnifiedColorNode(look.fill)
      .onUpdate { renderable, _ in
        renderable.layer.shape = shape
      }
      .onRemove { renderable, _ in
        renderable.layer.shape = nil
      }
      .overlay {
        LayerNode<BorderLayer>(update: { layer, _ in
          layer.borderWidth = scale.halfPoint
          layer.borderContent = .gradient(.linearGradient(look.border))
          layer.borderMask = .shape(shape)
        })
        if let innerShadowOpacity = look.innerShadowOpacity {
          InnerShadowNode(color: .black, opacity: innerShadowOpacity, radius: 1, offset: CGSize(width: 0, height: 1), path: path)
        }
      }
      .underlay {
        // the first shadow is the closest to the shape
        for shadow in look.shadows.reversed() {
          DropShadowNode(color: shadow.color, opacity: shadow.opacity, radius: shadow.radius, offset: shadow.offset, path: { size in
            Self.spread(path(size), by: shadow.spread)
          })
        }
      }
  }

  /// Grows a path outward, for a shadow that spreads beyond the shape. A side that the path doesn't draw, which a fill
  /// closes, doesn't grow.
  ///
  /// - Parameters:
  ///   - path: The path.
  ///   - spread: How far the path grows.
  /// - Returns: The grown path.
  static func spread(_ path: CGPath, by spread: CGFloat) -> CGPath {
    guard spread > 0 else {
      return path
    }
    if #available(macOS 13.0, iOS 16.0, tvOS 16.0, visionOS 1.0, *) {
      return path.union(stroke(along: path, spread: spread), using: .winding)
    } else {
      return spreadWithoutUnion(path, by: spread)
    }
  }

  /// Grows a path outward for a fill with the non-zero rule, for systems without a path union. A subpath that crosses
  /// itself may leave gaps.
  ///
  /// - Parameters:
  ///   - path: The path.
  ///   - spread: How far the path grows.
  /// - Returns: The path with a stroke along it.
  static func spreadWithoutUnion(_ path: CGPath, by spread: CGFloat) -> CGPath {
    // the path's winding number is at most its number of subpaths either way around, so the stroke is added once more
    // than that and the path can't cancel it, whichever way either goes around
    let stroke = stroke(along: path, spread: spread)
    let grown = CGMutablePath()
    grown.addPath(path)
    for _ in 0 ... path.subpaths().count {
      grown.addPath(stroke)
    }
    return grown
  }

  /// Makes a stroke along a path, which covers a spread on both sides of its edge.
  ///
  /// - Parameters:
  ///   - path: The path.
  ///   - spread: How far the stroke goes from the edge.
  /// - Returns: The stroke's outline.
  private static func stroke(along path: CGPath, spread: CGFloat) -> CGPath {
    path.copy(strokingWithWidth: spread * 2, lineCap: .butt, lineJoin: .miter, miterLimit: 10)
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

  // MARK: - Shape Look

  /// The colors and shadows of a shape cut into the bar.
  struct ShapeLook {

    /// A shadow outside the shape.
    struct Shadow {

      let color: Color
      let opacity: CGFloat
      var radius: CGFloat = 0
      var spread: CGFloat = 0
      var offset: CGSize = .zero
    }

    /// The fill.
    let fill: LinearGradientColor

    /// The border.
    let border: LinearGradientColor

    /// The opacity of the shadow inside the shape, or nil for none.
    let innerShadowOpacity: CGFloat?

    /// The shadows outside the shape, the closest first.
    let shadows: [Shadow]

    /// Initialize the look for a button's state.
    ///
    /// - Parameters:
    ///   - state: The button's state.
    ///   - scale: The scale of the display.
    init(state: ButtonState, scale: DisplayScale) {
      switch state {
      case .pressed:
        fill = LinearGradientColor([Constants.gray(0.2), Constants.gray(0.5)])
        border = LinearGradientColor([Constants.gray(0.2), Constants.gray(0.5)])
        innerShadowOpacity = 0.5
        shadows = [Shadow(color: .white, opacity: 1, radius: 8, spread: 2)]
      case .selected:
        fill = LinearGradientColor([Self.blue(0.1, 1), Self.blue(0.15, 1), Self.blue(0.2, 0.95), Self.blue(0.1, 0.95)], [0, 0.5, 0.5, 1])
        border = LinearGradientColor([Self.blue(0, 1), Self.blue(0.1, 1), Self.blue(0.1, 1), Self.blue(0, 1)], [0, 0.5, 0.5, 1])
        innerShadowOpacity = nil
        shadows = [
          Shadow(color: Self.blue(1, 1), opacity: 0.8, spread: scale.halfPoint),
          Shadow(color: Self.blue(1, 1), opacity: 0.3, radius: 4, spread: 1),
          Shadow(color: Self.blue(1, 1), opacity: 0.8, radius: 8, spread: 2),
        ]
      case .normal,
           .hovered,
           .disabled:
        fill = LinearGradientColor([Constants.gray(0.55), Constants.gray(0.7)])
        border = LinearGradientColor([Constants.gray(0.35), Constants.gray(0.6)])
        innerShadowOpacity = 0.333
        shadows = [Shadow(color: .white, opacity: 0.5, offset: CGSize(width: 0, height: 1))]
      }
    }

    /// Makes the blue of a selected shape.
    ///
    /// - Parameters:
    ///   - saturation: The saturation.
    ///   - brightness: The brightness.
    /// - Returns: The blue.
    private static func blue(_ saturation: CGFloat, _ brightness: CGFloat) -> Color {
      Color(hue: 212 / 360, saturation: saturation, brightness: brightness, alpha: 1)
    }
  }

  // MARK: - Constants

  private enum Constants {

    /// The width that a title has at least.
    static let minTitleWidth = NavigationBarButtonItem.width(of: "Back")

    /// The space beside a title.
    static let titlePadding: CGFloat = 8

    /// How far the content of a back button is moved away from the arrow.
    static let arrowContentOffset: CGFloat = 7

    /// How long a button that holds its pressed look keeps it after a tap: a bit longer than a page takes to slide in.
    static let pressedLookDurationAfterTap: TimeInterval = 0.4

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
