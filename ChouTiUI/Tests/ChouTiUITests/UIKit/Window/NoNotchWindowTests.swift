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

    // an iPad follows its screen
    expect(NoNotchWindow.cornerRadius(idiom: .pad, displayCornerRadius: 18)) == 18
    expect(NoNotchWindow.cornerRadius(idiom: .pad, displayCornerRadius: 0)) == 0

    // other devices have square corners
    expect(NoNotchWindow.cornerRadius(idiom: .tv, displayCornerRadius: 10)) == 0
  }

  // MARK: - Frame

  func test_frame_portrait() {
    // given: a phone with a notch, in portrait
    // then: the window sits below the notch and keeps a gap from the round corners at the home indicator
    expect(frame(orientation: .portrait)) == CGRect(x: 0, y: 62, width: 402, height: 759)
    expect(frame(orientation: .portraitUpsideDown)) == CGRect(x: 0, y: 62, width: 402, height: 759)
  }

  func test_frame_landscape() {
    // given: the phone in landscape
    // then: the window is clear of the notch on one side, keeps the gap on the home indicator's side, and keeps its size
    expect(frame(orientation: .landscapeLeft)) == CGRect(x: 53, y: 0, width: 759, height: 402)
    expect(frame(orientation: .landscapeRight)) == CGRect(x: 62, y: 0, width: 759, height: 402)
  }

  func test_frame_unknownOrientation() {
    // given: an orientation that isn't known yet
    // then: the window fits in the safe area
    let frame = NoNotchWindow.frame(
      screenBounds: CGRect(x: 0, y: 0, width: 402, height: 874),
      safeAreaInsets: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0),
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
      screenBounds: CGRect(x: 0, y: 0, width: 375, height: 667),
      safeAreaInsets: UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0),
      orientation: .portrait,
      idiom: .phone,
      displayCornerRadius: 0
    )
    expect(portrait) == CGRect(x: 0, y: 20, width: 375, height: 647)
    let landscape = NoNotchWindow.frame(
      screenBounds: CGRect(x: 0, y: 0, width: 667, height: 375),
      safeAreaInsets: .zero,
      orientation: .landscapeLeft,
      idiom: .phone,
      displayCornerRadius: 0
    )
    expect(landscape) == CGRect(x: 0, y: 0, width: 667, height: 375)
  }

  func test_frame_pad() {
    // given: an iPad
    // then: the window fits in the safe area
    let frame = NoNotchWindow.frame(
      screenBounds: CGRect(x: 0, y: 0, width: 834, height: 1194),
      safeAreaInsets: UIEdgeInsets(top: 24, left: 0, bottom: 20, right: 0),
      orientation: .portrait,
      idiom: .pad,
      displayCornerRadius: 18
    )
    expect(frame) == CGRect(x: 0, y: 24, width: 834, height: 1150)
  }

  /// Returns the window's frame on a phone with a notch, with the safe area that the phone has in an orientation.
  private func frame(orientation: UIInterfaceOrientation) -> CGRect {
    let isPortrait = orientation.isPortrait
    return NoNotchWindow.frame(
      screenBounds: isPortrait ? CGRect(x: 0, y: 0, width: 402, height: 874) : CGRect(x: 0, y: 0, width: 874, height: 402),
      safeAreaInsets: isPortrait ?
        UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0) :
        UIEdgeInsets(top: 0, left: 62, bottom: 21, right: 62),
      orientation: orientation,
      idiom: .phone,
      displayCornerRadius: 62
    )
  }
}

#endif
