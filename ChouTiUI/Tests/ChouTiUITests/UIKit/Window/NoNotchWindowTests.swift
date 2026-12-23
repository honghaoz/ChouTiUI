//
//  NoNotchWindowTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/5/26.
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

import ChouTiTest

@testable import ChouTiUI

class NoNotchWindowTests: XCTestCase {

  // MARK: - Corner Radius

  func test_cornerRadius() {
    // given: the simulator's phone
    // then: the window takes the radius for it
    expect(NoNotchWindow.cornerRadius) == NoNotchWindow.cornerRadius(
      idiom: UIDevice.current.userInterfaceIdiom,
      displayCornerRadius: UIScreen.main.displayCornerRadius
    )
  }

  func test_cornerRadius_devices() {
    // a phone with round screen corners gets small round corners, one with square screen corners almost square ones
    expect(NoNotchWindow.cornerRadius(idiom: .phone, displayCornerRadius: 55)) == 12
    expect(NoNotchWindow.cornerRadius(idiom: .phone, displayCornerRadius: 0)) == 4

    // an iPad gets the same corners as a phone
    expect(NoNotchWindow.cornerRadius(idiom: .pad, displayCornerRadius: 30)) == 12
    expect(NoNotchWindow.cornerRadius(idiom: .pad, displayCornerRadius: 0)) == 4

    // other devices have square corners
    expect(NoNotchWindow.cornerRadius(idiom: .tv, displayCornerRadius: 10)) == 0
  }

  // MARK: - Frame

  func test_frame_portrait() {
    // given: a phone with a notch, in portrait
    // then: the window sits below the notch and keeps a gap from the round corners at the phone's bottom edge
    expect(frame(orientation: .portrait)) == CGRect(x: 0, y: 62, width: 402, height: 759)
    expect(frame(orientation: .portraitUpsideDown)) == CGRect(x: 0, y: 62, width: 402, height: 759)
  }

  func test_frame_landscape() {
    // given: the phone in landscape
    // then: the window is clear of the notch on one side, keeps the gap at the phone's bottom edge, and keeps its size
    expect(frame(orientation: .landscapeLeft)) == CGRect(x: 53, y: 0, width: 759, height: 402)
    expect(frame(orientation: .landscapeRight)) == CGRect(x: 62, y: 0, width: 759, height: 402)
  }

  func test_frame_unknownOrientation() {
    // given: an orientation that isn't known yet
    // then: the window fits in the safe area
    let frame = NoNotchWindow.frame(
      sceneBounds: CGRect(x: 0, y: 0, width: 402, height: 874),
      safeAreaInsets: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0),
      statusBarHeight: 62,
      orientation: .unknown,
      idiom: .phone,
      displayCornerRadius: 62
    )
    expect(frame) == CGRect(x: 0, y: 62, width: 402, height: 778)
  }

  func test_frame_squareCorners() {
    // given: a phone with square screen corners and no notch
    // then: the window sits below the status bar, with no gap at the bottom or the sides
    let portrait = NoNotchWindow.frame(
      sceneBounds: CGRect(x: 0, y: 0, width: 375, height: 667),
      safeAreaInsets: UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0),
      statusBarHeight: 20,
      orientation: .portrait,
      idiom: .phone,
      displayCornerRadius: 0
    )
    expect(portrait) == CGRect(x: 0, y: 20, width: 375, height: 647)
    let landscape = NoNotchWindow.frame(
      sceneBounds: CGRect(x: 0, y: 0, width: 667, height: 375),
      safeAreaInsets: .zero,
      statusBarHeight: 0,
      orientation: .landscapeLeft,
      idiom: .phone,
      displayCornerRadius: 0
    )
    expect(landscape) == CGRect(x: 0, y: 0, width: 667, height: 375)
  }

  func test_frame_pad_fullScreen() {
    // given: an iPad app in full screen, under the status bar
    // then: the window sits below the status bar and fills the rest of the scene, under the home indicator
    let frame = NoNotchWindow.frame(
      sceneBounds: CGRect(x: 0, y: 0, width: 834, height: 1210),
      safeAreaInsets: UIEdgeInsets(top: 32, left: 0, bottom: 20, right: 0),
      statusBarHeight: 32,
      orientation: .portrait,
      idiom: .pad,
      displayCornerRadius: 18
    )
    expect(frame) == CGRect(x: 0, y: 32, width: 834, height: 1178)
  }

  func test_frame_pad_floating() {
    // given: an iPad app in a floating window, away from the status bar
    // then: the window fills the scene
    let frame = NoNotchWindow.frame(
      sceneBounds: CGRect(x: 0, y: 0, width: 474, height: 825),
      safeAreaInsets: UIEdgeInsets(top: 10, left: 0, bottom: 10, right: 0),
      statusBarHeight: 0,
      orientation: .portrait,
      idiom: .pad,
      displayCornerRadius: 18
    )
    expect(frame) == CGRect(x: 0, y: 0, width: 474, height: 825)
  }

  // MARK: - Status Bar Height

  func test_statusBarHeight_sceneAtTop() {
    // given: a scene at the top of the screen, such as a full-screen app
    // then: the status bar is over it
    let height = NoNotchWindow.statusBarHeight(
      sceneFrameInScreen: CGRect(x: 0, y: 0, width: 834, height: 1210),
      statusBarFrame: CGRect(x: 0, y: 0, width: 834, height: 32)
    )
    expect(height) == 32
  }

  func test_statusBarHeight_sceneBelowTop() {
    // given: a floating window away from the top of the screen, which still reports a status bar frame
    // then: the status bar isn't over it
    let height = NoNotchWindow.statusBarHeight(
      sceneFrameInScreen: CGRect(x: 180, y: 135, width: 474, height: 825),
      statusBarFrame: CGRect(x: 0, y: 0, width: 474, height: 32)
    )
    expect(height) == 0
  }

  func test_statusBarHeight_sceneUnderPartOfStatusBar() {
    // given: a scene whose top is under part of the status bar
    // then: only the part over the scene counts
    let height = NoNotchWindow.statusBarHeight(
      sceneFrameInScreen: CGRect(x: 180, y: 12, width: 474, height: 825),
      statusBarFrame: CGRect(x: 0, y: 0, width: 474, height: 32)
    )
    expect(height) == 20
  }

  func test_statusBarHeight_hidden() {
    // given: a scene at the top of the screen with the status bar hidden, or with no status bar manager
    // then: there's no status bar over it
    let frame = CGRect(x: 0, y: 0, width: 834, height: 1210)
    expect(NoNotchWindow.statusBarHeight(sceneFrameInScreen: frame, statusBarFrame: .zero)) == 0
    expect(NoNotchWindow.statusBarHeight(sceneFrameInScreen: frame, statusBarFrame: nil)) == 0
  }

  // MARK: - Top Edge Effect

  func test_topEdgeEffect_scrollView() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("needs top edge effects")
    }

    // given: a scroll view, whose top effect shows by default
    let window = try NoNotchWindow(windowScene: makeWindowScene())
    let scrollView = UIScrollView()
    expect(scrollView.topEdgeEffect.isHidden) == false

    // when: the scroll view is in the window as the window shows
    show(window, with: scrollView)

    // then: only its top effect is hidden
    expect(scrollView.topEdgeEffect.isHidden) == true
    expect(scrollView.leftEdgeEffect.isHidden) == false
    expect(scrollView.bottomEdgeEffect.isHidden) == false
    expect(scrollView.rightEdgeEffect.isHidden) == false
  }

  func test_topEdgeEffect_textView() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("needs top edge effects")
    }

    // given: a text view
    let window = try NoNotchWindow(windowScene: makeWindowScene())
    let textView = UITextView()

    // when: the text view is in the window as the window shows
    show(window, with: textView)

    // then: its top effect is hidden
    expect(textView.topEdgeEffect.isHidden) == true
  }

  func test_topEdgeEffect_viewAddedToShownWindow() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("needs top edge effects")
    }

    // given: a window on screen
    let window = try NoNotchWindow(windowScene: makeWindowScene())
    show(window)

    // when: a scroll view is added deep in its views
    let containerView = UIView()
    let scrollView = UIScrollView()
    containerView.addSubview(scrollView)
    window.rootViewController?.view.addSubview(containerView)
    window.layoutIfNeeded()

    // then: its top effect is hidden
    expect(scrollView.topEdgeEffect.isHidden) == true
  }

  func test_topEdgeEffect_viewBesideRootView() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("needs top edge effects")
    }

    // given: a window on screen, and a page with a scroll view
    let window = try NoNotchWindow(windowScene: makeWindowScene())
    show(window)
    let page = UIView()
    let scrollView = UIScrollView()
    page.addSubview(scrollView)

    // when: the page is added to the window beside the root view, where UIKit puts a presented page. The test presents
    // no page itself, since UIKit doesn't finish a presentation without an app.
    window.addSubview(page)
    window.layoutIfNeeded()

    // then: the top effect of its scroll view is hidden
    expect(scrollView.topEdgeEffect.isHidden) == true
  }

  func test_topEdgeEffect_windowSubclass() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("needs top edge effects")
    }

    // given: a window of a subclass
    final class CustomWindow: NoNotchWindow {}
    let window = try CustomWindow(windowScene: makeWindowScene())
    let scrollView = UIScrollView()

    // when: the scroll view is in the window as the window shows
    show(window, with: scrollView)

    // then: its top effect is hidden
    expect(scrollView.topEdgeEffect.isHidden) == true
  }

  func test_topEdgeEffect_manyWindows() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("needs top edge effects")
    }

    // given: a scroll view that counts the uses of its top effect
    final class CountingScrollView: UIScrollView {

      private(set) var topEdgeEffectUseCount = 0

      override var topEdgeEffect: UIScrollEdgeEffect {
        topEdgeEffectUseCount += 1
        return super.topEdgeEffect
      }
    }
    let scrollView = CountingScrollView()

    // when: the scroll view is in a window that isn't the first one made
    _ = try NoNotchWindow(windowScene: makeWindowScene())
    let window = try NoNotchWindow(windowScene: makeWindowScene())
    show(window, with: scrollView)

    // then: the window hides the effect once
    expect(scrollView.topEdgeEffectUseCount) == 1
    expect(scrollView.topEdgeEffect.isHidden) == true
  }

  func test_topEdgeEffect_ordinaryWindow() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("needs top edge effects")
    }

    // given: a window that isn't a NoNotchWindow, while the app has a NoNotchWindow too
    let noNotchWindow = try NoNotchWindow(windowScene: makeWindowScene())
    show(noNotchWindow)
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
    let scrollView = UIScrollView()

    // when: the scroll view is in that window as the window shows
    show(window, with: scrollView)

    // then: its top effect stays
    expect(scrollView.topEdgeEffect.isHidden) == false
  }

  // MARK: - Helpers

  /// Returns the window's frame on a phone with a notch, with the safe area that the phone has in an orientation.
  private func frame(orientation: UIInterfaceOrientation) -> CGRect {
    let isPortrait = orientation.isPortrait
    return NoNotchWindow.frame(
      sceneBounds: isPortrait ? CGRect(x: 0, y: 0, width: 402, height: 874) : CGRect(x: 0, y: 0, width: 874, height: 402),
      safeAreaInsets: isPortrait ?
        UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0) :
        UIEdgeInsets(top: 0, left: 62, bottom: 21, right: 62),
      statusBarHeight: isPortrait ? 62 : 0,
      orientation: orientation,
      idiom: .phone,
      displayCornerRadius: 62
    )
  }

  /// Returns the screen's window scene.
  private func makeWindowScene() throws -> UIWindowScene {
    // the test runner has no app to connect a scene, but a window made with a frame comes with the screen's scene
    let window = UIWindow(frame: .zero)
    return try window.windowScene.unwrap()
  }

  /// Shows a window until the test ends.
  ///
  /// - Parameters:
  ///   - window: The window to show.
  ///   - view: A view to add to the window's root view before the window shows.
  private func show(_ window: UIWindow, with view: UIView? = nil) {
    let viewController = UIViewController()
    if let view {
      viewController.view.addSubview(view)
    }
    window.rootViewController = viewController
    window.isHidden = false
    window.layoutIfNeeded()
    addTeardownBlock { @MainActor in
      window.isHidden = true
    }
  }
}

#endif
