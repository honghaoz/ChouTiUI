//
//  FrameTickerTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/1/25.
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

import ChouTi

import ChouTiTest

@testable import ChouTiUI

class FrameTickerTests: XCTestCase {

  private var window: TestWindow!
  private var layer: CALayer!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    window.orderInOffScreen()
    layer = CALayer()
    layer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    window.layer.addSublayer(layer)

    wait(timeout: 0.05) // wait for the window setup, animations don't start before it
  }

  override func tearDown() {
    window.orderOutOffScreen()
    layer = nil
    window = nil
    super.tearDown()
  }

  func test_startAndStop() {
    // given: a ticker
    var times: [TimeInterval] = []
    let ticker = FrameTicker(layer: layer) { times.append($0) }
    expect(ticker.isRunning) == false

    // when: it starts, twice
    let startTime = CACurrentMediaTime()
    ticker.start()
    ticker.start()

    // then: it ticks with the times of the next frames, with one display layer
    expect(ticker.isRunning) == true
    expect(self.layer.sublayers?.count) == 1
    expect(times.count > 5).toEventually(beTrue())
    expect(times.allSatisfy { $0 > startTime }) == true

    // when: it stops
    ticker.stop()
    times.removeAll()
    wait(timeout: 0.05)

    // then: it doesn't tick
    expect(ticker.isRunning) == false
    expect(times) == []
    expect(self.layer.sublayers?.count ?? 0) == 0

    // when: it starts again
    ticker.start()

    // then: it ticks
    expect(times.isEmpty).toEventually(beFalse())
    ticker.stop()
  }

  func test_displayLinkTick() throws {
    // given: a ticker
    var ticks: [(now: TimeInterval, time: TimeInterval)] = []
    let ticker = FrameTicker(layer: layer) { ticks.append((CACurrentMediaTime(), $0)) }

    // when: the display link ticks, twice before the middle of the frame
    let frameDuration: TimeInterval = 0.4
    let refreshTime = CACurrentMediaTime() + frameDuration
    ticker.onDisplayLinkTick(targetTime: refreshTime, frameDuration: frameDuration)
    ticker.onDisplayLinkTick(targetTime: refreshTime, frameDuration: frameDuration)

    // then: it waits for the middle of the frame
    expect(ticks.count) == 0
    expect(ticks.count).toEventually(beEqual(to: 1))
    let tick = try ticks.first.unwrap()
    expect(tick.now) >= refreshTime - frameDuration / 2

    // then: the tick has the time of the second refresh after it
    expect(tick.time) == FrameTicker.shownTime(ofChangeAt: tick.now, refreshTime: refreshTime, frameDuration: frameDuration)

    // when: the display link ticks late, after the refresh
    ticks.removeAll()
    let lateRefreshTime = CACurrentMediaTime() - 1000.25 * frameDuration
    ticker.onDisplayLinkTick(targetTime: lateRefreshTime, frameDuration: frameDuration)

    // then: it ticks right away, for a refresh that is ahead
    expect(ticks.count).toEventually(beEqual(to: 1))
    let lateTick = try ticks.first.unwrap()
    expect(lateTick.time) > lateTick.now
  }

  func test_displayLinkTick_stopped() {
    // given: a ticker that waits for the middle of a frame
    var tickCount = 0
    let ticker = FrameTicker(layer: layer) { _ in tickCount += 1 }
    ticker.onDisplayLinkTick(targetTime: CACurrentMediaTime() + 0.1, frameDuration: 0.1)

    // when: it stops
    ticker.stop()
    wait(timeout: 0.15)

    // then: it doesn't tick
    expect(tickCount) == 0
  }

  func test_displayLayerTick() throws {
    // given: a running ticker
    var times: [TimeInterval] = []
    let ticker = FrameTicker(layer: layer) { times.append($0) }
    ticker.start()
    let displayLayer = try (layer.sublayers?.first as? DisplayLayer).unwrap()

    // when: the display layer redraws right after the display link ticked
    ticker.onDisplayLinkTick(targetTime: CACurrentMediaTime() + 1000, frameDuration: 0.01)
    displayLayer.onDisplay?(0)

    // then: it doesn't tick
    expect(times) == []

    // when: it redraws, and the display link hasn't ticked for a while
    Thread.sleep(forTimeInterval: 0.15)
    displayLayer.onDisplay?(0)

    // then: it ticks
    expect(times.count) == 1
    ticker.stop()
  }

  func test_shownTime() {
    // given: refreshes at 0, 10, 20 and so on
    func shownTime(_ time: TimeInterval) -> TimeInterval {
      FrameTicker.shownTime(ofChangeAt: time, refreshTime: 100, frameDuration: 10)
    }

    // then: a change shows at the second refresh after it
    expect(shownTime(91)) == 110
    expect(shownTime(95)) == 110
    expect(shownTime(99)) == 110
    expect(shownTime(100)) == 120
    expect(shownTime(125)) == 140
    expect(shownTime(85)) == 100

    // then: without a frame duration, it shows at the refresh, or right away when that has passed
    expect(FrameTicker.shownTime(ofChangeAt: 95, refreshTime: 100, frameDuration: 0)) == 100
    expect(FrameTicker.shownTime(ofChangeAt: 105, refreshTime: 100, frameDuration: 0)) == 105
  }

  func test_longPause() throws {
    // given: a ticker whose display layer ticks
    var times: [TimeInterval] = []
    let ticker = FrameTicker(layer: layer) { times.append($0) }
    ticker.start()
    let displayLayer = try (layer.sublayers?.first as? DisplayLayer).unwrap()
    displayLayer.onDisplay?(0)

    // when: it ticks again after a long pause, as in a window that was hidden
    Thread.sleep(forTimeInterval: 1)
    times.removeAll()
    displayLayer.onDisplay?(0)

    // then: the tick isn't for a time far ahead
    try expect(times.first.unwrap() - CACurrentMediaTime()) < 0.2
    ticker.stop()
  }

  func test_layerTime() {
    // given: a ticker for a layer with its own time
    layer.speed = 0
    layer.timeOffset = 5
    var times: [TimeInterval] = []
    let ticker = FrameTicker(layer: layer) { times.append($0) }

    // when: the display link ticks
    ticker.onDisplayLinkTick(targetTime: CACurrentMediaTime(), frameDuration: 0.01)

    // then: the tick has the layer's time
    expect(times).toEventually(beEqual(to: [5]))
  }

  func test_droppedAnimation() {
    // given: a running ticker
    var tickCount = 0
    let ticker = FrameTicker(layer: layer) { _ in tickCount += 1 }
    ticker.start()

    // when: the system drops its animation
    layer.sublayers?.forEach { $0.removeAllAnimations() }

    // then: it isn't running, and can start again
    expect(ticker.isRunning) == false
    ticker.start()
    expect(ticker.isRunning) == true
    expect(self.layer.sublayers?.count) == 1
    tickCount = 0
    expect(tickCount > 0).toEventually(beTrue())
    ticker.stop()
  }

  func test_release() {
    // given: a running ticker
    weak var weakTicker: FrameTicker?
    weak var weakLayer: CALayer?
    autoreleasepool {
      let layer = CALayer()
      window.layer.addSublayer(layer)
      var ticker: FrameTicker? = FrameTicker(layer: layer) { _ in }
      ticker?.start()
      weakTicker = ticker
      weakLayer = layer
      wait(timeout: 0.05)

      // when: the layer and the ticker go away
      layer.removeFromSuperlayer()
      ticker = nil
    }

    // then: nothing keeps them
    expect(weakTicker).toEventually(beNil())
    expect(weakLayer).toEventually(beNil())
  }
}
