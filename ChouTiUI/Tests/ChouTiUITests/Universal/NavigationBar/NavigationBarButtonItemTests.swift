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
    expect(item.size) == CGSize(width: 50, height: Sizing.iOS.navigationBarButtonHeight)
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
    expect(short.size) == shortest.size
    expect(long.size.width > shortest.size.width) == true
    expect(long.size.height) == Sizing.iOS.navigationBarButtonHeight

    // then: a back button has space for its arrow
    expect(NavigationBarButtonItem.back("Back", action: {}).size.width) == shortest.size.width + 7
  }

  // MARK: - Content

  func test_content() throws {
    for item in [NavigationBarButtonItem.title("Done", action: {}), .back("Home", action: {})] {
      for state in [ButtonState.normal, .pressed] {
        // given: a view that shows the button's content
        let view = ComposeView { item.makeContent(state: state) }
        let window = RouterTestWindow(view: view)
        defer { window.close() }

        // when: it renders
        view.refresh(animated: false)

        // then: it has a background in the button's shape, and a border of the button's size
        let layers = allLayers(of: view)
        expect(layers.contains { $0.shape != nil }) == true
        let border = try layers.compactMap { $0 as? BorderLayer }.first.unwrap()
        expect(border.bounds.size) == item.size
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
      let view = ComposeView { item.makeContent(state: state) }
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
    let view = ComposeView { VStack { item.makeContent(state: .normal) }.transition(.opacity()) }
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
    let view = ComposeView { item.makeContent(state: .pressed) }
    view.frame = CGRect(origin: .zero, size: item.size)

    // when: it renders
    view.refresh(animated: false)

    // then: it shows only the content, for the state
    expect(states.contains(.pressed)) == true
    expect(allLayers(of: view).contains { $0 is BorderLayer }) == false
  }

  func test_node() {
    // given: a view that shows the button
    let item = NavigationBarButtonItem.title("Done", action: {})
    let view = ComposeView { item.makeNode() }
    view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)

    // when: it renders
    view.refresh(animated: false)

    // then: it has a button of the button's size
    let buttons = allSubviews(of: view).compactMap { $0 as? ButtonView }
    expect(buttons.map(\.frame.size)) == [item.size]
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
      let view = ComposeView { item.makeNode() }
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
    let view = ComposeView { item.makeNode() }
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
    let view = ComposeView { item.makeNode() }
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
