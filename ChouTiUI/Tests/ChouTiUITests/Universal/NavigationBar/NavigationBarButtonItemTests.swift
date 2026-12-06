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

    // then: it has a border, isn't a back button, and has no keyboard shortcuts
    expect(item.style) == .bordered
    expect(item.isBack) == false
    expect(item.keyEquivalents.isEmpty) == true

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

    // then: it has the shape of a back button, and the left arrow key taps it on macOS
    expect(item.isBack) == true
    expect(item.style) == .bordered
    #if canImport(AppKit)
    expect(item.keyEquivalents) == [.leftArrow]
    #else
    expect(item.keyEquivalents.isEmpty) == true
    #endif
  }

  func test_shape() {
    // given: a button with a shape
    var tapCount = 0
    let item = NavigationBarButtonItem.shape(Circle(), accessibilityLabel: "Help", action: { tapCount += 1 })

    // then: it has no border, and is a square as high as a button
    expect(item.style) == .borderless
    expect(NavigationBarButtonItem.shape(Circle(), style: .bordered, accessibilityLabel: nil, action: {}).style) == .bordered
    expect(item.isBack) == false
    expect(item.accessibilityLabel) == "Help"
    expect(item.isSelected) == false
    expect(item.holdsPressedLook) == false
    let height = Sizing.iOS.navigationBarButtonHeight
    expect(item.size(at: .mainScreen)) == CGSize(width: height, height: height)

    // when: call its action
    item.action()

    // then: the block is called
    expect(tapCount) == 1
  }

  func test_selected_holdsPressedLook_keyEquivalents() {
    // given: buttons that are selected, hold their pressed look and have a keyboard shortcut
    let items: [NavigationBarButtonItem] = [
      .title("Edit", isSelected: true, holdsPressedLook: true, keyEquivalents: ["e"], action: {}),
      .shape(Circle(), accessibilityLabel: nil, isSelected: true, holdsPressedLook: true, keyEquivalents: ["e"], action: {}),
      .custom(isSelected: true, holdsPressedLook: true, keyEquivalents: ["e"], content: { _ in SpacerNode() }, action: {}),
    ]

    // then: they keep all three
    for item in items {
      expect(item.isSelected) == true
      expect(item.holdsPressedLook) == true
      expect(item.keyEquivalents) == ["e"]
    }

    // then: a back button does neither
    let back = NavigationBarButtonItem.back("Home", action: {})
    expect(back.isSelected) == false
    expect(back.holdsPressedLook) == false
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
      (.selected, [.whiteBlue(0.7), .whiteBlue(0.83)]),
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

  func test_content_selected() throws {
    for style in [NavigationBarButtonItem.Style.bordered, .borderless] {
      // given: a view that shows a selected button with custom content, and one with a title
      var states: [ButtonState] = []
      let custom = NavigationBarButtonItem.custom(
        width: 40,
        style: style,
        content: { state in
          _ = states.append(state)
          ColorNode(.red)
        },
        action: {}
      )
      let title = NavigationBarButtonItem.title("Edit", style: style, action: {})
      let view = ComposeView {
        HStack {
          custom.makeContent(state: .selected, scale: .mainScreen)
          title.makeContent(state: .selected, scale: .mainScreen)
        }
      }
      let window = RouterTestWindow(view: view)
      defer { window.close() }

      // when: it renders
      view.refresh(animated: false)

      // then: the custom content gets the selected state
      expect(states.last, "\(style)") == .selected

      // then: a title with a border looks pressed, and one without a border looks normal
      let text = try allSubviews(of: view).compactMap { $0 as? TextLabelView }.first.unwrap().attributedString
      let shadowColor: Any? = try (text.attribute(.shadow, at: 0, effectiveRange: nil) as? NSShadow).unwrap().shadowColor
      expect(try (shadowColor as? Color).unwrap().cgColor.alpha, "\(style)") == (style == .bordered ? 0.5 : 1)
    }
  }

  func test_content_shape() throws {
    let scale = DisplayScale(2)
    let cases: [(state: ButtonState, innerShadowOpacity: Float?, shadows: [(opacity: Float, radius: CGFloat, spread: CGFloat)])] = [
      (.normal, 0.333, [(0.5, 0, 0)]),
      (.hovered, 0.333, [(0.5, 0, 0)]),
      (.disabled, 0.333, [(0.5, 0, 0)]),
      (.pressed, 0.5, [(1, 8, 2)]),
      (.selected, nil, [(0.8, 8, 2), (0.3, 4, 1), (0.8, 0, scale.halfPoint)]),
    ]
    for (state, innerShadowOpacity, shadows) in cases {
      // given: a view that shows a button with a shape
      let item = NavigationBarButtonItem.shape(Rectangle(), accessibilityLabel: nil, action: {})
      let view = ComposeView { item.makeContent(state: state, scale: scale) }
      let window = RouterTestWindow(view: view)
      defer { window.close() }

      // when: it renders
      view.refresh(animated: false)

      // then: the shape is cut into the bar, with a thin border
      let size = item.size(at: scale)
      let layers = allLayers(of: view)
      expect(layers.contains { $0.shape is Rectangle }, "\(state)") == true
      let border = try layers.compactMap { $0 as? BorderLayer }.first.unwrap()
      expect(border.borderWidth) == scale.halfPoint
      expect(border.bounds.size) == size

      // then: it has the shadows of the state, the farthest first, spread beyond the shape
      expect(layers.compactMap { $0 as? InnerShadowLayer }.map(\.shadowOpacity), "\(state)") == innerShadowOpacity.map { [$0] } ?? []
      let dropShadows = layers.compactMap { $0 as? DropShadowLayer }
      expect(dropShadows.count, "\(state)") == shadows.count
      for (layer, shadow) in zip(dropShadows, shadows) {
        expect(layer.shadowOpacity, "\(state)") == shadow.opacity
        expect(layer.shadowRadius, "\(state)") == shadow.radius
        let bounds = try layer.shadowPath.unwrap().boundingBoxOfPath
        expect(bounds.width, "\(state)").to(beApproximatelyEqual(to: size.width + shadow.spread * 2, within: 1e-6))
        expect(bounds.minX, "\(state)").to(beApproximatelyEqual(to: -shadow.spread, within: 1e-6))
      }
    }
  }

  func test_content_shape_bordered() throws {
    let cases: [(state: ButtonState, backgroundState: ButtonState)] = [
      (.normal, .normal),
      (.pressed, .pressed),
      (.selected, .pressed),
    ]
    for (state, backgroundState) in cases {
      // given: a view that shows a button with a shape and a border, and a bordered title for the background's look
      let item = NavigationBarButtonItem.shape(Circle(), style: .bordered, accessibilityLabel: nil, action: {})
      let view = ComposeView { item.makeContent(state: state, scale: .mainScreen) }
      let window = RouterTestWindow(view: view)
      defer { window.close() }
      let title = NavigationBarButtonItem.title("Done", action: {})
      let titleView = ComposeView { title.makeContent(state: backgroundState, scale: .mainScreen) }
      let titleWindow = RouterTestWindow(view: titleView)
      defer { titleWindow.close() }

      // when: they render
      view.refresh(animated: false)
      titleView.refresh(animated: false)

      // then: the shape is cut into a bordered background, which looks pressed while the button is selected
      let layers = allLayers(of: view)
      expect(layers.contains { $0.shape is Circle }, "\(state)") == true
      expect(layers.compactMap { $0 as? BorderLayer }.count, "\(state)") == 2
      expect(try backgroundColors(of: view), "\(state)") == (try backgroundColors(of: titleView))

      // then: the shape has the look of the button's own state
      let shapeShadowCount = state == .selected ? 3 : 1
      expect(layers.compactMap { $0 as? DropShadowLayer }.count, "\(state)") == shapeShadowCount + 1 // the background's
    }
  }

  func test_content_shape_scale() throws {
    for scale in [DisplayScale(1), DisplayScale(2), DisplayScale(3)] {
      // given: a view that shows a selected button with a shape for a scale
      let item = NavigationBarButtonItem.shape(Rectangle(), accessibilityLabel: nil, action: {})
      let view = ComposeView { item.makeContent(state: .selected, scale: scale) }
      let window = RouterTestWindow(view: view)
      defer { window.close() }

      // when: it renders
      view.refresh(animated: false)

      // then: the border and the closest glow are in whole pixels of that scale
      let layers = allLayers(of: view)
      expect(try layers.compactMap { $0 as? BorderLayer }.first.unwrap().borderWidth) == scale.halfPoint
      let closest = try layers.compactMap { $0 as? DropShadowLayer }.last.unwrap()
      expect(try closest.shadowPath.unwrap().boundingBoxOfPath.minX).to(beApproximatelyEqual(to: -scale.halfPoint, within: 1e-6))
    }
  }

  func test_content_shape_removal() throws {
    // given: a view that shows a button with a shape
    let item = NavigationBarButtonItem.shape(Rectangle(), accessibilityLabel: nil, action: {})
    let view = ComposeView { item.makeContent(state: .normal, scale: .mainScreen) }
    let window = RouterTestWindow(view: view)
    defer { window.close() }
    view.refresh(animated: false)
    let fill = try allLayers(of: view).first { $0.shape is Rectangle }.unwrap()

    // when: the button is removed
    view.setContent { Spacer() }
    view.refresh(animated: false)

    // then: the fill is back to normal, so it can be used again
    expect(fill.shape) == nil
  }

  func test_spread() {
    // given: a square drawn either way around, a rounded square, a triangle that isn't closed, and a ring with a hole
    let rect = CGRect(x: 0, y: 0, width: 20, height: 20)
    let square = CGPath(rect: rect, transform: nil)
    let counterclockwiseSquare = CGMutablePath()
    counterclockwiseSquare.move(to: .zero)
    counterclockwiseSquare.addLine(to: CGPoint(x: 0, y: 20))
    counterclockwiseSquare.addLine(to: CGPoint(x: 20, y: 20))
    counterclockwiseSquare.addLine(to: CGPoint(x: 20, y: 0))
    counterclockwiseSquare.closeSubpath()
    let roundedSquare = Rectangle(cornerRadius: 6).path(in: rect)
    let triangle = CGMutablePath()
    triangle.move(to: .zero)
    triangle.addLine(to: CGPoint(x: 20, y: 0))
    triangle.addLine(to: CGPoint(x: 0, y: 20))
    let ring = CGMutablePath()
    ring.addEllipse(in: rect)
    // the hole goes the other way around
    ring.addEllipse(in: CGRect(x: 6, y: 6, width: 8, height: 8), transform: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 20, ty: 0))

    let overlap = CGMutablePath()
    overlap.addRect(rect)
    overlap.addRect(rect.offsetBy(dx: 10, dy: 0))

    var spreads: [(name: String, spread: (CGPath) -> CGPath)] = [("without union", { NavigationBarButtonItem.spreadWithoutUnion($0, by: 2) })]
    if #available(macOS 13.0, iOS 16.0, tvOS 16.0, visionOS 1.0, *) {
      spreads.append(("union", { NavigationBarButtonItem.spread($0, by: 2) }))
    }
    for (spreadName, spread) in spreads {
      for (name, path) in [("square", square), ("counterclockwise square", counterclockwiseSquare), ("rounded square", roundedSquare), ("triangle", triangle), ("ring", ring)] {
        // when: it's spread
        let spreadPath = spread(path)

        // then: it covers the shape and grows out by the spread along the top side, with the non-zero rule that a
        // shadow path uses
        let description = "\(spreadName), \(name)"
        expect(spreadPath.boundingBoxOfPath.minY, description).to(beApproximatelyEqual(to: -2, within: 1e-3))
        expect(spreadPath.contains(CGPoint(x: 3, y: 3), using: .winding), description) == true
        expect(spreadPath.contains(CGPoint(x: 10, y: -1.5), using: .winding), description) == true
        expect(spreadPath.contains(CGPoint(x: 10, y: -2.5), using: .winding), description) == false
      }

      // then: a hole shrinks by the spread
      let spreadRing = spread(ring)
      expect(spreadRing.contains(CGPoint(x: 10, y: 10), using: .winding), spreadName) == false
      expect(spreadRing.contains(CGPoint(x: 10, y: 7.5), using: .winding), spreadName) == true

      // then: where two squares that go the same way around overlap, next to the edge of one inside the other, it's
      // covered
      let spreadOverlap = spread(overlap)
      for x in [9, 11, 15] as [CGFloat] {
        expect(spreadOverlap.contains(CGPoint(x: x, y: 10), using: .winding), "\(spreadName), \(x)") == true
      }
    }

    // then: a union also covers a star drawn with one line that crosses itself, next to its crossings in the middle
    if #available(macOS 13.0, iOS 16.0, tvOS 16.0, visionOS 1.0, *) {
      let star = CGMutablePath()
      for index in 0 ..< 5 {
        let angle = -CGFloat.pi / 2 + CGFloat(index) * 4 * .pi / 5
        let point = CGPoint(x: 10 + 10 * cos(angle), y: 10 + 10 * sin(angle))
        if index == 0 {
          star.move(to: point)
        } else {
          star.addLine(to: point)
        }
      }
      star.closeSubpath()
      expect(NavigationBarButtonItem.spread(star, by: 2).contains(CGPoint(x: 10, y: 8), using: .winding)) == true
    }

    // then: no spread keeps the path
    expect(NavigationBarButtonItem.spread(square, by: 0)) == square
  }

  func test_node() {
    // given: a view that shows the button
    let item = NavigationBarButtonItem.title("Done", action: {})
    let view = ComposeView { self.makeNode(item) }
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
      (.title("+", accessibilityLabel: "Add", action: {}), "Add"),
      (.back("Home", action: {}), "Home"),
      (.custom(accessibilityLabel: "Help", content: { _ in SpacerNode() }, action: {}), "Help"),
      (.custom(content: { _ in SpacerNode() }, action: {}), nil),
    ]
    for (item, label) in items {
      // given: a view that shows the button
      let view = ComposeView { self.makeNode(item) }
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

  func test_node_selected() throws {
    // given: a view that shows a selected button
    var states: [ButtonState] = []
    let item = NavigationBarButtonItem.custom(
      isSelected: true,
      content: { state in
        _ = states.append(state)
        ColorNode(.red)
      },
      action: {}
    )
    let view = ComposeView { self.makeNode(item) }
    view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)

    // when: it renders
    view.refresh(animated: false)

    // then: it shows the selected state
    expect(states.last) == .selected
  }

  #if canImport(AppKit)
  func test_node_hover() throws {
    // given: a view that shows the button
    let item = NavigationBarButtonItem.title("Done", action: {})
    let view = ComposeView { self.makeNode(item) }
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
    let view = ComposeView { self.makeNode(item) }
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

  func test_node_holdsPressedLook() throws {
    for holdsPressedLook in [true, false] {
      // given: a view that shows a selected button, which holds its pressed look after a tap or not
      var tapCount = 0
      var states: [ButtonState] = []
      let item = NavigationBarButtonItem.custom(
        isSelected: true,
        holdsPressedLook: holdsPressedLook,
        content: { state in
          _ = states.append(state)
          ColorNode(.red)
        },
        action: { tapCount += 1 }
      )
      let view = ComposeView { self.makeNode(item) }
      view.frame = CGRect(x: 0, y: 0, width: 200, height: 50)
      view.refresh(animated: false)
      let button = try allSubviews(of: view).compactMap { $0 as? ButtonView }.first.unwrap()

      // when: tap it
      button.buttonTest.handlePress(with: .began)
      button.buttonTest.handlePress(with: .ended)

      // then: the action is called, and the button looks pressed for a moment if it holds the look
      expect(tapCount) == 1
      expect(states.last, "\(holdsPressedLook)") == (holdsPressedLook ? .pressed : .selected)

      // then: it looks selected again afterwards
      expect(states.last).toEventually(beEqual(to: .selected))
    }
  }

  func test_node_isEnabled() throws {
    // given: a view that shows a button that takes taps only when it's enabled
    var tapCount = 0
    var isEnabled = false
    let item = NavigationBarButtonItem.title("Done", action: { tapCount += 1 })
    let view = ComposeView { self.makeNode(item, isEnabled: { isEnabled }) }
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

  func test_node_keyEquivalents() throws {
    // given: a back button, a button with the right arrow key and a button without a key, in a window, whose actions
    // count taps
    var backCount = 0
    var nextCount = 0
    var plainCount = 0
    var isEnabled = true
    let back = NavigationBarButtonItem.back("Home", action: { backCount += 1 })
    let next = NavigationBarButtonItem.title("Next", keyEquivalents: [.rightArrow], action: { nextCount += 1 })
    let plain = NavigationBarButtonItem.title("Done", action: { plainCount += 1 })
    let view = ComposeView {
      HStack {
        self.makeNode(back, isEnabled: { isEnabled })
        self.makeNode(next, isEnabled: { isEnabled })
        self.makeNode(plain, isEnabled: { isEnabled })
      }
    }
    view.frame = CGRect(x: 0, y: 0, width: 300, height: 50)
    let window = RouterTestWindow(view: view)
    defer { window.close() }
    view.refresh(animated: false)
    let nsWindow = try view.window.unwrap()
    let rightArrow = NSEvent.arrowKey(kVK_RightArrow, character: NSRightArrowFunctionKey, in: nsWindow)

    // when: press the left and the right arrow keys
    let isLeftHandled = nsWindow.performKeyEquivalent(with: .arrowKey(in: nsWindow))
    let isRightHandled = nsWindow.performKeyEquivalent(with: rightArrow)

    // then: each key taps the button that has it, after its pressed state shows
    expect(isLeftHandled) == true
    expect(isRightHandled) == true
    expect(backCount) == 0
    expect(backCount).toEventually(beEqual(to: 1))
    expect(nextCount).toEventually(beEqual(to: 1))
    expect(plainCount) == 0

    // when: a held key repeats, or another key is pressed
    let isRepeatHandled = nsWindow.performKeyEquivalent(with: .arrowKey(kVK_RightArrow, character: NSRightArrowFunctionKey, isARepeat: true, in: nsWindow))
    let isOtherHandled = nsWindow.performKeyEquivalent(with: .arrowKey(kVK_DownArrow, character: NSDownArrowFunctionKey, in: nsWindow))

    // then: no button takes it
    expect(isRepeatHandled) == false
    expect(isOtherHandled) == false

    // when: press a key while the buttons are disabled
    isEnabled = false
    let isHandledWhileDisabled = nsWindow.performKeyEquivalent(with: rightArrow)

    // then: the button doesn't take it
    expect(isHandledWhileDisabled) == false
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(nextCount) == 1
  }
  #endif

  // MARK: - Helpers

  /// Makes the node of a button.
  ///
  /// - Parameters:
  ///   - item: The button.
  ///   - isEnabled: Returns whether the button takes taps and keys now.
  /// - Returns: The node.
  private func makeNode(_ item: NavigationBarButtonItem, isEnabled: @escaping () -> Bool = { true }) -> some ComposeNode {
    item.makeNode(scale: .mainScreen, isEnabled: isEnabled)
  }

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
