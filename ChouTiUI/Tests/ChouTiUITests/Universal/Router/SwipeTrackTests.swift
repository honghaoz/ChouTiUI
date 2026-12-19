//
//  SwipeTrackTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/16/26.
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

@testable import ChouTiUI

@MainActor
class SwipeTrackTests: XCTestCase {

  // MARK: - Line

  func test_line() {
    // given: a line that is caught halfway between its start and its middle
    let line = SwipeTrack.Line(start: 0, caught: 25, end: 100)

    // then: it bends where it was caught
    expectValue(line.value(at: 0, caughtAt: 0.25), 0, 100)
    expectValue(line.value(at: 0.125, caughtAt: 0.25), 12.5, 100)
    expectValue(line.value(at: 0.25, caughtAt: 0.25), 25, 100)
    expectValue(line.value(at: 1, caughtAt: 0.25), 100, 100)
  }

  func test_line_caughtAway() {
    // given: a line that is caught away from its straight path
    let line = SwipeTrack.Line(start: 0, caught: 50, end: 100)

    // then: it goes through where it was caught
    expectValue(line.value(at: 0, caughtAt: 0.25), 0, 200)
    expectValue(line.value(at: 0.25, caughtAt: 0.25), 50, 200 / 3)
    expectValue(line.value(at: 1, caughtAt: 0.25), 100, 200 / 3)
  }

  func test_line_caughtBeforeStart() {
    // given: a line that is caught before its start
    let line = SwipeTrack.Line(start: 10, caught: 0, end: 110)

    // then: it goes from where it was caught to its end
    expectValue(line.value(at: -0.1, caughtAt: -0.1), 0, 100)
    expectValue(line.value(at: 0, caughtAt: -0.1), 10, 100)
  }

  func test_line_caughtBeforeStart_away() {
    // given: a line that is caught before its start, away from its straight path, such as a fade on its way in
    let line = SwipeTrack.Line(start: 1, caught: 0.5, end: 0)

    // then: it goes through its start, and from there to its end
    expectValue(line.value(at: -0.1, caughtAt: -0.1), 0.5, 5)
    expectValue(line.value(at: -0.05, caughtAt: -0.1), 0.75, 5)
    expectValue(line.value(at: 0, caughtAt: -0.1), 1, -1)
    expectValue(line.value(at: 0.5, caughtAt: -0.1), 0.5, -1)
  }

  func test_line_caughtAtEnd() {
    // given: a line that is caught at its end
    let line = SwipeTrack.Line(start: 0, caught: 100, end: 100)

    // then: it stays there
    expectValue(line.value(at: 1, caughtAt: 1), 100, 0)
    expectValue(line.value(at: 0.5, caughtAt: 1), 50, 100)
  }

  // MARK: - Track

  func test_catching() throws {
    // given: a view in a window that slides and fades in
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slide(layer, from: CGPoint(x: -100, y: 0))
    layer.disableActions(for: "opacity") {
      layer.opacity = 0
    }
    PageTransition.fade(layer, to: 1, duration: 1, curve: .linear)

    // when: catch it for a transition that brings it in from the left
    let x = layer.position.x
    let track = SwipeTrack.catching(layer, x: (start: x - 200, end: x), opacity: (start: 0, end: 1))

    // then: it shows where it is, without animations
    expect(track.layer) === layer
    expect(track.x?.start) == x - 200
    expect(track.x?.caught) == x - 100
    expect(track.x?.end) == x
    expect(layer.position.x) == x - 100
    expect(layer.opacity) == 0
    expect(layer.animationKeys()) == nil

    // when: move it on
    track.apply(0.75, caughtAt: 0.5)

    // then: it shows there, without animations
    expect(layer.position.x) == x - 50
    expect(layer.opacity) == 0.5
    expect(layer.animationKeys()) == nil

    // when: let go of it as the progress goes up
    track.letGo(at: 0.75, caughtAt: 0.5, velocity: 2)

    // then: it's where the transition ends
    expect(layer.position.x) == x
    expect(layer.opacity) == 1

    // when: release it
    track.release()

    // then: it slides on from where it shows, as fast as it moved, and fades on in
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.fromValue as? CGPoint) == CGPoint(x: -50, y: 0)
    expect(slide.initialVelocity).to(beApproximatelyEqual(to: 400 * 50 / 2500.0, within: 1e-9))
    expect(layer.animation(forKey: "page-transition-away")) == nil
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.fromValue as? Float) == 0.5
    expect(fade.toValue as? Float) == 1
  }

  func test_catching_opacityOnly() throws {
    // given: a view in a window that slides and fades out
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slide(layer, from: CGPoint(x: 100, y: 0))
    PageTransition.fade(layer, to: 0, duration: 1, curve: .linear)

    // when: catch its opacity
    let track = SwipeTrack.catching(layer, opacity: (start: 1, end: 0))

    // then: it keeps sliding
    expect(track.x == nil) == true
    expect(layer.opacity) == 1
    expect(layer.animationKeys()) == ["position"]

    // when: move it, let go of it, and release it
    track.apply(0.5, caughtAt: 0)
    expect(layer.opacity) == 0.5
    track.letGo(at: 0.5, caughtAt: 0, velocity: 1)
    track.release()

    // then: it fades on out from where it shows
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.fromValue as? Float) == 0.5
    expect(fade.toValue as? Float) == 0
  }

  func test_relayout_leaving() throws {
    // given: a view in a window that slides away, caught for a transition that takes it away
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    layer.position = CGPoint(x: 40, y: 20)
    PageTransition.slideAway(layer, to: CGPoint(x: 100, y: 0))
    var track = SwipeTrack.catching(layer, x: (40, 140), restsAway: true)

    // when: a layout moves it, and makes its way away shorter
    layer.position.x = 60
    track.relayout(SwipeTrack.Layout(layer: layer, x: (60, 120)))
    track.apply(0.5, caughtAt: 0)

    // then: it shows on the new way
    expect(layer.position.x) == 90

    // when: let go of it, and release it
    track.letGo(at: 0.5, caughtAt: 0, velocity: 0)
    track.release()

    // then: it's back where it is, and rests away where the new layout has it
    expect(layer.position.x) == 60
    let away = try (layer.animation(forKey: "page-transition-away") as? CABasicAnimation).unwrap()
    expect(away.toValue as? CGPoint) == CGPoint(x: 60, y: 0)
  }

  func test_init() {
    // given: a layer
    let layer = CALayer()
    var releaseCount = 0

    // when: make a track that releases with a block, and move it
    let track = SwipeTrack(layer: layer, y: 10, x: nil, opacity: nil, release: { _ in releaseCount += 1 })
    track.apply(0.5, caughtAt: 0)
    track.letGo(at: 0.5, caughtAt: 0, velocity: 1)
    track.release()

    // then: moving it changes nothing, and releasing it calls the block
    expect(layer.animationKeys()) == nil
    expect(releaseCount) == 1
  }

  // MARK: - Helpers

  /// Expects a value of a line, and its rate.
  ///
  /// - Parameters:
  ///   - result: The value and the rate.
  ///   - value: The expected value.
  ///   - rate: The expected rate.
  private func expectValue(_ result: (value: CGFloat, rate: CGFloat), _ value: CGFloat, _ rate: CGFloat, file: StaticString = #filePath, line: UInt = #line) {
    expect(result.value, file: file, line: line).to(beApproximatelyEqual(to: value, within: 1e-9))
    expect(result.rate, file: file, line: line).to(beApproximatelyEqual(to: rate, within: 1e-9))
  }

  private func makeView() -> (view: BaseView, window: RouterTestWindow) {
    let container = BaseView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    let window = RouterTestWindow(view: container)
    let view = BaseView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
    container.addSubview(view)
    return (view, window)
  }
}
