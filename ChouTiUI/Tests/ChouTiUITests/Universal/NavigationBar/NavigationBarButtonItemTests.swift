//
//  NavigationBarButtonItemTests.swift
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
import Carbon.HIToolbox.Events
#endif

@testable import ChouTi
@testable import ComposeUI

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class NavigationBarButtonItemTests: XCTestCase {

  // MARK: - Items

  func test_title() {
    // given: a button with a text
    var tapCount = 0
    let item = NavigationBarButtonItem.title("Done", action: { tapCount += 1 })

    // then: it has a border, and isn't a back button
    expect(item.style) == .bordered
    expect(item.isBack) == false

    // when: call its action
    item.action()

    // then: the block is called
    expect(tapCount) == 1
  }

  func test_custom() {
    // given: a button with custom content
    let item = NavigationBarButtonItem.custom(width: 50, content: { _ in SpacerNode() }, action: {})

    // then: it has no border
    expect(item.style) == .borderless
    expect(item.isBack) == false
    expect(item.size(at: .mainScreen)) == CGSize(width: 50, height: Sizing.iOS.navigationBarButtonHeight)
  }

  func test_back() {
    // given: a back button
    let item = NavigationBarButtonItem.back("Home", action: {})

    // then: it has the shape of a back button
    expect(item.isBack) == true
    expect(item.style) == .bordered
  }

  // MARK: - Size

  func test_size() {
    // given: buttons with a short and a long text
    let short = NavigationBarButtonItem.title("A", action: {})
    let shortest = NavigationBarButtonItem.title("Back", action: {})
    let long = NavigationBarButtonItem.title("A long title", action: {})

    // then: a short one is as wide as the default back button
    expect(short.size(at: .mainScreen)) == shortest.size(at: .mainScreen)
    expect(long.size(at: .mainScreen).width > shortest.size(at: .mainScreen).width) == true
    expect(long.size(at: .mainScreen).height) == Sizing.iOS.navigationBarButtonHeight

    // then: a back button has space for its arrow
    expect(NavigationBarButtonItem.back("Back", action: {}).size(at: .mainScreen).width) == shortest.size(at: .mainScreen).width + 7
  }

  func test_size_scale() throws {
    let item = NavigationBarButtonItem.title("A long title", action: {})
    for scale in [1, 2, 3] as [CGFloat] {
      // when: get the size for a scale
      let width = item.size(at: DisplayScale(scale)).width

      // then: it is in whole pixels, and less than one pixel wider than the text with its spaces
      expect(abs(width * scale - (width * scale).rounded()) < 1e-6) == true
      let textWidth = "A long title".size(withAttributes: [.font: NavigationBarStyle.buttonFont]).width
      expect(width >= textWidth + 16) == true
      expect(width < textWidth + 16 + 1 / scale) == true
    }
  }

  // MARK: - Content

  func test_content_scale() throws {
    for scale in [DisplayScale(1), DisplayScale(2), DisplayScale(3)] {
      // given: a view that shows the button's content for a scale
      let item = NavigationBarButtonItem.title("Done", action: {})
      let view = ComposeView { item.makeContent(state: .normal, scale: scale) }
      let window = RouterTestWindow(view: view)
      defer { window.close() }

      // when: it renders
      view.refresh(animated: false)

      // then: the thin lines are in whole pixels of that scale
      let layers = allLayers(of: view)
      let border = try layers.compactMap { $0 as? BorderLayer }.first.unwrap()
      #if os(macOS)
      expect(border.borderWidth) == 1
      #else
      expect(border.borderWidth) == scale.halfPoint
      #endif
      let shadow = try layers.first { $0 is DropShadowLayer }.unwrap()
      expect(shadow.shadowOffset) == CGSize(width: 0, height: scale.halfPoint)
    }
  }

  func test_content() throws {
    for item in [NavigationBarButtonItem.title("Done", action: {}), .back("Home", action: {})] {
      for state in [ButtonState.normal, .pressed] {
        // given: a view that shows the button's content
        let view = ComposeView { item.makeContent(state: state, scale: .mainScreen) }
        let window = RouterTestWindow(view: view)
        defer { window.close() }

        // when: it renders
        view.refresh(animated: false)

        // then: it has a background in the button's shape, and a border of the button's size
        let layers = allLayers(of: view)
        expect(layers.contains { $0.shape != nil }) == true
        let border = try layers.compactMap { $0 as? BorderLayer }.first.unwrap()
        expect(border.bounds.size) == item.size(at: .mainScreen)
      }
    }
  }

  func test_content_backgroundColor() throws {
    let cases: [(ButtonState, [Color])] = [
      (.normal, [.whiteBlue(0.95), .whiteBlue(0.83)]),
      (.hovered, [.whiteBlue(0.9), .whiteBlue(0.78)]),
      (.pressed, [.whiteBlue(0.7), .whiteBlue(0.83)]),
      (.selected, [.whiteBlue(0.95), .whiteBlue(0.83)]),
      (.disabled, [.whiteBlue(0.95), .whiteBlue(0.83)]),
    ]
    for (state, colors) in cases {
      // given: a view that shows a button
      let item = NavigationBarButtonItem.title("Done", action: {})
      let view = ComposeView { item.makeContent(state: state, scale: .mainScreen) }
      let window = RouterTestWindow(view: view)
      defer { window.close() }

      // when: it renders
      view.refresh(animated: false)

      // then: the background has the colors of the state
      expect(try backgroundColors(of: view), "\(state)") == colors.map(\.cgColor)
    }
  }

  func test_content_removal() throws {
    // given: a view that shows a button, which fades out when it's removed
    let item = NavigationBarButtonItem.title("Done", action: {})
    let view = ComposeView { VStack { item.makeContent(state: .normal, scale: .mainScreen) }.transition(.opacity()) }
    let window = RouterTestWindow(view: view)
    defer { window.close() }
    view.refresh(animated: false)
    let background = try allLayers(of: view).first { $0.shape != nil }.unwrap()

    // when: the button is removed with animation
    view.setContent { Spacer() }
    view.refresh(animated: true)

    // then: the background keeps its shape while it fades out, and is back to normal afterwards
    expect(background.shape) != nil
    expect(background.shape).toEventually(beNil())
  }

  func test_content_borderless() {
    // given: a view that shows a button without a border
    var states: [ButtonState] = []
    let item = NavigationBarButtonItem.custom(
      width: 40,
      content: { state in
        _ = states.append(state)
        ColorNode(.red)
      },
      action: {}
    )
    let view = ComposeView { item.makeContent(state: .pressed, scale: .mainScreen) }
    view.frame = CGRect(origin: .zero, size: item.size(at: .mainScreen))

    // when: it renders
    view.refresh(animated: false)

    // then: it shows only the content, for the state
    expect(states.contains(.pressed)) == true
    expect(allLayers(of: view).contains { $0 is BorderLayer }) == false
  }

  func test_node() {
    // given: a view that shows the button
    let item = NavigationBarButtonItem.title("Done", action: {})
    let view = ComposeView { item.makeNode(scale: .mainScreen) }
    view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)

    // when: it renders
    view.refresh(animated: false)

    // then: it has a button of the button's size
    let buttons = allSubviews(of: view).compactMap { $0 as? ButtonView }
    expect(buttons.map(\.frame.size)) == [item.size(at: .mainScreen)]
  }

  func test_node_accessibilityLabel() throws {
    let items: [(NavigationBarButtonItem, String?)] = [
      (.title("Done", action: {}), "Done"),
      (.back("Home", action: {}), "Home"),
      (.custom(accessibilityLabel: "Help", content: { _ in SpacerNode() }, action: {}), "Help"),
      (.custom(content: { _ in SpacerNode() }, action: {}), nil),
    ]
    for (item, label) in items {
      // given: a view that shows the button
      let view = ComposeView { item.makeNode(scale: .mainScreen) }
      view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)

      // when: it renders
      view.refresh(animated: false)

      // then: the button has its name for VoiceOver
      let button = try allSubviews(of: view).compactMap { $0 as? ButtonView }.first.unwrap()
      #if canImport(AppKit)
      expect(button.accessibilityLabel()) == label
      #endif
      #if canImport(UIKit)
      expect(button.accessibilityLabel) == label
      #endif
    }
  }

  #if canImport(AppKit)
  func test_node_hover() throws {
    // given: a view that shows the button
    let item = NavigationBarButtonItem.title("Done", action: {})
    let view = ComposeView { item.makeNode(scale: .mainScreen) }
    let window = RouterTestWindow(view: view)
    defer { window.close() }
    view.refresh(animated: false)
    let mouseEventView = try allSubviews(of: view).compactMap { $0 as? ButtonView }.first.unwrap().buttonTest.mouseEventView
    let normal = [Color.whiteBlue(0.95), .whiteBlue(0.83)].map(\.cgColor)
    let hovered = [Color.whiteBlue(0.9), .whiteBlue(0.78)].map(\.cgColor)
    expect(try backgroundColors(of: view)) == normal

    // when: the mouse enters the button
    mouseEventView.mouseEntered(with: NSEvent())

    // then: the background is darker at once
    expect(try backgroundColors(of: view)) == hovered

    // when: the mouse exits the button
    mouseEventView.mouseExited(with: NSEvent())

    // then: the background is the normal one
    expect(try backgroundColors(of: view)) == normal
  }

  func test_node_press() throws {
    // given: a view that shows the button
    var tapCount = 0
    var states: [ButtonState] = []
    let item = NavigationBarButtonItem.custom(
      width: 40,
      content: { state in
        _ = states.append(state)
        ColorNode(.red)
      },
      action: { tapCount += 1 }
    )
    let view = ComposeView { item.makeNode(scale: .mainScreen) }
    view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
    view.refresh(animated: false)
    let button = try allSubviews(of: view).compactMap { $0 as? ButtonView }.first.unwrap()

    // when: press the button
    button.buttonTest.handlePress(with: .began)

    // then: it shows the pressed state
    expect(states.last) == .pressed
    expect(tapCount) == 0

    // when: release it
    button.buttonTest.handlePress(with: .ended)

    // then: it shows the normal state, and the action is called once
    expect(states.last).toEventually(beEqual(to: .normal))
    expect(tapCount) == 1
  }

  func test_node_isEnabled() throws {
    // given: a view that shows a button that takes taps only when it's enabled
    var tapCount = 0
    var isEnabled = false
    let item = NavigationBarButtonItem.title("Done", action: { tapCount += 1 })
    let view = ComposeView { item.makeNode(scale: .mainScreen, isEnabled: { isEnabled }) }
    view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
    view.refresh(animated: false)
    let button = try allSubviews(of: view).compactMap { $0 as? ButtonView }.first.unwrap()

    // when: tap it while it's disabled
    button.buttonTest.handlePress(with: .began)
    button.buttonTest.handlePress(with: .ended)

    // then: the action isn't called
    expect(tapCount) == 0

    // when: tap it once it's enabled
    isEnabled = true
    button.buttonTest.handlePress(with: .began)
    button.buttonTest.handlePress(with: .ended)

    // then: the action is called
    expect(tapCount) == 1
  }

  func test_node_backKey() throws {
    for (item, isBack) in [(NavigationBarButtonItem.back("Home", action: {}), true), (.title("Home", action: {}), false)] {
      // given: a button in a window, whose action counts taps
      var tapCount = 0
      var isEnabled = true
      let counted = isBack ? NavigationBarButtonItem.back(item.accessibilityLabel ?? "", action: { tapCount += 1 }) : .title("Home", action: { tapCount += 1 })
      let view = ComposeView { counted.makeNode(scale: .mainScreen, isEnabled: { isEnabled }) }
      view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
      let window = RouterTestWindow(view: view)
      defer { window.close() }
      view.refresh(animated: false)

      // when: press the left arrow key
      let isHandled = try view.window.unwrap().performKeyEquivalent(with: .arrowKey(in: view.window))

      // then: only a back button takes it, and taps itself after its pressed state shows
      expect(isHandled) == isBack
      expect(tapCount) == 0
      expect(tapCount).toEventually(beEqual(to: isBack ? 1 : 0))

      // when: press it while the button is disabled
      isEnabled = false
      let isHandledWhileDisabled = try view.window.unwrap().performKeyEquivalent(with: .arrowKey(in: view.window))

      // then: the button doesn't take it
      expect(isHandledWhileDisabled) == false
    }
  }

  func test_isBackKey() throws {
    // given: a window with a text field
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 200, height: 24))
    view.addSubview(field)
    let window = RouterTestWindow(view: view)
    defer { window.close() }
    let nsWindow = try view.window.unwrap()
    nsWindow.makeFirstResponder(nil)

    // then: only the left arrow key alone goes back
    expect(NavigationBarButtonItem.isBackKey(.arrowKey(in: nsWindow))) == true
    expect(NavigationBarButtonItem.isBackKey(.arrowKey(type: .keyUp, in: nsWindow))) == false
    expect(NavigationBarButtonItem.isBackKey(.arrowKey(kVK_RightArrow, character: NSRightArrowFunctionKey, in: nsWindow))) == false
    for modifierFlags in [NSEvent.ModifierFlags.command, .option, .control, .shift] {
      expect(NavigationBarButtonItem.isBackKey(.arrowKey(modifierFlags: modifierFlags, in: nsWindow))) == false
    }
    expect(NavigationBarButtonItem.isBackKey(.arrowKey(modifierFlags: .capsLock, in: nsWindow))) == true

    // when: the user types in the text field
    nsWindow.makeFirstResponder(field)

    // then: the key moves the cursor instead
    expect(NavigationBarButtonItem.isBackKey(.arrowKey(in: nsWindow))) == false
  }
  #endif

  // MARK: - Helpers

  /// The colors of a button's background.
  ///
  /// - Parameter view: The view that shows the button.
  /// - Returns: The colors, from the top to the bottom.
  private func backgroundColors(of view: View) throws -> [CGColor] {
    let gradients = allLayers(of: view).compactMap { $0 as? CAGradientLayer }
    let background = try gradients.first { !($0.superlayer is BorderLayer) }.unwrap()
    return try (background.colors as? [CGColor]).unwrap()
  }

  /// The layers of a view and its subviews, whether the subviews' layers are in the view's layer or not.
  ///
  /// - Parameter view: The view.
  /// - Returns: The layers, with the view's own layer first.
  private func allLayers(of view: View) -> [CALayer] {
    /// The layers in a layer.
    ///
    /// - Parameter layer: The layer.
    /// - Returns: The layer itself and all layers below it.
    func layers(in layer: CALayer) -> [CALayer] {
      [layer] + (layer.sublayers ?? []).flatMap { layers(in: $0) }
    }
    return ([view] + allSubviews(of: view)).flatMap { view -> [CALayer] in
      let layer: CALayer? = view.layer
      return layer.map { layers(in: $0) } ?? []
    }
  }

  /// The subviews of a view, at all levels.
  ///
  /// - Parameter view: The view.
  /// - Returns: The subviews, without the view itself.
  private func allSubviews(of view: View) -> [View] {
    view.subviews + view.subviews.flatMap { allSubviews(of: $0) }
  }
}
