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

@testable import ChouTi
@testable import ComposeUI

import ChouTiTest

@testable import ChouTiUI

@MainActor
class NavigationBarItemsViewTests: XCTestCase {

  func test_layout_firstPage() throws {
    // given: the items of a first page
    let trailing = BarButtonItem.title("Edit", action: {})
    let view = makeView(NavigationBarContent(title: "Home", trailingItems: [trailing]), backTitle: nil)

    // then: the title is in the center, and the button is on the right side
    let (title, leading, trailingView) = try parts(of: view)
    expect(abs(title.frame.midX - 160) <= 1) == true
    expect(leading.isHidden) == true
    expect(trailingView.isHidden) == false
    expect(trailingView.frame.maxX) == 320 - Sizing.iOS.navigationBarButtonEdgeInsets
    expect(trailingView.frame.size) == trailing.size(at: trailingView.displayScale)
  }

  func test_layout_pushedPage() throws {
    // given: the items of a pushed page
    let view = makeView(NavigationBarContent(title: "Settings"), backTitle: "Home")

    // then: it has a back button with the previous page's title
    let (_, leading, _) = try parts(of: view)
    expect(leading.isHidden) == false
    expect(leading.frame.minX) == Sizing.iOS.navigationBarButtonEdgeInsets
    expect(leading.frame.size) == BarButtonItem.back("Home", action: {}).size(at: leading.displayScale)
  }

  func test_layout_pushedPage_ownItems() throws {
    // given: the items of a pushed page with its own buttons
    let items = [BarButtonItem.title("One", action: {}), .title("Two", action: {})]
    let view = makeView(NavigationBarContent(title: "Settings", leadingItems: items), backTitle: "Home")

    // then: it has no back button
    let (_, leading, _) = try parts(of: view)
    expect(leading.frame.width) == items[0].size(at: leading.displayScale).width + items[1].size(at: leading.displayScale).width + Sizing.iOS.navigationBarButtonEdgeInsets
  }

  func test_layout_shortBack() throws {
    // given: a title that leaves no space for a long back button
    let long = "A very very long previous title"
    let view = makeView(NavigationBarContent(title: "Settings"), backTitle: long)

    // then: the back button is short
    let (title, leading, _) = try parts(of: view)
    expect(leading.frame.size) == BarButtonItem.back("Back", action: {}).size(at: leading.displayScale)
    expect(abs(title.frame.midX - 160) <= 1) == true
  }

  func test_layout_emptyBackTitle() throws {
    // given: a previous page without a title
    let view = makeView(NavigationBarContent(title: "Settings"), backTitle: "")

    // then: the back button says "Back"
    let (_, leading, _) = try parts(of: view)
    expect(leading.frame.size) == BarButtonItem.back("Back", action: {}).size(at: leading.displayScale)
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

  func test_layout_titleView() throws {
    // given: a pushed page with a title view that takes the preferred width
    var widths: [NavigationBarTitleView.Widths] = []
    var contentCount = 0
    let titleView = NavigationBarTitleView(
      width: {
        widths.append($0)
        return $0.preferred
      },
      content: {
        _ = contentCount += 1
        ColorNode(.red)
      }
    )
    let view = makeView(NavigationBarContent(title: "Settings", titleView: titleView), backTitle: "Home")

    // then: it's given the widths beside the back button with the previous page's title, and beside a short one
    let scale = view.displayScale
    let edgeInset = Sizing.iOS.navigationBarButtonEdgeInsets
    let backWidth = BarButtonItem.back("Home", action: {}).size(at: scale).width
    let shortBackWidth = BarButtonItem.back("Back", action: {}).size(at: scale).width
    let expectedWidths = NavigationBarTitleView.Widths(preferred: 320 - (edgeInset * 2 + backWidth) * 2, max: 320 - (edgeInset * 2 + shortBackWidth) * 2)
    expect(widths.last) == expectedWidths

    // then: it's in the center with that width, down to the bar's bottom edge, and the back button has the previous page's title
    let (title, leading, _) = try parts(of: view)
    expect(title.frame.width) == expectedWidths.preferred.floor(nearest: scale.pixel)
    expect(abs(title.frame.midX - 160) <= scale.pixel) == true
    expect(title.frame.maxY) == view.bounds.height
    expect(title.frame.height > leading.frame.height) == true
    expect(leading.frame.size) == BarButtonItem.back("Home", action: {}).size(at: scale)

    // then: it shows the content
    (title as? ComposeView)?.refresh(animated: false)
    expect(contentCount) > 0
  }

  func test_layout_titleView_wide() throws {
    // given: a pushed page with a title view that takes the most width it can
    let titleView = NavigationBarTitleView(width: { $0.max }, content: { ColorNode(.red) })
    let view = makeView(NavigationBarContent(title: "Settings", titleView: titleView), backTitle: "Home")

    // then: the back button is short, and the title view stays in the center between it and the right edge
    let (title, leading, _) = try parts(of: view)
    let scale = view.displayScale
    expect(leading.frame.size) == BarButtonItem.back("Back", action: {}).size(at: scale)
    expect(abs(title.frame.midX - 160) <= scale.pixel) == true
    expect(title.frame.minX >= leading.frame.maxX) == true
  }

  func test_layout_titleView_tooWide() throws {
    // given: a title view that wants more than it can take
    var assertionMessage: String?
    ChouTi.Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessage = message
    }
    defer { ChouTi.Assert.resetTestAssertionFailureHandler() }
    var maxWidth: CGFloat = 0
    let titleView = NavigationBarTitleView(
      width: {
        maxWidth = $0.max
        return $0.max + 50
      },
      content: {
        ColorNode(.red)
      }
    )
    let view = makeView(NavigationBarContent(title: "Settings", titleView: titleView), backTitle: "Home")

    // then: it asserts, and the title view takes the most it can
    expect(assertionMessage) == "a title view is wider than it can be"
    let (title, _, _) = try parts(of: view)
    expect(title.frame.width) == maxWidth.floor(nearest: view.displayScale.pixel)
  }

  func test_layout_titleView_firstPage() throws {
    // given: a first page with a title view and a button on the right side
    var widths: NavigationBarTitleView.Widths?
    let trailing = BarButtonItem.title("Edit", action: {})
    let titleView = NavigationBarTitleView(
      width: {
        widths = $0
        return 100
      },
      content: {
        ColorNode(.red)
      }
    )
    let view = makeView(NavigationBarContent(title: "Home", titleView: titleView, trailingItems: [trailing]), backTitle: nil)

    // then: both widths leave the button's space on each side
    let edgeInset = Sizing.iOS.navigationBarButtonEdgeInsets
    let width = 320 - (edgeInset * 2 + trailing.size(at: view.displayScale).width) * 2
    expect(widths) == NavigationBarTitleView.Widths(preferred: width, max: width)
    let (title, leading, _) = try parts(of: view)
    expect(title.frame.width) == 100
    expect(leading.isHidden) == true
  }

  func test_layout_titleView_fittingContent() throws {
    // given: a title view whose content fills its width
    let titleView = NavigationBarTitleView(
      width: { _ in 150 },
      content: {
        ColorNode(.red)
          .frame(width: .flexible, height: 30)
      }
    )
    let view = makeView(NavigationBarContent(title: "Settings", titleView: titleView), backTitle: "Home")

    // when: it renders
    let title = try (parts(of: view).title as? ComposeView).unwrap()
    title.refresh(animated: false)

    // then: it doesn't scroll and doesn't cut off what draws past its edges
    expect(title.frame.width) == 150
    expect(title.isScrollEnabled) == false
    expect(title.clipsToBounds) == false
  }

  func test_update_titleView() throws {
    // given: a page with a title
    let view = makeView(NavigationBarContent(title: "Settings"), backTitle: "Home")
    let (title, _, _) = try parts(of: view)
    let titleWidth = title.frame.width

    // when: it shows a title view instead, and lays out
    view.update(NavigationBarContent(title: "Settings", titleView: NavigationBarTitleView(width: { _ in 120 }, content: { ColorNode(.red) })))
    view.layoutIfNeeded()

    // then: the title view takes its width
    expect(title.frame.width) == 120

    // when: it shows the title again, and lays out
    view.update(NavigationBarContent(title: "Settings"))
    view.layoutIfNeeded()

    // then: the title takes its width again
    expect(title.frame.width) == titleWidth
  }

  #if !os(visionOS)
  func test_layout_displayScale() throws {
    guard #available(iOS 17.0, tvOS 17.0, *) else {
      throw XCTSkip("needs trait overrides")
    }
    // given: the items of a page in a window
    let trailingItem = BarButtonItem.title("Edit", action: {})
    let view = makeView(NavigationBarContent(title: "Settings", trailingItems: [trailingItem]), backTitle: "Home")
    let window = DisplayScaleTestWindow(view: view)
    defer { window.close() }

    for scale in [1, 3, 2] as [CGFloat] {
      // when: the window is on a display with a scale
      window.displayScale = scale
      view.layoutIfNeeded()

      // then: the title and the buttons are in whole pixels of that display
      let (title, leading, trailing) = try parts(of: view)
      for x in [title.frame.minX, title.frame.maxX, leading.frame.maxX, trailing.frame.minX] {
        expect(abs(x * scale - (x * scale).rounded()) < 1e-6) == true
      }
      expect(leading.frame.width) == BarButtonItem.back("Home", action: {}).size(at: DisplayScale(scale)).width
      expect(trailing.frame.width) == trailingItem.size(at: DisplayScale(scale)).width
    }
  }
  #endif

  func test_layout_resize() throws {
    // given: the items of a pushed page with a button on the right side
    let view = makeView(NavigationBarContent(title: "Settings", trailingItems: [.title("Edit", action: {})]), backTitle: "Home")
    let (_, leading, trailing) = try parts(of: view)
    let trailingX = trailing.frame.minX
    expect(leading.frame.size) == BarButtonItem.back("Home", action: {}).size(at: leading.displayScale)

    // when: the view gets too narrow for both buttons
    view.frame.size.width = 100
    view.layoutIfNeeded()

    // then: the back button is short, and pushes the other one out
    expect(leading.frame.size) == BarButtonItem.back("Back", action: {}).size(at: leading.displayScale)
    expect(trailing.frame.minX) == leading.frame.maxX
    expect(trailing.frame.maxX > 100) == true

    // when: the view gets wide again
    view.frame.size.width = 320
    view.layoutIfNeeded()

    // then: the buttons are as before
    expect(leading.frame.size) == BarButtonItem.back("Home", action: {}).size(at: leading.displayScale)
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
    let view = NavigationBarItemsView(content: NavigationBarContent(title: "Home"), of: BaseView(), backTitle: nil, onBack: {})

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
      if isPush {
        expect(title.frame.minX + offset(of: title)) == view.bounds.width + 24
      }
      expect(offset(of: leading) > 0) == isPush
      expect(offset(of: trailing) > 0) == isPush
      for part in [title, leading, trailing] {
        expect(part.unsafeLayer.animation(forKey: "opacity")) != nil
      }
    }
  }

  func test_animateIn_fade() throws {
    // given: items in a window
    let (view, window) = makeViewInWindow()
    defer { window.close() }

    // when: animate them in
    view.animateIn(.push)

    // then: they fade in, the buttons after a delay
    let (title, leading, trailing) = try parts(of: view)
    for (part, delay, duration) in [(title, 0, 0.225), (leading, 0.075, 0.3), (trailing, 0.075, 0.3)] {
      let fade = try (part.unsafeLayer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
      expect(fade.values as? [Float]) == [0, 0, 1]
      expect(fade.duration).to(beApproximatelyEqual(to: duration, within: 1e-9))
      expect(try fade.keyTimes.unwrap()[1].doubleValue * fade.duration).to(beApproximatelyEqual(to: delay, within: 1e-9))
    }
  }

  func test_animateOut() throws {
    for transition in [NavigationBar.Transition.push, .pop] {
      // given: items in a window
      let (view, window) = makeViewInWindow()
      defer { window.close() }
      let (title, leading, trailing) = try parts(of: view)
      let frames = [title, leading, trailing].map(\.frame)

      // when: animate them out
      view.animateOut(transition)

      // then: they start from where they are
      for part in [title, leading, trailing] {
        expect(try offset(of: part) + away(of: part)) == 0
      }

      // then: a push takes them to the left, and a pop to the right
      let width = view.bounds.width
      switch transition {
      case .push:
        expect(try endX(of: title)) == Sizing.iOS.navigationBarButtonEdgeInsets + 8
        expect(try endX(of: leading)) == -leading.frame.width - leading.frame.minX
        expect(try endX(of: trailing)) == (width - trailing.frame.width) / 2
      case .pop:
        expect(try endX(of: title)) == width + 24
        expect(try endX(of: leading)) == (width - leading.frame.width) / 2 - leading.frame.minX
        expect(try endX(of: trailing)) == width + (width - trailing.frame.maxX)
      case .none:
        break
      }

      // then: their frames stay, also when the view lays out again
      expect([title, leading, trailing].map(\.frame)) == frames
      view.setNeedsLayout()
      view.layoutIfNeeded()
      expect([title, leading, trailing].map(\.frame)) == frames

      // then: the view is removed once the animations end
      expect(view.superview) != nil
      expect(view.superview).toEventually(beNil())
    }
  }

  func test_animateOut_fade() throws {
    for transition in [NavigationBar.Transition.push, .pop] {
      // given: items in a window
      let (view, window) = makeViewInWindow()
      defer { window.close() }

      // when: animate them out
      view.animateOut(transition)

      // then: they fade out, and are transparent before their moves end
      let (title, leading, trailing) = try parts(of: view)
      for (part, duration) in [(title, 0.225), (leading, 0.225), (trailing, 0.15)] {
        let fade = try (part.unsafeLayer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
        expect(fade.values as? [Float]) == [1, 1, 0]
        expect(fade.duration).to(beApproximatelyEqual(to: duration, within: 1e-9))
        expect(part.unsafeLayer.opacity) == 0
        let move = try (part.unsafeLayer.animationKeys().unwrap().compactMap { part.unsafeLayer.animation(forKey: $0) as? CASpringAnimation }.first).unwrap()
        expect(fade.duration < move.duration) == true
      }
    }
  }

  func test_turnAround() throws {
    // given: items in a window that go away
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    view.animateOut(.push)
    let (title, leading, trailing) = try parts(of: view)
    let parts = [title, leading, trailing]
    let aways = try parts.map { try away(of: $0) }

    // when: animate them in again
    view.animateIn(.pop)

    // then: they come back from where they were sent, and fade from what they show, as their fade out hasn't shown yet
    for (part, away) in zip(parts, aways) {
      let layer = part.unsafeLayer
      expect(layer.animation(forKey: "page-transition-away")) == nil
      let slides = try layer.animationKeys().unwrap().compactMap { layer.animation(forKey: $0) as? CASpringAnimation }
      expect(slides.map { ($0.fromValue as? CGPoint)?.x }) == [-away, away]
      expect((layer.animation(forKey: "opacity") as? CAKeyframeAnimation)?.values as? [Float]) == [1, 1, 1]
    }

    // then: they take taps again
    #if canImport(AppKit)
    expect(view.hitTest(CGPoint(x: view.frame.midX, y: view.frame.midY))) != nil
    #endif
    #if canImport(UIKit)
    expect(view.isUserInteractionEnabled) == true
    #endif

    // then: they are still there once all animations end
    expect(parts.allSatisfy { $0.unsafeLayer.animationKeys() == nil }).toEventually(beTrue())
    expect(view.superview) != nil
  }

  func test_turnAround_whileFadingOut() throws {
    // given: items in a window that fade out on screen, with their time stopped on the way
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    view.animateOut(.push)
    CATransaction.flush()
    let parts = try parts(of: view)
    let shownOpacities = try [parts.title, parts.leading, parts.trailing].map { part in
      let layer = part.unsafeLayer
      layer.timeOffset = try layer.animation(forKey: "opacity").unwrap().beginTime + 0.05
      layer.speed = 0
      return try layer.presentation().unwrap().opacity
    }

    // when: animate them in again
    view.animateIn(.pop)

    // then: they fade in from what they show
    for (part, shownOpacity) in zip([parts.title, parts.leading, parts.trailing], shownOpacities) {
      let fade = try (part.unsafeLayer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
      expect(shownOpacity > 0 && shownOpacity < 1) == true
      expect(try (fade.values?.first as? Float).unwrap()).to(beApproximatelyEqual(to: shownOpacity, within: 1e-3))
      expect(fade.values?.last as? Float) == 1
    }
  }

  func test_turnAround_afterPop() throws {
    // given: items in a window that a pop sends away
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    view.animateOut(.pop)
    let (title, leading, trailing) = try parts(of: view)

    // when: a push brings them back
    view.animateIn(.push)

    // then: they come back from where the items of any pushed page start
    let froms = [320 + 24 - title.frame.minX, (320 - leading.frame.width) / 2 - leading.frame.minX, 2 * 320 - trailing.frame.maxX - trailing.frame.minX]
    for (part, from) in zip([title, leading, trailing], froms) {
      let layer = part.unsafeLayer
      expect(layer.animation(forKey: "page-transition-away")) == nil
      let slides = try layer.animationKeys().unwrap().compactMap { layer.animation(forKey: $0) as? CASpringAnimation }
      expect(slides.count) == 2
      expect((slides.last?.fromValue as? CGPoint)?.x) == from
    }
  }

  func test_turnAround_twice() throws {
    // given: items in a window that went away and come back
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    view.animateOut(.push)
    view.animateIn(.pop)

    // when: animate them out again
    view.animateOut(.push)

    // then: they are removed once the animations end
    expect(view.superview) != nil
    expect(view.superview).toEventually(beNil())
  }

  #if canImport(UIKit)
  func test_catchForSwipe_leaving() throws {
    // given: items in a window that a pop takes away
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    view.animateOut(.pop)
    let (title, leading, trailing) = try parts(of: view)
    let ends = try [title, leading, trailing].map { try $0.unsafeLayer.position.x + endX(of: $0) - $0.frame.minX }
    let homes = [title, leading, trailing].map(\.unsafeLayer.position.x)

    // when: catch them for a swipe
    let tracks = view.catchForSwipe(isArriving: false, onLayout: { _ in })

    // then: each one goes from where it is to where the pop takes it, and fades out, without animations
    expect(tracks.map(\.layer)) == [title.unsafeLayer, leading.unsafeLayer, trailing.unsafeLayer]
    for (track, (part, (home, end))) in zip(tracks, zip([title, leading, trailing], zip(homes, ends))) {
      let x = try track.x.unwrap()
      expect(x.start) == home
      expect(x.caught) == x.start
      expect(x.end) == end
      track.apply(1, caughtAt: 0)
      expect(part.unsafeLayer.position.x) == end
      expect(part.unsafeLayer.opacity) == 0
      expect(part.unsafeLayer.animationKeys()) == nil
    }
  }

  func test_catchForSwipe_arriving() throws {
    // given: items in a window that a pop brings in
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    view.animateIn(.pop)
    let (title, leading, trailing) = try parts(of: view)
    let starts = [title, leading, trailing].map { $0.unsafeLayer.position.x + offset(of: $0) }
    let homes = [title, leading, trailing].map(\.unsafeLayer.position.x)
    let titleStart = title.unsafeLayer.position.x + Sizing.iOS.navigationBarButtonEdgeInsets + 8 - title.frame.minX

    // when: catch them for a swipe
    let tracks = view.catchForSwipe(isArriving: true, onLayout: { _ in })

    // then: each one goes from where the pop brings it from to where it is, and fades in, without animations
    for (track, (part, (start, home))) in zip(tracks, zip([title, leading, trailing], zip(starts, homes))) {
      let x = try track.x.unwrap()
      expect(x.start) == start
      expect(x.caught) == start
      expect(x.end) == home
      expect(part.unsafeLayer.opacity) == 0
      expect(part.unsafeLayer.animationKeys()) == nil
      track.apply(1, caughtAt: 0)
      expect(part.unsafeLayer.position.x) == home
      expect(part.unsafeLayer.opacity) == 1
    }
    expect(starts[0]) == titleStart
  }

  func test_catchForSwipe_layout() throws {
    // given: items in a window that a pop brings in, caught for a swipe
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    view.animateIn(.pop)
    let (title, leading, trailing) = try parts(of: view)
    var layouts: [SwipeTrack.Layout] = []
    _ = view.catchForSwipe(isArriving: true, onLayout: { layouts = $0 })
    expect(layouts.isEmpty) == true

    // when: the title changes, and the items lay out
    view.update(NavigationBarContent(title: "A longer title for the page"))
    view.layoutIfNeeded()

    // then: the swipe gets each part's place in the new layout
    expect(layouts.map(\.layer)) == [title.unsafeLayer, leading.unsafeLayer, trailing.unsafeLayer]
    let titleLayout = try layouts.first.unwrap()
    expect(titleLayout.x.end) == title.unsafeLayer.position.x
    expect(titleLayout.x.start) == title.unsafeLayer.position.x + Sizing.iOS.navigationBarButtonEdgeInsets + 8 - title.frame.minX
  }
  #endif

  func test_deallocates() {
    // given: items with buttons on both sides, laid out
    weak var weakView: NavigationBarItemsView?
    autoreleasepool {
      let view = makeView(NavigationBarContent(title: "Settings", trailingItems: [.title("Done", action: {})]), backTitle: "Home")
      for case let part as ComposeView in view.subviews {
        part.refresh(animated: false)
      }
      weakView = view
    }

    // then: they are freed once nothing else keeps them
    expect(weakView) == nil
  }

  #if canImport(UIKit)
  func test_hitTest_arriving() throws {
    // given: items in a window, with a button
    let (view, window) = makeViewInWindow()
    defer { window.close() }
    let (_, _, trailing) = try parts(of: view)
    let button = try button(in: trailing)
    let buttonCenter = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: view)

    // when: animate them in
    view.animateIn(.push)

    // then: the button doesn't take a tap while it's transparent, also where it ends
    expect(isInButton(view.hitTest(buttonCenter, with: nil), button)) == false

    // when: the button shows enough, near its place on its way in, with the items' time frozen there
    let layer = trailing.unsafeLayer
    try freeze(view, at: 0.2, into: layer)
    let shownPosition = PageTransition.shownPosition(of: layer)
    let shownCenter = CGPoint(x: buttonCenter.x + shownPosition.x - layer.position.x, y: buttonCenter.y)

    // then: it takes a tap where it shows
    expect(PageTransition.shownOpacity(of: layer) > 0.5) == true
    expect(shownPosition.x > layer.position.x) == true
    expect(isInButton(view.hitTest(shownCenter, with: nil), button)) == true

    // when: the button is in place
    try freeze(view, at: 2, into: layer)

    // then: it takes a tap where it is
    expect(isInButton(view.hitTest(buttonCenter, with: nil), button)) == true
  }

  func test_hitTest_arriving_farFromPlace() throws {
    // given: items in a wide bar, whose back button comes in from far away
    let (view, window) = makeViewInWindow(width: 1024)
    defer { window.close() }
    let (_, leading, _) = try parts(of: view)
    let button = try button(in: leading)
    let buttonCenter = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: view)

    // when: animate them in, and freeze the items' time when the back button shows enough, still far from its place
    view.animateIn(.push)
    let layer = leading.unsafeLayer
    try freeze(view, at: 0.17, into: layer)
    let shownPosition = PageTransition.shownPosition(of: layer)
    let shownCenter = CGPoint(x: buttonCenter.x + shownPosition.x - layer.position.x, y: buttonCenter.y)

    // then: it doesn't take a tap where it shows, which the button would drop as the press ends
    expect(PageTransition.shownOpacity(of: layer) > 0.5) == true
    expect(shownPosition.x - layer.position.x > 60) == true
    expect(isInButton(view.hitTest(shownCenter, with: nil), button)) == false

    // when: the button is in place
    try freeze(view, at: 2, into: layer)

    // then: it takes a tap where it is
    expect(isInButton(view.hitTest(buttonCenter, with: nil), button)) == true
  }

  /// The button in a part.
  ///
  /// - Parameter part: The part.
  /// - Returns: The button.
  private func button(in part: View) throws -> ButtonView {
    (part as? ComposeView)?.refresh(animated: false)
    return try allSubviews(of: part).compactMap { $0 as? ButtonView }.first.unwrap()
  }

  /// Freezes the items' time at a moment into a part's slide, so the slide shows there however busy the run loop is.
  ///
  /// - Parameters:
  ///   - view: The items.
  ///   - time: The time into the slide.
  ///   - layer: The part's layer.
  private func freeze(_ view: View, at time: CFTimeInterval, into layer: CALayer) throws {
    CATransaction.flush()
    let slide = try layer.animation(forKey: layer.animationKeys().unwrap().first { $0 != "opacity" }.unwrap()).unwrap()
    view.unsafeLayer.speed = 0
    view.unsafeLayer.timeOffset = slide.beginTime + time
    CATransaction.flush()
  }

  /// Returns whether a view is a button or in it.
  ///
  /// - Parameters:
  ///   - view: The view.
  ///   - button: The button.
  /// - Returns: Whether the view is the button or in it.
  private func isInButton(_ view: View?, _ button: View) -> Bool {
    view?.isDescendant(of: button) == true
  }
  #endif

  #if canImport(AppKit)
  func test_tap() throws {
    for isLeaving in [false, true] {
      // given: items in a window, with a button that is pressed
      var tapCount = 0
      let (view, window) = makeViewInWindow(onTap: { tapCount += 1 })
      defer { window.close() }
      let (_, _, trailing) = try parts(of: view)
      (trailing as? ComposeView)?.refresh(animated: false)
      let button = try allSubviews(of: trailing).compactMap { $0 as? ButtonView }.first.unwrap()
      button.buttonTest.handlePress(with: .began)

      // when: the items go away before the press ends
      if isLeaving {
        view.animateOut(.pop)
      }
      button.buttonTest.handlePress(with: .ended)

      // then: the action is called only if the items stay
      expect(tapCount) == (isLeaving ? 0 : 1)
    }
  }

  func test_holdsPressedLook() throws {
    // given: items in a window, with a button that holds its pressed look after a tap
    let item = BarButtonItem.custom(
      holdsPressedLook: true,
      content: { state in
        ColorNode(state == .pressed ? .blue : .red)
      },
      action: {}
    )
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    let view = makeView(NavigationBarContent(title: "Settings", trailingItems: [item]), backTitle: nil)
    container.addSubview(view)
    let trailing = try (parts(of: view).trailing as? ComposeView).unwrap()
    trailing.refresh(animated: false)
    let button = try allSubviews(of: trailing).compactMap { $0 as? ButtonView }.first.unwrap()
    button.refresh(animated: false)

    // when: tap it, then the items show again
    button.buttonTest.handlePress(with: .began)
    button.buttonTest.handlePress(with: .ended)
    trailing.refresh(animated: false)

    // then: it still looks pressed, until a moment later
    expect(self.shownColor(of: button)) == Color.blue.cgColor
    expect(self.shownColor(of: button)).toEventually(beEqual(to: Color.red.cgColor))
  }

  func test_backKey() throws {
    for isLeaving in [false, true] {
      // given: the items of a pushed page in a window
      var backCount = 0
      let (view, window) = makeViewInWindow(onBack: { backCount += 1 })
      defer { window.close() }
      for case let part as ComposeView in view.subviews {
        part.refresh(animated: false)
      }

      // when: press the left arrow key, after the items go away or not
      if isLeaving {
        view.animateOut(.pop)
      }
      let isHandled = try view.window.unwrap().performKeyEquivalent(with: .arrowKey(in: view.window))

      // then: the back button takes it only if the items stay
      expect(isHandled) == !isLeaving
      expect(backCount).toEventually(beEqual(to: isLeaving ? 0 : 1))
    }
  }
  #endif

  // MARK: - Helpers

  /// The background color of the first layer in a button that has one, which is its content's.
  ///
  /// - Parameter button: The button.
  /// - Returns: The color.
  private func shownColor(of button: ButtonView) -> CGColor? {
    /// The background colors of a layer and the layers below it.
    ///
    /// - Parameter layer: The layer.
    /// - Returns: The colors.
    func colors(in layer: CALayer) -> [CGColor] {
      [layer.backgroundColor].compactMap { $0 } + (layer.sublayers ?? []).flatMap { colors(in: $0) }
    }
    return ([button] + allSubviews(of: button)).flatMap { view -> [CGColor] in
      let layer: CALayer? = view.layer
      return layer.map { colors(in: $0) } ?? []
    }.first
  }

  private func makeView(_ content: NavigationBarContent, backTitle: String?, onBack: @escaping () -> Void = {}) -> NavigationBarItemsView {
    let view = NavigationBarItemsView(content: content, of: BaseView(), backTitle: backTitle, onBack: onBack)
    view.frame = CGRect(x: 0, y: 0, width: 320, height: NavigationBar.defaultHeight)
    view.layoutIfNeeded()
    return view
  }

  private func makeViewInWindow(width: CGFloat = 320, onTap: @escaping () -> Void = {}, onBack: @escaping () -> Void = {}) -> (view: NavigationBarItemsView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: width, height: 480))
    let window = RouterTestWindow(view: container)
    let view = makeView(NavigationBarContent(title: "Settings", trailingItems: [.title("Done", action: onTap)]), backTitle: "Home", onBack: onBack)
    view.frame.size.width = width
    view.layoutIfNeeded()
    container.addSubview(view)
    return (view, window)
  }

  private func allSubviews(of view: View) -> [View] {
    [view] + view.subviews.flatMap { allSubviews(of: $0) }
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

  /// How far a view goes away.
  ///
  /// - Parameter view: The view.
  /// - Returns: The horizontal offset.
  private func away(of view: View) throws -> CGFloat {
    try ((view.unsafeLayer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint).unwrap().x
  }

  /// The left edge that a view's move ends at.
  ///
  /// - Parameter view: The view.
  /// - Returns: The left edge.
  private func endX(of view: View) throws -> CGFloat {
    try view.frame.minX + away(of: view)
  }

  /// The horizontal offset that a view's move starts from.
  ///
  /// - Parameter view: The view.
  /// - Returns: The offset.
  private func offset(of view: View) -> CGFloat {
    ((view.unsafeLayer.animation(forKey: "position") as? CABasicAnimation)?.fromValue as? CGPoint)?.x ?? 0
  }
}
