//
//  ToolbarTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/12/26.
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

#if os(iOS)

import UIKit

@testable import ComposeUI

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class ToolbarTests: XCTestCase {

  func test_defaultHeight() {
    // then: a toolbar is as high as a navigation bar
    expect(Toolbar.defaultHeight) == Sizing.iOS.navigationBarHeight
  }

  func test_buttons() throws {
    // given: a toolbar with a button at each end
    let toolbar = Toolbar(items: [button(40), .flexibleSpace, button(50)])
    toolbar.frame = CGRect(x: 0, y: 0, width: 320, height: Toolbar.defaultHeight)

    // when: it lays out
    let frames = buttonFrames(in: toolbar)

    // then: the buttons are at the ends, in the vertical center
    let edgeInset = Sizing.iOS.navigationBarButtonEdgeInsets
    let buttonHeight = Sizing.iOS.navigationBarButtonHeight
    let y = (Toolbar.defaultHeight - buttonHeight) / 2
    expect(frames) == [
      CGRect(x: edgeInset, y: y, width: 40, height: buttonHeight),
      CGRect(x: 320 - edgeInset - 50, y: y, width: 50, height: buttonHeight),
    ]
  }

  func test_noItems() {
    // given: a toolbar without items
    let toolbar = makeToolbar([])

    // then: it shows no buttons
    expect(self.buttonXs(in: toolbar)) == []
  }

  func test_buttonsNextToEachOther() {
    // given: buttons next to each other
    let toolbar = makeToolbar([button(40), button(50), button(30)])

    // then: they start after the edge inset, with a gap between them
    let edgeInset = Constants.edgeInset
    let second: CGFloat = edgeInset + 40 + edgeInset
    let third: CGFloat = second + 50 + edgeInset
    expect(self.buttonXs(in: toolbar)) == [edgeInset, second, third]
  }

  func test_flexibleSpaces() {
    // given: a button between two flexible spaces
    let toolbar = makeToolbar([.flexibleSpace, button(40), .flexibleSpace])

    // then: the spaces are as wide, so the button is in the center
    expect(self.buttonXs(in: toolbar)) == [(320 - 40) / 2]
  }

  func test_flexibleSpaces_shares() throws {
    // given: two flexible spaces next to each other before a button, and one after it
    let toolbar = makeToolbar([.flexibleSpace, .flexibleSpace, button(40), .flexibleSpace])

    // then: the button starts after two of the three equal shares of the width that is left, at a whole pixel
    let x = try buttonXs(in: toolbar).first.unwrap()
    let share: CGFloat = (320 - Constants.edgeInset * 2 - 40) / 3
    let pixel = toolbar.displayScale.pixel
    expect((x / pixel).rounded()) == x / pixel
    expect(x) >= Constants.edgeInset + share * 2 - pixel
    expect(x) <= Constants.edgeInset + share * 2 + pixel
  }

  func test_fixedSpace() {
    // given: fixed spaces before a button and between two buttons
    let toolbar = makeToolbar([.fixedSpace(10), button(40), .fixedSpace(20), button(50)])

    // then: each space takes the place of the gap
    let first: CGFloat = Constants.edgeInset + 10
    let second: CGFloat = first + 40 + 20
    expect(self.buttonXs(in: toolbar)) == [first, second]
  }

  func test_fixedSpace_flexibleSpace() {
    // given: a fixed space after a flexible space at the end
    let toolbar = makeToolbar([button(40), .flexibleSpace, button(50), .fixedSpace(20)])

    // then: the flexible space leaves the fixed space at the end
    let last: CGFloat = 320 - Constants.edgeInset - 20 - 50
    expect(self.buttonXs(in: toolbar)) == [Constants.edgeInset, last]
  }

  func test_flexibleSpace_noWidthLeft() {
    // given: buttons that need more than the width, with a flexible space between them
    let toolbar = makeToolbar([button(200), .flexibleSpace, button(200)])

    // then: the space has no width
    let second: CGFloat = Constants.edgeInset + 200
    expect(self.buttonXs(in: toolbar)) == [Constants.edgeInset, second]
  }

  func test_resize() {
    // given: a toolbar as wide as a phone in portrait, with a button at each end and one between two flexible spaces
    let toolbar = makeToolbar([button(40), .flexibleSpace, button(30), .flexibleSpace, button(50)], width: 402)
    let portraitXs: [CGFloat] = [Constants.edgeInset, middleX(width: 402), 402 - Constants.edgeInset - 50]
    expect(self.buttonXs(in: toolbar)) == portraitXs

    // when: it gets as wide as the phone in landscape
    toolbar.frame.size.width = 874

    // then: the buttons move to the new ends, and the spaces get wider
    let landscapeXs: [CGFloat] = [Constants.edgeInset, middleX(width: 874), 874 - Constants.edgeInset - 50]
    expect(self.buttonXs(in: toolbar)) == landscapeXs

    // when: it gets as narrow as before
    toolbar.frame.size.width = 402

    // then: the buttons move back
    expect(self.buttonXs(in: toolbar)) == portraitXs
  }

  func test_boundsOrigin() throws {
    // given: a toolbar with a button
    let toolbar = makeToolbar([button(40)])
    expect(self.buttonXs(in: toolbar)) == [Constants.edgeInset]

    // when: its bounds origin moves
    toolbar.bounds.origin = CGPoint(x: 10, y: 20)

    // then: the background covers the bounds, and the button moves with them
    let buttonY: CGFloat = 20 + (Toolbar.defaultHeight - Sizing.iOS.navigationBarButtonHeight) / 2
    expect(self.buttonFrames(in: toolbar).map(\.origin)) == [CGPoint(x: 10 + Constants.edgeInset, y: buttonY)]
    let background = try toolbar.subviews.first.unwrap()
    expect(background.frame) == toolbar.bounds
  }

  func test_items_change() {
    // given: a toolbar with one button
    let toolbar = Toolbar(items: [button(40)])
    toolbar.frame = CGRect(x: 0, y: 0, width: 320, height: Toolbar.defaultHeight)
    expect(self.buttonFrames(in: toolbar).count) == 1

    // when: its items change
    toolbar.items = [.flexibleSpace, button(40), button(40)]

    // then: it shows the new buttons at its next refresh
    let first: CGFloat = 320 - Constants.edgeInset - 40 * 2 - Constants.edgeInset
    let second: CGFloat = 320 - Constants.edgeInset - 40
    expect(self.buttonXs(in: toolbar)).toEventually(beEqual(to: [first, second]))
  }

  func test_safeArea() throws {
    // given: a toolbar along the bottom of a screen with a safe area at the bottom and the sides
    let viewController = UIViewController()
    viewController.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 10, bottom: 34, right: 20)
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    window.rootViewController = viewController
    window.isHidden = false
    defer { window.isHidden = true }
    let insets = viewController.view.safeAreaInsets
    let height = Toolbar.defaultHeight + insets.bottom
    let toolbar = Toolbar(items: [.flexibleSpace, button(40)])
    toolbar.frame = CGRect(x: 0, y: 480 - height, width: 320, height: height)
    viewController.view.addSubview(toolbar)

    // when: it lays out
    let frames = buttonFrames(in: toolbar)

    // then: the button is above the bottom safe area and inside the side ones
    let buttonHeight = Sizing.iOS.navigationBarButtonHeight
    expect(frames) == [
      CGRect(
        x: 320 - insets.right - Sizing.iOS.navigationBarButtonEdgeInsets - 40,
        y: (Toolbar.defaultHeight - buttonHeight) / 2,
        width: 40,
        height: buttonHeight
      ),
    ]

    // then: the gradient covers the bar above the safe area, and the background goes down to the bottom edge
    let gradient = try allLayers(of: toolbar).first { $0 is CAGradientLayer && $0.bounds.width == 320 }.unwrap()
    expect(frame(of: gradient, in: toolbar)) == CGRect(x: 0, y: 0, width: 320, height: Toolbar.defaultHeight)
    let fill = try allLayers(of: toolbar).first { frame(of: $0, in: toolbar).minY == Toolbar.defaultHeight }.unwrap()
    expect(frame(of: fill, in: toolbar)) == CGRect(x: 0, y: Toolbar.defaultHeight, width: 320, height: insets.bottom)
  }

  func test_line() throws {
    // given: a toolbar
    let toolbar = Toolbar()
    toolbar.frame = CGRect(x: 0, y: 0, width: 320, height: Toolbar.defaultHeight)
    toolbar.layoutIfNeeded()
    toolbar.subviews.forEach { $0.layoutIfNeeded() }

    // then: its line is along the top edge, and its shadow falls up
    let halfPoint = toolbar.displayScale.halfPoint
    let lines = allLayers(of: toolbar).filter { frame(of: $0, in: toolbar).height == halfPoint }
    expect(lines.map { frame(of: $0, in: toolbar) }) == [CGRect(x: 0, y: 0, width: 320, height: halfPoint)]
    let shadow = try allLayers(of: toolbar).first { $0 is DropShadowLayer }.unwrap()
    expect(shadow.shadowOffset.height) < 0
  }

  // MARK: - Helpers

  private enum Constants {

    static let edgeInset: CGFloat = Sizing.iOS.navigationBarButtonEdgeInsets
  }

  /// Makes a toolbar with items.
  ///
  /// - Parameters:
  ///   - items: The items.
  ///   - width: The toolbar's width.
  /// - Returns: The toolbar.
  private func makeToolbar(_ items: [Toolbar.Item], width: CGFloat = 320) -> Toolbar {
    let toolbar = Toolbar(items: items)
    toolbar.frame = CGRect(x: 0, y: 0, width: width, height: Toolbar.defaultHeight)
    return toolbar
  }

  /// Returns where the middle button of `test_resize()` starts, after the first button and one of the two equal spaces.
  ///
  /// - Parameter width: The toolbar's width.
  /// - Returns: The left edge.
  private func middleX(width: CGFloat) -> CGFloat {
    let spaceWidth: CGFloat = (width - Constants.edgeInset * 2 - 40 - 30 - 50) / 2
    return Constants.edgeInset + 40 + spaceWidth
  }

  /// Lays out a toolbar and returns where its buttons start.
  ///
  /// - Parameter toolbar: The toolbar.
  /// - Returns: The left edges of the buttons in the toolbar, from left to right.
  private func buttonXs(in toolbar: Toolbar) -> [CGFloat] {
    buttonFrames(in: toolbar).map(\.minX)
  }

  /// Makes a button item with custom content.
  ///
  /// - Parameter width: The button's width.
  /// - Returns: The item.
  private func button(_ width: CGFloat) -> Toolbar.Item {
    .button(.custom(width: width, content: { _ in SpacerNode() }, action: {}))
  }

  /// Lays out a toolbar and returns where it shows its buttons.
  ///
  /// - Parameter toolbar: The toolbar.
  /// - Returns: The buttons' frames in the toolbar, from left to right.
  private func buttonFrames(in toolbar: Toolbar) -> [CGRect] {
    // a layout, not a refresh, so that a resize lays out the content that the toolbar has, as a rotation does
    toolbar.layoutIfNeeded()
    toolbar.subviews.forEach { $0.layoutIfNeeded() }
    return allSubviews(of: toolbar)
      .compactMap { $0 as? ButtonView }
      .map { $0.convert($0.bounds, to: toolbar) }
      .sorted { $0.minX < $1.minX }
  }

  /// The frame of a layer in a view.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - view: The view.
  /// - Returns: The frame.
  private func frame(of layer: CALayer, in view: View) -> CGRect {
    layer.superlayer.map { $0.convert(layer.frame, to: view.layer) } ?? layer.frame
  }

  /// The layers of a view and its subviews.
  ///
  /// - Parameter view: The view.
  /// - Returns: The layers.
  private func allLayers(of view: View) -> [CALayer] {
    /// The layers in a layer.
    ///
    /// - Parameter layer: The layer.
    /// - Returns: The layer itself and all layers below it.
    func layers(in layer: CALayer) -> [CALayer] {
      [layer] + (layer.sublayers ?? []).flatMap { layers(in: $0) }
    }
    return layers(in: view.layer)
  }

  /// The subviews of a view, at all levels.
  ///
  /// - Parameter view: The view.
  /// - Returns: The subviews, without the view itself.
  private func allSubviews(of view: View) -> [View] {
    view.subviews + view.subviews.flatMap { allSubviews(of: $0) }
  }
}

#endif
