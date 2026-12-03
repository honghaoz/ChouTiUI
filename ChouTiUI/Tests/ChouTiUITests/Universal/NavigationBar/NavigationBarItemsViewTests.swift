//
//  NavigationBarItemsViewTests.swift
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

import ComposeUI
@testable import ChouTi

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class NavigationBarItemsViewTests: XCTestCase {

  func test_layout_firstPage() throws {
    // given: the items of a first page
    let trailing = NavigationBarButtonItem.title("Edit", action: {})
    let view = makeView(NavigationBarContent(title: "Home", trailingItems: [trailing]), backTitle: nil)

    // then: the title is in the center, and the button is on the right side
    let (title, leading, trailingView) = try parts(of: view)
    expect(abs(title.frame.midX - 160) <= 1) == true
    expect(leading.isHidden) == true
    expect(trailingView.isHidden) == false
    expect(trailingView.frame.maxX) == 320 - Sizing.iOS.navigationBarButtonEdgeInsets
    expect(trailingView.frame.size) == trailing.size
  }

  func test_layout_pushedPage() throws {
    // given: the items of a pushed page
    let view = makeView(NavigationBarContent(title: "Settings"), backTitle: "Home")

    // then: it has a back button with the previous page's title
    let (_, leading, _) = try parts(of: view)
    expect(leading.isHidden) == false
    expect(leading.frame.minX) == Sizing.iOS.navigationBarButtonEdgeInsets
    expect(leading.frame.size) == NavigationBarButtonItem.back("Home", action: {}).size
  }

  func test_layout_pushedPage_ownItems() throws {
    // given: the items of a pushed page with its own buttons
    let items = [NavigationBarButtonItem.title("One", action: {}), .title("Two", action: {})]
    let view = makeView(NavigationBarContent(title: "Settings", leadingItems: items), backTitle: "Home")

    // then: it has no back button
    let (_, leading, _) = try parts(of: view)
    expect(leading.frame.width) == items[0].size.width + items[1].size.width + Sizing.iOS.navigationBarButtonEdgeInsets
  }

  func test_layout_shortBack() throws {
    // given: a title that leaves no space for a long back button
    let long = "A very very long previous title"
    let view = makeView(NavigationBarContent(title: "Settings"), backTitle: long)

    // then: the back button is short
    let (title, leading, _) = try parts(of: view)
    expect(leading.frame.size) == NavigationBarButtonItem.back("Back", action: {}).size
    expect(abs(title.frame.midX - 160) <= 1) == true
  }

  func test_layout_emptyBackTitle() throws {
    // given: a previous page without a title
    let view = makeView(NavigationBarContent(title: "Settings"), backTitle: "")

    // then: the back button says "Back"
    let (_, leading, _) = try parts(of: view)
    expect(leading.frame.size) == NavigationBarButtonItem.back("Back", action: {}).size
  }

  func test_layout_longTitle() throws {
    let longTitle = "A title that is far too long to fit into the bar of a phone"

    // given: a long title with a back button
    let afterLeading = try parts(of: makeView(NavigationBarContent(title: longTitle), backTitle: "Home"))

    // then: it is between the back button and the right edge
    expect(afterLeading.title.frame.minX >= afterLeading.leading.frame.maxX) == true
    expect(afterLeading.title.frame.maxX <= 320) == true

    // given: a long title with a button on the right side
    let content = NavigationBarContent(title: longTitle, trailingItems: [.title("Edit", action: {})])
    let beforeTrailing = try parts(of: makeView(content, backTitle: nil))

    // then: it is between the left edge and the button
    expect(beforeTrailing.title.frame.minX >= 0) == true
    expect(beforeTrailing.title.frame.maxX <= beforeTrailing.trailing.frame.minX) == true

    // then: the text starts at the left edge of its space
    expect(try textAlignment(in: beforeTrailing.title)) == .left
  }

  func test_layout_resize() throws {
    // given: the items of a pushed page with a button on the right side
    let view = makeView(NavigationBarContent(title: "Settings", trailingItems: [.title("Edit", action: {})]), backTitle: "Home")
    let (_, leading, trailing) = try parts(of: view)
    let trailingX = trailing.frame.minX
    expect(leading.frame.size) == NavigationBarButtonItem.back("Home", action: {}).size

    // when: the view gets too narrow for both buttons
    view.frame.size.width = 100
    view.layoutIfNeeded()

    // then: the back button is short, and pushes the other one out
    expect(leading.frame.size) == NavigationBarButtonItem.back("Back", action: {}).size
    expect(trailing.frame.minX) == leading.frame.maxX
    expect(trailing.frame.maxX > 100) == true

    // when: the view gets wide again
    view.frame.size.width = 320
    view.layoutIfNeeded()

    // then: the buttons are as before
    expect(leading.frame.size) == NavigationBarButtonItem.back("Home", action: {}).size
    expect(trailing.frame.minX) == trailingX
  }

  #if os(iOS)
  func test_layout_safeArea() throws {
    // given: items in a view controller with a safe area on the left and on the right
    let viewController = UIViewController()
    viewController.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 30, bottom: 0, right: 40)
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    window.rootViewController = viewController
    window.isHidden = false
    defer { window.isHidden = true }
    let view = makeView(NavigationBarContent(title: "Settings", trailingItems: [.title("Edit", action: {})]), backTitle: "Home")
    viewController.view.addSubview(view)
    viewController.view.layoutIfNeeded()

    // then: the buttons stay out of it
    expect(view.safeAreaInsets.left) == 30
    expect(view.safeAreaInsets.right) == 40
    let (_, leading, trailing) = try parts(of: view)
    expect(leading.frame.minX) == 30 + Sizing.iOS.navigationBarButtonEdgeInsets
    expect(trailing.frame.maxX) == 320 - 40 - Sizing.iOS.navigationBarButtonEdgeInsets
  }
  #endif

  func test_layout_zeroWidth() throws {
    // given: a view without a size
    let view = NavigationBarItemsView(content: NavigationBarContent(title: "Home"), backTitle: nil, onBack: {})

    // when: it lays out
    view.setNeedsLayout()
    view.layoutIfNeeded()

    // then: nothing has a size
    expect(try parts(of: view).title.frame.size) == .zero
  }

  func test_animateIn() throws {
    for (transition, isPush) in [(NavigationBar.Transition.push, true), (.pop, false)] {
      // given: items in a window
      let (view, window) = makeViewInWindow()
      defer { window.close() }

      // when: animate them in
      view.animateIn(transition)

      // then: the title comes from the right for a push, and from the back button for a pop
      let (title, leading, trailing) = try parts(of: view)
      expect(offset(of: title) > 0) == isPush
      expect(offset(of: leading) > 0) == isPush
      expect(offset(of: trailing) > 0) == isPush
      for part in [title, leading, trailing] {
        expect(part.unsafeLayer.animation(forKey: "opacity")) != nil
      }
    }
  }

  func test_animate_beginsOnScreen() throws {
    // given: items in a window
    let (inView, inWindow) = makeViewInWindow()
    let (outView, outWindow) = makeViewInWindow()
    defer {
      inWindow.close()
      outWindow.close()
    }

    // when: animate them in and out
    inView.animateIn(.push)
    outView.animateOut(.push)

    // then: no animation has a time to begin at, so they begin with the page's slide
    for view in [inView, outView] {
      let (title, leading, trailing) = try parts(of: view)
      for part in [title, leading, trailing] {
        expect(try part.unsafeLayer.animation(forKey: "position").unwrap().beginTime) == 0
        expect(try part.unsafeLayer.animation(forKey: "opacity").unwrap().beginTime) == 0
      }
    }

    // then: the buttons wait before they fade in, and the title doesn't
    let (title, leading, trailing) = try parts(of: inView)
    for (part, delay, duration) in [(title, 0, 0.225), (leading, 0.075, 0.3), (trailing, 0.075, 0.3)] {
      let fade = try (part.unsafeLayer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
      expect(fade.values as? [NSNumber]) == [0, 0, 1]
      expect(fade.duration).to(beApproximatelyEqual(to: duration, within: 1e-9))
      expect(try fade.keyTimes.unwrap()[1].doubleValue * fade.duration).to(beApproximatelyEqual(to: delay, within: 1e-9))
    }
  }

  func test_animateOut_duringFadeIn() throws {
    // given: items in a window that are partly faded in
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    let (title, leading, trailing) = try parts(of: view)
    for part in [title, leading, trailing] {
      let fade = CABasicAnimation(keyPath: "opacity")
      fade.fromValue = Float(0.25)
      fade.toValue = Float(0.25)
      fade.duration = 60
      part.unsafeLayer.add(fade, forKey: "opacity")
    }
    CATransaction.flush()

    // when: animate them out
    view.animateOut(.pop)

    // then: they fade out from there
    for part in [title, leading, trailing] {
      let fade = try (part.unsafeLayer.animation(forKey: "opacity") as? CABasicAnimation).unwrap()
      expect(fade.fromValue as? Float) == 0.25
      expect(fade.toValue as? Float) == 0
    }
  }

  func test_animateOut() throws {
    for (transition, isPush) in [(NavigationBar.Transition.push, true), (.pop, false)] {
      // given: items in a window
      let (view, window) = makeViewInWindow()
      defer { window.close() }
      let (title, _, _) = try parts(of: view)
      let titleX = title.frame.minX

      // when: animate them out
      view.animateOut(transition)

      // then: the title goes to the back button for a push, and to the right for a pop
      expect(title.frame.minX < titleX) == isPush

      // then: the view is removed once the animations end
      expect(view.superview) != nil
      expect(view.superview).toEventually(beNil())
    }
  }

  // MARK: - Helpers

  private func makeView(_ content: NavigationBarContent, backTitle: String?) -> NavigationBarItemsView {
    let view = NavigationBarItemsView(content: content, backTitle: backTitle, onBack: {})
    view.frame = CGRect(x: 0, y: 0, width: 320, height: NavigationBar.defaultHeight)
    view.layoutIfNeeded()
    return view
  }

  private func makeViewInWindow() -> (view: NavigationBarItemsView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    let view = makeView(NavigationBarContent(title: "Settings", trailingItems: [.title("Done", action: {})]), backTitle: "Home")
    container.addSubview(view)
    return (view, window)
  }

  private func parts(of view: NavigationBarItemsView) throws -> (title: View, leading: View, trailing: View) {
    expect(view.subviews.count) == 3
    return (view.subviews[2], view.subviews[0], view.subviews[1])
  }

  /// The alignment of the text in a view.
  ///
  /// - Parameter view: The view.
  /// - Returns: The alignment.
  private func textAlignment(in view: View) throws -> NSTextAlignment? {
    func views(of view: View) -> [View] {
      [view] + view.subviews.flatMap { views(of: $0) }
    }
    (view as? ComposeView)?.refresh(animated: false)
    let text = try views(of: view).compactMap { $0 as? TextLabelView }.first.unwrap().attributedString
    return (text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)?.alignment
  }

  /// The horizontal offset that a view's move starts from.
  ///
  /// - Parameter view: The view.
  /// - Returns: The offset.
  private func offset(of view: View) -> CGFloat {
    ((view.unsafeLayer.animation(forKey: "position") as? CABasicAnimation)?.fromValue as? CGPoint)?.x ?? 0
  }
}
