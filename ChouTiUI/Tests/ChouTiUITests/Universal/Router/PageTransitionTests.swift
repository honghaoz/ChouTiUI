//
//  PageTransitionTests.swift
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

import QuartzCore

import ComposeUI
@testable import ChouTi

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class PageTransitionTests: XCTestCase {

  // MARK: - Slide

  func test_slide() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let position = layer.position

    // when: slide it from the left
    PageTransition.slide(layer, from: CGPoint(x: -30, y: 0))

    // then: a spring brings it to where it is
    expect(layer.position) == position
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.keyPath) == "position"
    expect(slide.fromValue as? CGPoint) == CGPoint(x: -30, y: 0)
    expect(slide.toValue as? CGPoint) == .zero
    expect(slide.isAdditive) == true
    expect(slide.duration) == PageTransition.slideDuration
    expect(slide.delegate) == nil
  }

  func test_slide_addsUp() throws {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: -30, y: 0))

    // when: slide it again
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: 10, y: 0))

    // then: both slides run
    let offsets = try view.unsafeLayer.animationKeys().unwrap().map { (view.unsafeLayer.animation(forKey: $0) as? CABasicAnimation)?.fromValue as? CGPoint }
    expect(offsets) == [CGPoint(x: -30, y: 0), CGPoint(x: 10, y: 0)]
  }

  func test_slide_end() {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    var endCount = 0

    // when: slide it
    PageTransition.slide(view.unsafeLayer, from: CGPoint(x: -30, y: 0), key: "key", end: { endCount += 1 })

    // then: the block is called once the slide ends
    expect(view.unsafeLayer.animationKeys()) == ["key"]
    expect(endCount) == 0
    expect(endCount).toEventually(beEqual(to: 1))
    expect(view.unsafeLayer.animationKeys()) == nil
  }

  func test_slideAway() throws {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    let position = layer.position

    // when: slide it away to the right
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0))

    // then: it stays where it is itself, and animations keep it away, starting from where it is
    expect(layer.position) == position
    let away = try (layer.animation(forKey: "page-transition-away") as? CABasicAnimation).unwrap()
    expect(away.fromValue as? CGPoint) == CGPoint(x: 30, y: 0)
    expect(away.toValue as? CGPoint) == CGPoint(x: 30, y: 0)
    expect(away.isAdditive) == true
    expect(away.duration) == .infinity
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.fromValue as? CGPoint) == CGPoint(x: -30, y: 0)
    expect(slide.toValue as? CGPoint) == .zero
  }

  func test_slideAway_comesBack() throws {
    // given: a view in a window that slides away
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slideAway(layer, to: CGPoint(x: 30, y: 0))

    // when: slide it to where it is
    PageTransition.slide(layer, from: CGPoint(x: 50, y: 0))

    // then: nothing keeps it away, and the slides add up
    expect(layer.animation(forKey: "page-transition-away")) == nil
    expect(try slideOffsets(of: layer)) == [-30, 50]

    // when: slide it away again
    PageTransition.slideAway(layer, to: CGPoint(x: 40, y: 0))

    // then: it's kept away there, and the slides add up
    expect((layer.animation(forKey: "page-transition-away") as? CABasicAnimation)?.toValue as? CGPoint) == CGPoint(x: 40, y: 0)
    expect(try slideOffsets(of: layer)) == [-30, 50, -40]
  }

  func test_slideAway_end() {
    // given: a view in a window
    let (view, window) = makeView()
    defer { window.close() }
    var endCount = 0

    // when: slide it away
    PageTransition.slideAway(view.unsafeLayer, to: CGPoint(x: 30, y: 0), end: { endCount += 1 })

    // then: the block is called once the slide ends, and the view is still away
    expect(endCount) == 0
    expect(endCount).toEventually(beEqual(to: 1))
    expect(view.unsafeLayer.animationKeys()) == ["page-transition-away"]
  }

  // MARK: - Fade

  func test_fade() throws {
    // given: a layer
    let layer = CALayer()

    // when: fade it in after a delay
    PageTransition.fade(layer, from: 0.25, to: 0.75, delay: 1, duration: 3, curve: .easeOut)

    // then: it waits, and then fades
    expect(layer.opacity) == 0.75
    let fade = try (layer.animation(forKey: "opacity") as? CAKeyframeAnimation).unwrap()
    expect(fade.keyPath) == "opacity"
    expect(fade.values as? [Float]) == [0.25, 0.25, 0.75]
    expect(fade.keyTimes) == [0, 0.25, 1]
    expect(fade.timingFunctions) == [CAMediaTimingFunction(name: .linear), CAMediaTimingFunction(name: .easeOut)]
    expect(fade.duration) == 4
  }

  func test_fade_shadow() throws {
    // given: a layer with a shadow
    let layer = CALayer()
    layer.shadowOpacity = 0.5

    // when: fade the shadow out
    PageTransition.fade(layer, opacity: \.shadowOpacity, to: 0, duration: 1, curve: .linear)

    // then: it fades from how visible it is, without a wait
    expect(layer.shadowOpacity) == 0
    expect(layer.opacity) == 1
    let fade = try (layer.animation(forKey: "shadowOpacity") as? CAKeyframeAnimation).unwrap()
    expect(fade.values as? [Float]) == [0.5, 0.5, 0]
    expect(fade.keyTimes) == [0, 0, 1]
    expect(fade.duration) == 1

    // when: stop the fade
    PageTransition.stopFade(layer, opacity: \.shadowOpacity)

    // then: it's gone
    expect(layer.animationKeys()) == nil
  }

  func test_fade_turnsAround() throws {
    // given: a view in a window that is partly faded in
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.fade(layer, from: 0.25, to: 1, delay: 60, duration: 1, curve: .easeOut)
    CATransaction.flush()

    // when: fade it out
    PageTransition.fade(layer, to: 0, duration: 1, curve: .easeOut)

    // then: it fades from what it shows
    expect(layer.animationKeys()) == ["opacity"]
    expect((layer.animation(forKey: "opacity") as? CAKeyframeAnimation)?.values as? [Float]) == [0.25, 0.25, 0]
  }

  // MARK: - Begin

  func test_beginTogether() throws {
    // given: two views in a window
    let (view, window) = makeView()
    defer { window.close() }
    let otherView = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    try view.superview.unwrap().addSubview(otherView)

    // when: one fades after a delay, and the other slides after the main thread was busy
    let startTime = CACurrentMediaTime()
    PageTransition.fade(view.unsafeLayer, from: 0, to: 1, delay: 1, duration: 1, curve: .easeOut)
    Thread.sleep(forTimeInterval: 0.1)
    PageTransition.slide(otherView.unsafeLayer, from: CGPoint(x: -30, y: 0))
    CATransaction.flush()

    // then: they begin together, once they are on screen
    let fade = try view.unsafeLayer.animation(forKey: "opacity").unwrap()
    let slide = try otherView.unsafeLayer.animation(forKey: "position").unwrap()
    expect(view.unsafeLayer.convertTime(fade.beginTime, to: nil)) == otherView.unsafeLayer.convertTime(slide.beginTime, to: nil)
    expect(view.unsafeLayer.convertTime(fade.beginTime, to: nil) - startTime) >= 0.1
  }

  // MARK: - Helpers

  private func makeView() -> (view: BaseView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    container.addSubview(view)
    return (view, window)
  }

  /// The horizontal offsets that the slides of a layer begin from, in the order that they began.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The offsets.
  private func slideOffsets(of layer: CALayer) throws -> [CGFloat] {
    try layer.animationKeys().unwrap().compactMap { layer.animation(forKey: $0) as? CASpringAnimation }.map { try ($0.fromValue as? CGPoint).unwrap().x }
  }
}
