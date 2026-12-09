//
//  NavigationBarTests.swift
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

import ComposeUI
@testable import ChouTi

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class NavigationBarTests: XCTestCase {

  func test_defaults() {
    // then: the height follows the platform
    expect(NavigationBar.defaultHeight) == Sizing.navigationBarHeight
  }

  func test_show() throws {
    // given: a bar
    let (bar, window) = makeBar()
    defer { window.close() }

    // when: show content
    bar.show(NavigationBarContent(title: "Home", trailingItems: [.title("Edit", action: {})]), of: BaseView(), backTitle: nil, transition: .none)

    // then: it has one view with the content
    let itemsView = try itemsViews(in: bar).first.unwrap()
    expect(itemsViews(in: bar).count) == 1
    expect(itemsView.frame) == bar.bounds

    // when: show other content without a transition
    bar.show(NavigationBarContent(title: "Settings", hasShadow: false), of: BaseView(), backTitle: "Home", transition: .none)

    // then: only the new one is left
    expect(itemsViews(in: bar).count) == 1
    expect(itemsViews(in: bar).first) !== itemsView
  }

  func test_show_animated() throws {
    for transition in [NavigationBar.Transition.push, .pop] {
      // given: a bar in a window that shows content
      let (bar, window) = makeBar()
      defer { window.close() }
      bar.show(NavigationBarContent(title: "Home"), of: BaseView(), backTitle: nil, transition: .none)
      let oldItemsView = try itemsViews(in: bar).first.unwrap()

      // when: show other content with a transition
      bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: transition)

      // then: both are there, the old one is on top and doesn't take taps
      expect(itemsViews(in: bar).map { $0 === oldItemsView }) == [false, true]
      #if canImport(AppKit)
      expect(oldItemsView.hitTest(CGPoint(x: bar.bounds.midX, y: bar.bounds.midY))) == nil
      #endif
      #if canImport(UIKit)
      expect(oldItemsView.isUserInteractionEnabled) == false
      #endif

      // then: the old one leaves once its animations end
      expect(self.itemsViews(in: bar).count).toEventually(beEqual(to: 1))
    }
  }

  #if canImport(AppKit)
  func test_show_animated_clickGoesToNewItems() throws {
    // given: a bar in a window that shows a page with a button
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Home", trailingItems: [.title("Push", action: {})]), of: BaseView(), backTitle: nil, transition: .none)
    let oldItemsView = try itemsViews(in: bar).first.unwrap()

    // when: push a page with a button in the same place
    bar.show(NavigationBarContent(title: "Settings", trailingItems: [.title("Push", action: {})]), of: BaseView(), backTitle: "Home", transition: .push)
    let newItemsView = try itemsViews(in: bar).first.unwrap()

    // then: a click on the old button while it goes away goes to the new button, not to both
    func views(of view: View) -> [View] {
      [view] + view.subviews.flatMap { views(of: $0) }
    }
    let oldButton = try views(of: oldItemsView).compactMap { $0 as? ButtonView }.first.unwrap()
    let newButton = try views(of: newItemsView).compactMap { $0 as? ButtonView }.last.unwrap() // after the back button
    let point = oldButton.convert(CGPoint(x: oldButton.bounds.midX, y: oldButton.bounds.midY), to: bar.superview)
    let hitView = try bar.hitTest(point).unwrap()
    expect(hitView.isDescendant(of: newButton)) == true
  }
  #endif

  func test_show_notAnimated_duringTransition() {
    // given: a bar that animates from one content to another
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Home"), of: BaseView(), backTitle: nil, transition: .none)
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .push)
    expect(itemsViews(in: bar).count) == 2

    // when: show other content without a transition
    bar.show(NavigationBarContent(title: "Sounds"), of: BaseView(), backTitle: "Settings", transition: .none)

    // then: only the new one is left
    expect(itemsViews(in: bar).count) == 1
  }

  func test_show_animated_notInWindow() {
    // given: a bar that isn't in a window
    let bar = NavigationBar()
    bar.frame = CGRect(x: 0, y: 0, width: 320, height: 50)
    bar.show(NavigationBarContent(title: "Home"), of: BaseView(), backTitle: nil, transition: .none)

    // when: show other content with a transition
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .push)

    // then: only the new one is left
    expect(itemsViews(in: bar).count) == 1
  }

  func test_update() throws {
    // given: a bar that shows a pushed page
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Settings", trailingItems: [.title("Done", action: {})]), of: BaseView(), backTitle: "Home", transition: .none)
    let itemsView = try itemsViews(in: bar).first.unwrap()
    let (leading, trailing, title) = (itemsView.subviews[0], itemsView.subviews[1], itemsView.subviews[2])
    let titleWidth = title.frame.width

    // when: update the content, and the bar lays out
    let content = NavigationBarContent(title: "More settings", leadingItems: [.title("A", action: {})], trailingItems: [.title("B", action: {})], hasShadow: false)
    bar.update(content)
    bar.layoutIfNeeded()

    // then: the same view shows it
    expect(itemsViews(in: bar).map { $0 === itemsView }) == [true]
    expect(title.frame.width > titleWidth) == true
    expect(leading.frame.size) == content.leadingItems[0].size(at: leading.displayScale)
    expect(trailing.frame.size) == content.trailingItems[0].size(at: trailing.displayScale)

    // when: update it again, and the bar lays out
    bar.update(NavigationBarContent(title: "Settings"))
    bar.layoutIfNeeded()

    // then: the back button is there again
    expect(title.frame.width) == titleWidth
    expect(leading.frame.size) == NavigationBarButtonItem.back("Home", action: {}).size(at: leading.displayScale)
    expect(trailing.isHidden) == true
  }

  func test_update_atLayout() throws {
    // given: a bar that shows a pushed page
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .none)
    let itemsView = try itemsViews(in: bar).first.unwrap()
    let (leading, trailing) = (itemsView.subviews[0], itemsView.subviews[1])
    let backSize = leading.frame.size

    // when: update the content and the back title many times
    bar.update(NavigationBarContent(title: "Settings", trailingItems: [.title("A", action: {})]))
    bar.update(backTitle: "Inbox")
    let content = NavigationBarContent(title: "Settings", trailingItems: [.title("Done", action: {})])
    bar.update(content)
    bar.update(backTitle: "Home page")

    // then: the bar shows nothing of it yet
    expect(trailing.isHidden) == true
    expect(leading.frame.size) == backSize

    // when: the bar lays out
    bar.layoutIfNeeded()

    // then: it shows the last content and back title
    expect(trailing.isHidden) == false
    expect(trailing.frame.size) == content.trailingItems[0].size(at: trailing.displayScale)
    expect(leading.frame.size) == NavigationBarButtonItem.back("Home page", action: {}).size(at: leading.displayScale)
  }

  func test_update_contentAndBackTitle_layOutOnce() {
    // given: a bar that shows a pushed page with a title view, which counts its layouts
    let (bar, window) = makeBar()
    defer { window.close() }
    var widthCount = 0
    let titleView = NavigationBarTitleView(
      width: { widths in
        widthCount += 1
        return widths.preferred
      },
      content: { Spacer() }
    )
    bar.show(NavigationBarContent(titleView: titleView), of: BaseView(), backTitle: "Home", transition: .none)
    bar.layoutIfNeeded()
    widthCount = 0

    // when: the content and the back title change, and the bar lays out
    bar.update(NavigationBarContent(titleView: titleView, trailingItems: [.title("Done", action: {})]))
    bar.update(backTitle: "Library")
    bar.layoutIfNeeded()

    // then: the items lay out once
    expect(widthCount) == 1
  }

  func test_update_resize() throws {
    // given: a bar that shows a pushed page
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .none)
    bar.layoutIfNeeded()
    let itemsView = try itemsViews(in: bar).first.unwrap()

    // when: the content changes, and the bar gets wider before it lays out
    bar.update(NavigationBarContent(title: "Settings", trailingItems: [.title("Done", action: {})]))
    bar.frame.size.width = 400
    bar.layoutIfNeeded()

    // then: the button on the right side is at the new right edge
    let trailing = itemsView.subviews[1]
    expect(itemsView.frame.width) == 400
    expect(trailing.frame.maxX > 360) == true
  }

  func test_update_thenShow() throws {
    // given: a bar that shows a page, whose content changes before the bar lays out
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Home"), of: BaseView(), backTitle: nil, transition: .none)
    bar.update(NavigationBarContent(title: "Home", trailingItems: [.title("Edit", action: {})]))

    // when: show another page, and the bar lays out
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .none)
    bar.layoutIfNeeded()

    // then: the new page's items don't get the old page's content
    let itemsView = try itemsViews(in: bar).first.unwrap()
    expect(itemsViews(in: bar).count) == 1
    expect(itemsView.subviews[1].isHidden) == true
  }

  #if !os(visionOS)
  func test_line_displayScale() throws {
    guard #available(iOS 17.0, tvOS 17.0, *) else {
      throw XCTSkip("needs trait overrides")
    }
    // given: a bar in a window
    let bar = NavigationBar()
    bar.frame = CGRect(x: 0, y: 0, width: 320, height: 60)
    let window = DisplayScaleTestWindow(view: bar)
    defer { window.close() }
    let background = try bar.subviews.compactMap { $0 as? ComposeView }.first.unwrap()

    for scale in [1, 3, 2] as [CGFloat] {
      // when: the window is on a display with a scale
      window.displayScale = scale

      // then: the line along the bottom edge updates, is inside the bar, and is in whole pixels of that display
      expect(try self.bottomLine(of: background)?.frame.height).toEventually(beApproximatelyEqual(to: DisplayScale(scale).halfPoint, within: 1e-6))
      expect(try self.bottomLine(of: background).unwrap().frame.maxY).to(beApproximatelyEqual(to: 60, within: 1e-6))
    }
  }
  #endif

  func test_shadow() throws {
    // given: a bar that shows content with a shadow
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Home"), of: BaseView(), backTitle: nil, transition: .none)
    let layerCount = try backgroundLayerCount(of: bar)

    // when: show content without a shadow
    bar.show(NavigationBarContent(title: "Settings", hasShadow: false), of: BaseView(), backTitle: "Home", transition: .none)

    // then: the shadow is gone
    expect(try backgroundLayerCount(of: bar)) == layerCount - 1

    // when: update it to content with a shadow, and the bar lays out
    bar.update(NavigationBarContent(title: "Settings"))
    bar.layoutIfNeeded()

    // then: the shadow is back
    expect(try backgroundLayerCount(of: bar)) == layerCount

    // when: update it to content without a shadow, and the bar lays out
    bar.update(NavigationBarContent(title: "Settings", hasShadow: false))
    bar.layoutIfNeeded()

    // then: the shadow is gone
    expect(try backgroundLayerCount(of: bar)) == layerCount - 1
  }

  func test_update_duringTransition() throws {
    // given: a bar that animates to its content
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Home"), of: BaseView(), backTitle: nil, transition: .none)
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .push)
    let itemsView = try itemsViews(in: bar).first.unwrap()

    // when: update the content, and the bar lays out
    bar.update(NavigationBarContent(title: "Settings", trailingItems: [.title("Done", action: {})]))
    bar.layoutIfNeeded()

    // then: the same view shows it, and its animations go on
    expect(itemsViews(in: bar).first) === itemsView
    expect(itemsView.subviews[1].isHidden) == false
    for part in [itemsView.subviews[1], itemsView.subviews[2]] {
      let slide = try (part.unsafeLayer.animation(forKey: "position") as? CASpringAnimation).unwrap()
      expect(try (slide.fromValue as? CGPoint).unwrap().x > 0) == true
      expect((part.unsafeLayer.animation(forKey: "opacity") as? CAKeyframeAnimation)?.values as? [Float]) == [0, 0, 1]
    }
  }

  #if canImport(AppKit)
  func test_back() throws {
    // given: a bar that shows a pushed page
    let (bar, window) = makeBar()
    defer { window.close() }
    var backCount = 0
    bar.onBack = { backCount += 1 }
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .none)

    // when: press the back button
    func views(of view: View) -> [View] {
      [view] + view.subviews.flatMap { views(of: $0) }
    }
    let button = try views(of: bar).compactMap { $0 as? ButtonView }.first.unwrap()
    _ = button.accessibilityPerformPress()

    // then: the block is called
    expect(backCount) == 1
  }

  func test_keys_keyboardFocus() throws {
    // given: a bar that shows a pushed page with a button that the right arrow key and Command-R tap, beside a text
    // field, in a window
    let (bar, window) = makeBar()
    defer { window.close() }
    var backCount = 0
    var nextCount = 0
    bar.onBack = { backCount += 1 }
    let next = NavigationBarButtonItem.title("Next", keyEquivalents: [.rightArrow, KeyEquivalent("r", .command)], action: { nextCount += 1 })
    bar.show(NavigationBarContent(title: "Settings", trailingItems: [next]), of: BaseView(), backTitle: "Home", transition: .none)
    let container = try bar.superview.unwrap()
    let field = NSTextField(frame: CGRect(x: 0, y: 100, width: 200, height: 24))
    container.addSubview(field)
    let nsWindow = try bar.window.unwrap()
    let rightArrow = NSEvent.arrowKey(kVK_RightArrow, character: NSRightArrowFunctionKey, in: nsWindow)
    let commandR = NSEvent.characterKey("r", keyCode: kVK_ANSI_R, modifierFlags: .command, in: nsWindow)

    // when: press the arrow keys while the window has the focus, or a view around the bar
    // then: the buttons take them as shortcuts
    for focusedResponder in [nsWindow, container] as [NSResponder] {
      nsWindow.makeFirstResponder(focusedResponder)
      expect(nsWindow.performKeyEquivalent(with: .arrowKey(in: nsWindow))) == true
      expect(nsWindow.performKeyEquivalent(with: rightArrow)) == true
    }
    expect(backCount).toEventually(beEqual(to: 2))
    expect(nextCount).toEventually(beEqual(to: 2))

    // when: press them while the text field has the focus
    nsWindow.makeFirstResponder(field)

    // then: the buttons leave them to the text field
    expect(nsWindow.performKeyEquivalent(with: .arrowKey(in: nsWindow))) == false
    expect(nsWindow.performKeyEquivalent(with: rightArrow)) == false

    // when: press Command-R while the text field has the focus
    // then: the button takes it, since the text field doesn't type it
    expect(nsWindow.performKeyEquivalent(with: commandR)) == true
    expect(nextCount).toEventually(beEqual(to: 3))

    // when: the keys come up to the navigation view instead
    // then: they press the buttons
    expect(bar.pressButton(with: .arrowKey(in: nsWindow))) == true
    expect(bar.pressButton(with: rightArrow)) == true
    expect(backCount).toEventually(beEqual(to: 3))
    expect(nextCount).toEventually(beEqual(to: 4))

    // then: other keys go through as before
    expect(nsWindow.performKeyEquivalent(with: .arrowKey(kVK_DownArrow, character: NSDownArrowFunctionKey, in: nsWindow))) == false
    expect(bar.pressButton(with: .arrowKey(kVK_DownArrow, character: NSDownArrowFunctionKey, in: nsWindow))) == false
  }

  func test_keys_repeat() throws {
    // given: a bar that shows a pushed page with a button that Command-R taps and that shows the next page without
    // it, beside a focused text field, in a window
    let (bar, window) = makeBar()
    defer { window.close() }
    var backCount = 0
    var nextCount = 0
    bar.onBack = { backCount += 1 }
    let next = NavigationBarButtonItem.title("Next", keyEquivalents: [KeyEquivalent("r", .command)], action: {
      nextCount += 1
      bar.show(NavigationBarContent(title: "Next"), of: BaseView(), backTitle: "Settings", transition: .none)
    })
    bar.show(NavigationBarContent(title: "Settings", trailingItems: [next]), of: BaseView(), backTitle: "Home", transition: .none)
    let container = try bar.superview.unwrap()
    let field = NSTextField(frame: CGRect(x: 0, y: 100, width: 200, height: 24))
    container.addSubview(field)
    let nsWindow = try bar.window.unwrap()
    nsWindow.makeFirstResponder(field)
    let commandRRepeat = NSEvent.characterKey("r", keyCode: kVK_ANSI_R, modifierFlags: .command, isARepeat: true, in: nsWindow)

    // when: hold Command-R
    let isPressHandled = nsWindow.performKeyEquivalent(with: .characterKey("r", keyCode: kVK_ANSI_R, modifierFlags: .command, in: nsWindow))
    expect(nextCount).toEventually(beEqual(to: 1))

    // then: the bar takes the press, and the repeats once the button is gone, so they don't go on to a menu
    expect(isPressHandled) == true
    expect(nsWindow.performKeyEquivalent(with: commandRRepeat)) == true

    // when: another key repeats, or the same key with other modifier keys
    // then: the bar leaves it
    expect(nsWindow.performKeyEquivalent(with: .characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: .command, isARepeat: true, in: nsWindow))) == false
    let commandShiftRRepeat = NSEvent.characterKey("R", keyCode: kVK_ANSI_R, modifierFlags: [.command, .shift], isARepeat: true, in: nsWindow)
    expect(nsWindow.performKeyEquivalent(with: commandShiftRRepeat)) == false
    expect(bar.pressButton(with: .arrowKey(isARepeat: true, in: nsWindow))) == false

    // when: hold the left arrow key, which comes up to the navigation view
    expect(bar.pressButton(with: .arrowKey(in: nsWindow))) == true

    // then: the bar takes its repeats, also before the text field that has the focus, and no longer Command-R's
    expect(nsWindow.performKeyEquivalent(with: .arrowKey(isARepeat: true, in: nsWindow))) == true
    expect(bar.pressButton(with: .arrowKey(isARepeat: true, in: nsWindow))) == true
    expect(nsWindow.performKeyEquivalent(with: commandRRepeat)) == false

    // when: press a key that no button has, and hold it
    // then: the bar leaves its repeats too
    expect(bar.pressButton(with: .arrowKey(kVK_DownArrow, character: NSDownArrowFunctionKey, in: nsWindow))) == false
    expect(bar.pressButton(with: .arrowKey(isARepeat: true, in: nsWindow))) == false

    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(nextCount) == 1
    expect(backCount) == 1
  }

  func test_keys_repeat_focusedViewTakesPress() throws {
    // given: a bar that shows a pushed page, in a window, that took the left arrow key while nothing had the focus
    let (bar, window) = makeBar()
    defer { window.close() }
    var backCount = 0
    bar.onBack = { backCount += 1 }
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .none)
    let nsWindow = try bar.window.unwrap()
    nsWindow.makeFirstResponder(nil)
    expect(nsWindow.performKeyEquivalent(with: .arrowKey(in: nsWindow))) == true
    expect(backCount).toEventually(beEqual(to: 1))

    // when: hold the key later while a text field has the focus
    let container = try bar.superview.unwrap()
    let field = NSTextField(frame: CGRect(x: 0, y: 100, width: 200, height: 24))
    container.addSubview(field)
    nsWindow.makeFirstResponder(field)

    // then: the bar leaves the press and its repeats to the text field
    expect(nsWindow.performKeyEquivalent(with: .arrowKey(in: nsWindow))) == false
    expect(nsWindow.performKeyEquivalent(with: .arrowKey(isARepeat: true, in: nsWindow))) == false
  }

  func test_keys_leaving() throws {
    // given: a bar that shows a pushed page with a button that Command-R taps, in a window
    let (bar, window) = makeBar()
    defer { window.close() }
    var backCount = 0
    var nextCount = 0
    bar.onBack = { backCount += 1 }
    let next = NavigationBarButtonItem.title("Next", keyEquivalents: [KeyEquivalent("r", .command)], action: { nextCount += 1 })
    bar.show(NavigationBarContent(title: "Settings", trailingItems: [next]), of: BaseView(), backTitle: "Home", transition: .none)
    let nsWindow = try bar.window.unwrap()
    expect(nsWindow.performKeyEquivalent(with: .characterKey("r", keyCode: kVK_ANSI_R, modifierFlags: .command, in: nsWindow))) == true
    expect(nextCount).toEventually(beEqual(to: 1))
    bar.isLeaving = { true }

    // then: it still takes the repeats of the key held before it went away
    let commandRRepeat = NSEvent.characterKey("r", keyCode: kVK_ANSI_R, modifierFlags: .command, isARepeat: true, in: nsWindow)
    expect(nsWindow.performKeyEquivalent(with: commandRRepeat)) == true

    // when: press the buttons' keys
    // then: the bar takes none of them
    expect(nsWindow.performKeyEquivalent(with: .characterKey("r", keyCode: kVK_ANSI_R, modifierFlags: .command, in: nsWindow))) == false
    expect(nsWindow.performKeyEquivalent(with: .arrowKey(in: nsWindow))) == false
    expect(bar.pressButton(with: .arrowKey(in: nsWindow))) == false
    expect(bar.pressButton(with: .arrowKey(isARepeat: true, in: nsWindow))) == false
    expect(nsWindow.performKeyEquivalent(with: commandRRepeat)) == false

    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    expect(nextCount) == 1
    expect(backCount) == 0
  }

  func test_keys_notInWindow() {
    // given: a bar that shows a back button, and isn't in a window
    let bar = NavigationBar()
    bar.frame = CGRect(x: 0, y: 0, width: 320, height: NavigationBar.defaultHeight)
    bar.show(NavigationBarContent(title: "Settings"), of: BaseView(), backTitle: "Home", transition: .none)
    bar.layoutIfNeeded()
    expect(bar.pressButton(with: .arrowKey(in: nil))) == true

    // then: it takes no back key as a key equivalent
    expect(bar.performKeyEquivalent(with: .arrowKey(in: nil))) == false
  }
  #endif

  func test_layout() throws {
    // given: a bar that shows content
    let (bar, window) = makeBar()
    defer { window.close() }
    bar.show(NavigationBarContent(title: "Home"), of: BaseView(), backTitle: nil, transition: .none)

    // when: its size changes
    bar.frame = CGRect(x: 0, y: 0, width: 200, height: 60)
    bar.layoutIfNeeded()

    // then: everything fills it
    expect(try itemsViews(in: bar).first.unwrap().frame) == bar.bounds
    expect(bar.subviews.first?.frame) == bar.bounds
  }

  // MARK: - Helpers

  private func makeBar() -> (bar: NavigationBar, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    let bar = NavigationBar()
    bar.frame = CGRect(x: 0, y: 0, width: 320, height: NavigationBar.defaultHeight)
    container.addSubview(bar)
    return (bar, window)
  }

  private func itemsViews(in bar: NavigationBar) -> [NavigationBarItemsView] {
    bar.subviews.compactMap { $0 as? NavigationBarItemsView }
  }

  #if !os(visionOS)
  /// The line along the bottom edge of a bar's background.
  ///
  /// - Parameter background: The background.
  /// - Returns: The line's layer.
  private func bottomLine(of background: ComposeView) -> CALayer? {
    func layers(in layer: CALayer) -> [CALayer] {
      [layer] + (layer.sublayers ?? []).flatMap { layers(in: $0) }
    }
    CATransaction.flush() // AppKit puts the views' layers in place
    return layers(in: background.unsafeLayer).first { $0.bounds.width == background.bounds.width && (0.1 ... 2).contains($0.bounds.height) }
  }
  #endif

  /// The number of the layers in a bar's background.
  ///
  /// - Parameter bar: The bar.
  /// - Returns: The number.
  private func backgroundLayerCount(of bar: NavigationBar) throws -> Int {
    func count(_ layer: CALayer) -> Int {
      (layer.sublayers ?? []).reduce(1) { $0 + count($1) }
    }
    let background = try (bar.subviews.first as? ComposeView).unwrap()
    background.refresh(animated: false)
    CATransaction.flush() // AppKit puts the views' layers in place
    return count(background.unsafeLayer)
  }
}
