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
    PageTransition.slide(layer, from: CGPoint(x: 100, y: 0))
    PageTransition.fade(layer, from: 0, to: 1, duration: 1, curve: .linear)

    // when: catch it for a transition that takes it from where it is to the right
    let x = layer.position.x
    let track = SwipeTrack.catching(layer, x: (start: x, end: x + 200), opacity: (start: 1, end: 0))

    // then: it's held where it shows
    expect(track.layer) === layer
    expect(track.x?.start) == x
    expect(track.x?.caught) == x + 100
    expect(track.x?.end) == x + 200
    expect(try holdOffset(of: layer)) == CGPoint(x: 100, y: 0)
    expect(try holdOpacity(of: layer)) == 0

    // when: drag it to the middle
    track.drag(to: 0.75, caughtAt: 0.5, velocity: 2)

    // then: it's held there, and moves as fast as the progress
    expect(try holdOffset(of: layer)) == CGPoint(x: 150, y: 0)
    expect(try holdOpacity(of: layer)) == 0

    // when: let it go
    track.release()

    // then: it slides back, starting as fast as it moved away, and fades in
    let slide = try (layer.animation(forKey: "position") as? CASpringAnimation).unwrap()
    expect(slide.fromValue as? CGPoint) == CGPoint(x: 150, y: 0)
    expect(slide.initialVelocity).to(beApproximatelyEqual(to: -400 / 150.0, within: 1e-9))
    let fade = try (layer.animation(forKey: "opacity") as? CASpringAnimation).unwrap()
    expect(fade.fromValue as? Float) == 0
    expect(fade.toValue as? Float) == 1
  }

  func test_catching_opacityOnly() throws {
    // given: a view in a window that slides
    let (view, window) = makeView()
    defer { window.close() }
    let layer = view.unsafeLayer
    PageTransition.slide(layer, from: CGPoint(x: 100, y: 0))

    // when: catch its opacity
    let track = SwipeTrack.catching(layer, opacity: (start: 1, end: 0))

    // then: it keeps sliding
    expect(track.x == nil) == true
    expect(layer.animation(forKey: "position")) != nil
    expect(layer.animation(forKey: "page-transition-hold-position")) == nil

    // when: drag it, and let it go
    track.drag(to: 0.5, caughtAt: 0, velocity: 1)
    expect(try holdOpacity(of: layer)) == 0.5
    track.release()

    // then: it fades back to its opacity
    expect((layer.animation(forKey: "opacity") as? CASpringAnimation)?.toValue as? Float) == 1
  }

  func test_init() {
    // given: a layer
    let layer = CALayer()
    var releaseCount = 0

    // when: make a track that lets go with a block
    let track = SwipeTrack(layer: layer, y: 10, x: nil, opacity: nil, release: { releaseCount += 1 })
    track.drag(to: 0.5, caughtAt: 0, velocity: 1)
    track.release()

    // then: dragging it changes nothing, and letting go calls the block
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

  /// The offset that holds a layer's position.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The offset.
  private func holdOffset(of layer: CALayer) throws -> CGPoint {
    try ((layer.animation(forKey: "page-transition-hold-position") as? CABasicAnimation)?.toValue as? CGPoint).unwrap()
  }

  /// The opacity that a layer is held at.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: The opacity.
  private func holdOpacity(of layer: CALayer) throws -> Float {
    try ((layer.animation(forKey: "page-transition-hold-opacity") as? CABasicAnimation)?.toValue as? Float).unwrap()
  }
}
