//
//  PresentingViewTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/2/26.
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

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class PresentingViewTests: XCTestCase {

  // MARK: - Present and Dismiss

  func test_init() {
    // given: a presenting view
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)

    // then: it shows the root view
    presentingView.layoutIfNeeded()
    expect(presentingView.subviews) == [root]
    expect(root.frame) == presentingView.bounds
  }

  func test_present_dismiss() {
    // given: a visible presenting view
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let rootRecorder = AppearanceRecorder(root)
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)

    // when: present a page without animation
    var completedCount = 0
    presentingView.present(page, animated: false, completion: { completedCount += 1 })
    presentingView.layoutIfNeeded()

    // then: the page fills the view, and the covered root view is removed
    expect(completedCount) == 1
    expect(page.isDescendant(of: presentingView)) == true
    expect(page.convert(page.bounds, to: presentingView)) == presentingView.bounds
    expect(root.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: dismiss it
    presentingView.dismiss(animated: false, completion: { completedCount += 1 })
    presentingView.layoutIfNeeded()

    // then: the root view is back
    expect(completedCount) == 2
    expect(presentingView.subviews) == [root]
    expect(root.frame) == presentingView.bounds
    expect(page.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_present_twice() {
    // given: a visible presenting view that presented a page
    let presentingView = makePresentingView(rootItem: TestView())
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let first = TestView()
    presentingView.present(first, animated: false, completion: nil)
    let firstRecorder = AppearanceRecorder(first)

    // when: present another page
    let second = TestView()
    presentingView.present(second, animated: false, completion: nil)

    // then: the second page covers the first one
    expect(second.isDescendant(of: presentingView)) == true
    expect(first.isDescendant(of: presentingView)) == false
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: dismiss it
    presentingView.dismiss(animated: false, completion: nil)

    // then: the first page is back
    expect(first.isDescendant(of: presentingView)) == true
    expect(second.superview) == nil
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_dismiss_withoutPresentedPage() {
    // given: a presenting view that presents nothing
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)

    // when: dismiss
    var isCompleted = false
    presentingView.dismiss(animated: true, completion: { isCompleted = true })

    // then: it completes, and the root view stays
    expect(isCompleted) == true
    expect(presentingView.subviews) == [root]
  }

  func test_present_presentedItem() {
    // given: a presenting view that presented a page
    let presentingView = makePresentingView(rootItem: TestView())
    let page = TestView()
    presentingView.present(page, animated: false, completion: nil)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: present the page again
    var isCompleted = false
    presentingView.present(page, animated: false, completion: { isCompleted = true })

    // then: it asserts and completes
    expect(assertionMessages) == ["the item is already presented"]
    expect(isCompleted) == true
  }

  func test_present_rootItem() {
    // given: a presenting view
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    var assertionMessages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      assertionMessages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when: present the root item
    var isCompleted = false
    presentingView.present(root, animated: false, completion: { isCompleted = true })

    // then: it asserts and completes, and the root view is still shown
    expect(assertionMessages) == ["the item is already presented"]
    expect(isCompleted) == true
    expect(presentingView.subviews) == [root]
  }

  func test_present_fromCompletion() {
    // given: a presenting view
    let presentingView = makePresentingView(rootItem: TestView())
    let first = TestView()
    let second = TestView()

    // when: present a page from the completion of another presentation
    presentingView.present(first, animated: false, completion: {
      presentingView.present(second, animated: false, completion: nil)
    })

    // then: the second page is shown
    expect(second.isDescendant(of: presentingView)) == true
    expect(first.isDescendant(of: presentingView)) == false
  }

  func test_present_animated_notInWindow() {
    // given: a presenting view that isn't in a window
    let presentingView = makePresentingView(rootItem: TestView())

    // when: present a page with animation
    var isCompleted = false
    presentingView.present(TestView(), animated: true, completion: { isCompleted = true })

    // then: it completes right away
    expect(isCompleted) == true
  }

  // MARK: - Animation

  func test_present_dismiss_animated() {
    // given: a visible presenting view in a window
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let rootRecorder = AppearanceRecorder(root)
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)

    // when: present a page with animation
    var isCompleted = false
    presentingView.present(page, animated: true, completion: { isCompleted = true })

    // then: both views can be seen while the page slides
    expect(isCompleted) == false
    expect(root.superview) === presentingView
    expect(page.isDescendant(of: presentingView)) == true
    expect(pageRecorder.events) == [.viewWillAppear]
    expect(rootRecorder.events) == [.viewWillDisappear]

    // then: the root view is removed once the page is in place
    expect(isCompleted).toEventually(beTrue())
    expect(root.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]

    // when: dismiss it with animation
    isCompleted = false
    presentingView.dismiss(animated: true, completion: { isCompleted = true })

    // then: the root view is back below the page
    expect(isCompleted) == false
    expect(presentingView.subviews.first) === root
    expect(page.isDescendant(of: presentingView)) == true

    // then: the page is removed once it's all the way down
    expect(isCompleted).toEventually(beTrue())
    expect(presentingView.subviews) == [root]
    expect(page.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_present_animation() throws {
    // given: a presenting view in a window
    let presentingView = makePresentingView(rootItem: TestView())
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }

    // when: present a page with animation
    let page = TestView()
    presentingView.present(page, animated: true, completion: nil)

    // then: the page slides up from below the view
    let hostLayer = try presentingView.subviews.last.unwrap().unsafeLayer
    let key = try hostLayer.animationKeys().unwrap().first.unwrap()
    let animation = try (hostLayer.animation(forKey: key) as? CASpringAnimation).unwrap()
    expect(animation.keyPath) == "position"
    expect(animation.isAdditive) == true
    expect(animation.mass) == 3
    expect(animation.stiffness) == 1000
    expect(animation.damping) == 500
    expect(animation.duration) == animation.settlingDuration
    expect((animation.fromValue as? CGPoint)?.y) == presentingView.bounds.height
    expect(animation.toValue as? CGPoint) == .zero
  }

  func test_dismiss_whilePresenting() {
    // given: a visible presenting view in a window that is presenting a page
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let rootRecorder = AppearanceRecorder(root)
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)
    var completions: [String] = []
    presentingView.present(page, animated: true, completion: { completions.append("present") })
    let hostView = presentingView.subviews.last

    // when: dismiss it before it's in place
    presentingView.dismiss(animated: true, completion: { completions.append("dismiss") })

    // then: the same view turns around, and its slide up keeps running under the slide down
    expect(presentingView.subviews.last) === hostView
    expect(hostView?.unsafeLayer.animationKeys()?.count) == 2
    expect(pageRecorder.events) == [.viewWillAppear, .viewWillDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewWillAppear]

    // then: both complete, and the root view is shown
    expect(completions.sorted()).toEventually(beEqual(to: ["dismiss", "present"]))
    expect(presentingView.subviews) == [root]
    expect(pageRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_present_itemThatIsBeingDismissed() {
    // given: a visible presenting view in a window that is dismissing a page
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let page = TestView()
    presentingView.present(page, animated: false, completion: nil)
    let hostView = presentingView.subviews.last
    let pageRecorder = AppearanceRecorder(page)
    var completedCount = 0
    presentingView.dismiss(animated: true, completion: { completedCount += 1 })

    // when: present the page again
    presentingView.present(page, animated: true, completion: { completedCount += 1 })

    // then: the same view turns around
    expect(presentingView.subviews.last) === hostView

    // then: the page is shown
    expect(completedCount).toEventually(beEqual(to: 2))
    expect(page.isDescendant(of: presentingView)) == true
    expect(root.superview) == nil
    expect(pageRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_dismiss_notAnimated_whilePresenting() {
    // given: a visible presenting view in a window that is presenting a page
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let rootRecorder = AppearanceRecorder(root)
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)
    var completions: [String] = []
    presentingView.present(page, animated: true, completion: { completions.append("present") })

    // when: dismiss it without animation before it's in place
    presentingView.dismiss(animated: false, completion: { completions.append("dismiss") })

    // then: both complete in order, and only the root view is left
    expect(completions) == ["present", "dismiss"]
    expect(presentingView.subviews) == [root]
    expect(page.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]

    // then: the removed animation doesn't complete again
    wait(timeout: 0.1)
    expect(completions) == ["present", "dismiss"]
  }

  func test_present_notAnimated_itemThatIsBeingDismissed() {
    // given: a visible presenting view in a window that is dismissing a page
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let page = TestView()
    presentingView.present(page, animated: false, completion: nil)
    let hostView = presentingView.subviews.last
    let pageRecorder = AppearanceRecorder(page)
    var completions: [String] = []
    presentingView.dismiss(animated: true, completion: { completions.append("dismiss") })

    // when: present the page again without animation
    presentingView.present(page, animated: false, completion: { completions.append("present") })

    // then: both complete in order, and the page is in place
    expect(completions) == ["dismiss", "present"]
    expect(presentingView.subviews.last) === hostView
    expect(hostView?.frame) == presentingView.bounds
    expect(hostView?.unsafeLayer.animationKeys()) == nil
    expect(root.superview) == nil
    expect(pageRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]

    // then: the removed animation doesn't complete again
    wait(timeout: 0.1)
    expect(completions) == ["dismiss", "present"]
  }

  func test_present_notAnimated_dismissedByObserver() {
    // given: a visible presenting view in a window, and a page that is dismissed as it appears
    let presentingView = makePresentingView(rootItem: TestView())
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let page = TestView()
    var completions: [String] = []
    let observation = page.viewAppearance.observe { appearance in
      if appearance == .viewWillAppear {
        presentingView.dismiss(animated: true, completion: { completions.append("dismiss") })
      }
    }
    defer { observation.cancel() }

    // when: present the page without animation
    presentingView.present(page, animated: false, completion: { completions.append("present") })

    // then: only the presentation completes, and the dismissal slides the page down from where it was presented
    expect(completions) == ["present"]
    expect(slideOffsets(of: presentingView.subviews.last ?? presentingView)) == [CGPoint(x: 0, y: -496)]

    // then: the dismissal completes once its animation ends
    expect(completions).toEventually(beEqual(to: ["present", "dismiss"]))
    expect(page.superview) == nil
  }

  func test_present_animated_dismissedByObserver() {
    // given: a visible presenting view in a window, and a page that is dismissed as it appears
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let page = TestView()
    var completions: [String] = []
    let observation = page.viewAppearance.observe { appearance in
      if appearance == .viewWillAppear {
        presentingView.dismiss(animated: true, completion: { completions.append("dismiss") })
      }
    }
    defer { observation.cancel() }

    // when: present the page with animation
    presentingView.present(page, animated: true, completion: { completions.append("present") })

    // then: the slide down runs with the slide up
    let hostView = presentingView.subviews.last ?? presentingView
    expect(slideOffsets(of: hostView)) == [CGPoint(x: 0, y: 480), CGPoint(x: 0, y: -496)]

    // then: both complete, and the root view is shown
    expect(completions.sorted()).toEventually(beEqual(to: ["dismiss", "present"]))
    expect(presentingView.subviews) == [root]
    expect(page.superview) == nil
  }

  func test_dismiss_animated_presentedByObserver() {
    // given: a visible presenting view in a window, and a page that is presented again as it disappears
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let page = TestView()
    presentingView.present(page, animated: false, completion: nil)
    let pageRecorder = AppearanceRecorder(page)
    var completions: [String] = []
    let observation = page.viewAppearance.observe { appearance in
      if appearance == .viewWillDisappear {
        presentingView.present(page, animated: false, completion: { completions.append("present") })
      }
    }
    defer { observation.cancel() }

    // when: dismiss the page with animation
    presentingView.dismiss(animated: true, completion: { completions.append("dismiss") })

    // then: both complete in order, and the page is in place with no slide
    expect(completions) == ["dismiss", "present"]
    expect(page.isDescendant(of: presentingView)) == true
    expect(root.superview) == nil
    expect(slideOffsets(of: presentingView.subviews.last ?? presentingView)) == []
    expect(pageRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_dismiss_notAnimated_fromCompletion() {
    // given: a visible presenting view in a window that is presenting, dismissing and presenting a page
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let page = TestView()
    var completions: [Int] = []
    var rootAppearance: RouterViewItemAppearance?
    presentingView.present(page, animated: true, completion: {
      completions.append(1)
      presentingView.dismiss(animated: false, completion: {
        completions.append(4)
        rootAppearance = root.viewAppearance.value
      })
    })
    presentingView.dismiss(animated: true, completion: { completions.append(2) })

    // when: present it again without animation, and dismiss it from the completion of the first presentation
    presentingView.present(page, animated: false, completion: { completions.append(3) })

    // then: all complete in the order that they began, and the root view appeared by the last one
    expect(completions) == [1, 2, 3, 4]
    expect(rootAppearance) == .viewDidAppear
    expect(presentingView.subviews) == [root]
  }

  func test_dismiss_notAnimated_fromObserverOfEndingSlide() {
    // given: a visible presenting view in a window, with two slides of a page and another page on top
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let first = TestView()
    let second = TestView()
    var completions: [Int] = []
    presentingView.present(first, animated: true, completion: { completions.append(1) })
    presentingView.dismiss(animated: true, completion: { completions.append(2) })
    presentingView.present(second, animated: false, completion: nil)

    // given: an observer that dismisses the top page once the root view disappeared
    let observation = root.viewAppearance.observe { appearance in
      if appearance == .viewDidDisappear {
        presentingView.dismiss(animated: false, completion: { completions.append(4) })
      }
    }
    defer { observation.cancel() }

    // when: present the first page again, which ends its slides
    presentingView.present(first, animated: false, completion: { completions.append(3) })

    // then: all complete in the order that they began
    expect(completions) == [1, 2, 3, 4]
    expect(second.viewAppearance.value) == .viewDidAppear
    expect(first.superview) == nil
  }

  func test_present_notAnimated_fromObserverOfAnotherPage() {
    // given: a visible presenting view in a window, and a page that presents another page as it appears
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let first = TestView()
    let second = TestView()
    var completions: [String] = []
    var appearancesAtSecondCompletion: [RouterViewItemAppearance] = []
    let observation = first.viewAppearance.observe { appearance in
      if appearance == .viewWillAppear {
        presentingView.present(second, animated: false, completion: {
          completions.append("second")
          appearancesAtSecondCompletion = [root.viewAppearance.value, first.viewAppearance.value]
        })
      }
    }
    defer { observation.cancel() }

    // when: present the page
    presentingView.present(first, animated: false, completion: { completions.append("first") })

    // then: both complete in the order that they began, and the covered views disappeared by the last one
    expect(completions) == ["first", "second"]
    expect(appearancesAtSecondCompletion) == [.viewDidDisappear, .viewDidDisappear]
    expect(second.viewAppearance.value) == .viewDidAppear
    expect(presentingView.subviews.count) == 1
  }

  func test_present_notAnimated_whilePresentingAnotherPage() {
    // given: a visible presenting view in a window that is presenting a page
    let presentingView = makePresentingView(rootItem: TestView())
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let first = TestView()
    let firstRecorder = AppearanceRecorder(first)
    var completions: [String] = []
    presentingView.present(first, animated: true, completion: { completions.append("first") })

    // when: present another page without animation
    let second = TestView()
    presentingView.present(second, animated: false, completion: { completions.append("second") })

    // then: the second page covers the first one, which completes too
    expect(completions.first) == "second"
    expect(presentingView.subviews.count) == 1
    expect(second.isDescendant(of: presentingView)) == true
    expect(completions).toEventually(beEqual(to: ["second", "first"]))
    expect(firstRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_present_whileDismissing() {
    // given: a visible presenting view in a window that is dismissing a page
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    let first = TestView()
    presentingView.present(first, animated: false, completion: nil)
    let firstRecorder = AppearanceRecorder(first)
    var completedCount = 0
    presentingView.dismiss(animated: true, completion: { completedCount += 1 })

    // when: present another page
    let second = TestView()
    let secondRecorder = AppearanceRecorder(second)
    presentingView.present(second, animated: true, completion: { completedCount += 1 })

    // then: both pages can be seen, with the new one on top
    expect(presentingView.subviews.count) == 3
    expect(presentingView.subviews.first) === root
    expect(first.isDescendant(of: presentingView.subviews[1])) == true
    expect(second.isDescendant(of: presentingView.subviews[2])) == true

    // then: only the new page is left
    expect(completedCount).toEventually(beEqual(to: 2))
    expect(presentingView.subviews.count) == 1
    expect(second.isDescendant(of: presentingView)) == true
    expect(firstRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(secondRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  func test_dismiss_whileDismissing_order() throws {
    // given: a presenting view in a window that is dismissing a page
    let presentingView = makePresentingView(rootItem: TestView())
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.present(TestView(), animated: false, completion: nil)
    let leavingHostView = try presentingView.subviews.last.unwrap()
    presentingView.dismiss(animated: true, completion: nil)

    // given: two pages that are presented over it
    presentingView.present(TestView(), animated: false, completion: nil)
    let middleHostView = try presentingView.subviews.last.unwrap()
    presentingView.present(TestView(), animated: false, completion: nil)
    let topHostView = try presentingView.subviews.last.unwrap()
    expect(presentingView.subviews) == [leavingHostView, topHostView]

    // when: dismiss the top page
    presentingView.dismiss(animated: true, completion: nil)

    // then: the page below it comes back above the page that was dismissed before
    expect(presentingView.subviews) == [leavingHostView, middleHostView, topHostView]
  }

  func test_present_twice_animated() {
    // given: a presenting view in a window that is presenting a page
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    let first = TestView()
    var completedCount = 0
    presentingView.present(first, animated: true, completion: { completedCount += 1 })

    // when: present another page
    let second = TestView()
    presentingView.present(second, animated: true, completion: { completedCount += 1 })

    // then: all of them can be seen
    expect(presentingView.subviews.count) == 3

    // then: the covered ones are removed once the second page is in place
    expect(completedCount).toEventually(beEqual(to: 2))
    expect(presentingView.subviews.count) == 1
    expect(second.isDescendant(of: presentingView)) == true
  }

  func test_released_whilePresenting() {
    // given: a presenting view in a window that is presenting a page
    weak var weakPresentingView: PresentingView?
    var completedCount = 0
    autoreleasepool {
      let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
      let window = RouterTestWindow(view: container)
      let presentingView = makePresentingView(rootItem: TestView())
      weakPresentingView = presentingView
      container.addSubview(presentingView)
      presentingView.present(TestView(), animated: true, completion: { completedCount += 1 })

      // when: the presenting view goes away before the page is in place
      presentingView.removeFromSuperview()
      window.close()
    }

    // then: it completes once, and the presenting view is released
    expect(completedCount).toEventually(beEqual(to: 1))
    expect(weakPresentingView).toEventually(beNil())
  }

  // MARK: - Layout

  func test_layout() throws {
    // given: a presenting view in a window that presented a page
    let presentingView = makePresentingView(rootItem: TestView())
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    let page = TestView()
    presentingView.present(page, animated: false, completion: nil)
    presentingView.layoutIfNeeded()
    let hostView = try presentingView.subviews.last.unwrap()

    // when: the presenting view's size changes
    presentingView.frame = CGRect(x: 0, y: 0, width: 200, height: 300)
    presentingView.layoutIfNeeded()

    // then: the page fills it
    expect(page.convert(page.bounds, to: presentingView)) == CGRect(x: 0, y: 0, width: 200, height: 300)
    expect(hostView.unsafeLayer.shadowPath?.boundingBox) == CGRect(x: 0, y: 0, width: 200, height: 300)

    // when: the size changes while the page is being dismissed
    presentingView.dismiss(animated: true, completion: nil)
    presentingView.frame = CGRect(x: 0, y: 0, width: 400, height: 500)
    presentingView.layoutIfNeeded()

    // then: the page goes below the new size
    expect(hostView.frame) == CGRect(x: 0, y: 516, width: 400, height: 300)
  }

  func test_layout_beforeAppearance() {
    // given: a visible presenting view in a window
    let root = TestView()
    let presentingView = makePresentingView(rootItem: root)
    let window = RouterTestWindow(view: presentingView)
    defer { window.close() }
    presentingView.updateViewAppearance(to: .viewDidAppear)
    presentingView.layoutIfNeeded()

    for animated in [false, true] {
      // given: a page that records its size when it is about to appear
      let page = TestView()
      var pageSizes: [CGSize] = []
      let pageObservation = page.viewAppearance.observe { [weak page] appearance in
        if let page, appearance == .viewWillAppear {
          pageSizes.append(page.bounds.size)
        }
      }
      defer { pageObservation.cancel() }

      // when: present the page
      presentingView.present(page, animated: animated, completion: nil)

      // then: the page has its size by then
      expect(pageSizes) == [presentingView.bounds.size]

      // given: another page over it
      presentingView.present(TestView(), animated: false, completion: nil)
      expect(page.isDescendant(of: presentingView)) == false

      // when: the size changes while the page is covered, and the other page is dismissed
      presentingView.frame.size.height += 100
      presentingView.layoutIfNeeded()
      presentingView.dismiss(animated: animated, completion: nil)

      // then: the page that comes back has the new size by then
      expect(pageSizes.count) == 2
      expect(pageSizes.last) == presentingView.bounds.size

      presentingView.dismiss(animated: false, completion: nil)
    }
  }

  func test_layout_whilePresenting() throws {
    // given: a presenting view that is presenting a page
    let presentingView = makePresentingView(rootItem: TestView())
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    container.addSubview(presentingView)
    presentingView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    presentingView.present(TestView(), animated: true, completion: nil)
    let hostView = try presentingView.subviews.last.unwrap()
    expect(slideOffsets(of: hostView)) == [CGPoint(x: 0, y: 480)]

    // when: the presenting view's size changes
    for size in [CGSize(width: 400, height: 680), CGSize(width: 200, height: 100), CGSize(width: 200, height: 0)] {
      presentingView.frame.size = size
      presentingView.layoutIfNeeded()

      // then: the page gets the new size, and slides as far from the top edge as before
      expect(hostView.frame) == CGRect(origin: .zero, size: size)
      expect(slideOffsets(of: hostView)) == [CGPoint(x: 0, y: 480)]
    }
  }

  func test_layout_whileDismissing() throws {
    // given: a presenting view that is dismissing a page
    let presentingView = makePresentingView(rootItem: TestView())
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    defer { window.close() }
    container.addSubview(presentingView)
    presentingView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    let page = TestView()
    presentingView.present(page, animated: false, completion: nil)
    presentingView.layoutIfNeeded()
    let hostView = try presentingView.subviews.last.unwrap()
    presentingView.dismiss(animated: true, completion: nil)
    expect(slideOffsets(of: hostView)) == [CGPoint(x: 0, y: -496)]

    // when: the presenting view's size changes
    for size in [CGSize(width: 200, height: 100), CGSize(width: 200, height: 0), CGSize(width: 400, height: 680)] {
      presentingView.frame.size = size
      presentingView.layoutIfNeeded()

      // then: the page gets the new width but keeps its height, and slides as far from the bottom edge as before
      expect(hostView.frame) == CGRect(x: 0, y: size.height + 16, width: size.width, height: 480)
      expect(slideOffsets(of: hostView)) == [CGPoint(x: 0, y: -496)]
    }

    // when: present the page again
    presentingView.present(page, animated: true, completion: nil)

    // then: the page gets the new size, and its top edge continues from where it is
    expect(hostView.frame) == CGRect(x: 0, y: 0, width: 400, height: 680)
    expect(slideOffsets(of: hostView)) == [CGPoint(x: 0, y: -496), CGPoint(x: 0, y: 696)]
  }

  func test_cornerRadius() throws {
    // given: a presenting view with a corner radius that presented a page
    let presentingView = PresentingView(rootItem: TestView(), cornerRadius: 12)
    presentingView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    presentingView.present(TestView(), animated: false, completion: nil)
    presentingView.layoutIfNeeded()

    // then: the page has rounded corners and a shadow
    let hostView = try presentingView.subviews.last.unwrap()
    let clipLayer = try hostView.subviews.first.unwrap().unsafeLayer
    expect(clipLayer.cornerRadius) == 12
    expect(clipLayer.masksToBounds) == true
    expect(hostView.unsafeLayer.shadowOpacity) == 0.3
    expect(hostView.unsafeLayer.shadowRadius) == 8
    expect(hostView.unsafeLayer.masksToBounds) == false
  }

  // MARK: - Appearance

  func test_viewAppearance_hidden() {
    // given: a hidden presenting view
    let presentingView = makePresentingView(rootItem: TestView())
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)

    // when: present a page
    presentingView.present(page, animated: false, completion: nil)

    // then: the page gets nothing
    expect(pageRecorder.events) == []

    // when: the presenting view appears
    presentingView.updateViewAppearance(to: .viewDidAppear)

    // then: the page appears
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear]
  }

  // MARK: - Router

  func test_router() throws {
    // given: a router in a window that uses the presenting view
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(hostingView: hostingView, viewFactory: Factory(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let rootRecorder = AppearanceRecorder(root)
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)

    // when: present a page with animation
    clock.advancePastDebounce()
    router.present(page, animated: true)

    // then: the presenting view shows it
    expect(pageRecorder.events).toEventually(beEqual(to: [.viewWillAppear, .viewDidAppear]))
    expect(rootRecorder.events) == [.viewWillDisappear, .viewDidDisappear]
    expect(hostingView.subviews.first is PresentingView) == true
    expect(root.superview) == nil

    // when: dismiss it with animation
    clock.advancePastDebounce()
    router.dismiss(animated: true)

    // then: the root view is back in the hosting view
    expect(rootRecorder.events).toEventually(beEqual(to: [.viewWillDisappear, .viewDidDisappear, .viewWillAppear, .viewDidAppear]))
    expect(hostingView.subviews).toEventually(beEqual(to: [root]))
    expect(root.frame) == hostingView.bounds
    expect(pageRecorder.events) == [.viewWillAppear, .viewDidAppear, .viewWillDisappear, .viewDidDisappear]
  }

  func test_router_dismissWhilePresenting() {
    // given: a router in a window that is presenting a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(hostingView: hostingView, viewFactory: Factory(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let rootRecorder = AppearanceRecorder(root)
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)
    clock.advancePastDebounce()
    router.present(page, animated: true)

    // when: dismiss it before it's in place
    clock.advancePastDebounce()
    expect(router.dismiss(animated: true)) == true

    // then: the root view is back in the hosting view, and the page never appeared
    expect(hostingView.subviews).toEventually(beEqual(to: [root]))
    expect(root.frame) == hostingView.bounds
    expect(page.superview) == nil
    expect(pageRecorder.events) == [.viewWillAppear, .viewWillDisappear, .viewDidDisappear]
    expect(rootRecorder.events) == [.viewWillDisappear, .viewWillAppear, .viewDidAppear]
  }

  func test_router_presentWhileDismissing() {
    // given: a router in a window that is dismissing a page
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(hostingView: hostingView, viewFactory: Factory(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    clock.advancePastDebounce()
    router.present(TestView(), animated: false)
    let presentingView = hostingView.subviews.first
    clock.advancePastDebounce()
    router.dismiss(animated: true)

    // when: present another page
    let page = TestView()
    let pageRecorder = AppearanceRecorder(page)
    clock.advancePastDebounce()
    expect(router.present(page, animated: true)) == true

    // then: the same presenting view shows it
    expect(pageRecorder.events).toEventually(beEqual(to: [.viewWillAppear, .viewDidAppear]))
    expect(hostingView.subviews) == [presentingView].compactMap { $0 }
    expect(page.isDescendant(of: hostingView)) == true
    expect(root.superview) == nil

    // when: dismiss it
    clock.advancePastDebounce()
    router.dismiss(animated: false)

    // then: the root view is back in the hosting view
    expect(hostingView.subviews) == [root]
    expect(root.viewAppearance.value) == .viewDidAppear
  }

  func test_router_fromViewDidAppear() {
    // given: a router in a window, a page that presents another one once it appeared, and then dismisses itself
    let clock = DebounceClock()
    defer { clock.reset() }
    let hostingView = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: hostingView)
    defer { window.close() }
    let router = Router(hostingView: hostingView, viewFactory: Factory(), appearanceSource: MockAppearanceSource(.viewDidAppear))
    let root = TestView()
    router.start(rootView: root)
    let first = TestView()
    let second = TestView()
    var results: [Bool] = []
    let firstObservation = first.viewAppearance.observe { appearance in
      if appearance == .viewDidAppear {
        clock.advancePastDebounce()
        results.append(results.isEmpty ? router.present(second, animated: true) : router.dismiss(animated: true))
      }
    }
    defer { firstObservation.cancel() }

    // given: the other page dismisses itself once it appeared
    let secondObservation = second.viewAppearance.observe { appearance in
      if appearance == .viewDidAppear {
        clock.advancePastDebounce()
        results.append(router.dismiss(animated: true))
      }
    }
    defer { secondObservation.cancel() }

    // when: present the page
    clock.advancePastDebounce()
    router.present(first, animated: true)

    // then: every call is accepted, and the root view is back in the hosting view
    expect(hostingView.subviews).toEventually(beEqual(to: [root]), timeout: 5)
    expect(results) == [true, true, true]
    expect(root.viewAppearance.value) == .viewDidAppear
    expect(first.viewAppearance.value) == .viewDidDisappear
    expect(second.viewAppearance.value) == .viewDidDisappear
  }

  // MARK: - Helpers

  private struct Factory: RouterViewFactory {

    func makePresentingView(rootItem: RouterViewItemType) -> PresentingViewType {
      PresentingView(rootItem: rootItem)
    }

    func makeNavigationView(rootItem: NavigationViewItemType) -> NavigationViewType {
      MockRouterViewFactory().makeNavigationView(rootItem: rootItem)
    }
  }

  /// The offsets that a page's slides start from, in the order that they began.
  ///
  /// - Parameter hostView: The view that slides.
  /// - Returns: The offsets.
  private func slideOffsets(of hostView: View) -> [CGPoint] {
    (hostView.unsafeLayer.animationKeys() ?? []).compactMap { key in
      guard let animation = hostView.unsafeLayer.animation(forKey: key) as? CABasicAnimation, animation.keyPath == "position" else {
        return nil
      }
      return animation.fromValue as? CGPoint
    }
  }

  private func makePresentingView(rootItem: RouterViewItemType) -> PresentingView {
    let presentingView = PresentingView(rootItem: rootItem)
    presentingView.frame = CGRect(x: 0, y: 0, width: 320, height: 480)
    return presentingView
  }
}
