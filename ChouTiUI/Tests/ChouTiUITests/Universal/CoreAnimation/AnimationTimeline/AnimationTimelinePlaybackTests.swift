//
//  AnimationTimelinePlaybackTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/23/26.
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
@_spi(Private) import ComposeUI

import ChouTiTest

@testable import ChouTiUI

class AnimationTimelinePlaybackTests: XCTestCase {

  private var window: TestWindow!
  private var layer: CALayer!
  private var events: [String] = []

  override func setUp() {
    super.setUp()

    window = TestWindow()
    layer = CALayer()
    layer.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
    window.layer.addSublayer(layer)
    CATransaction.flush()
    events = []
  }

  override func tearDown() {
    layer = nil
    window = nil
    super.tearDown()
  }

  private func log(_ event: String) -> () -> Void {
    { [weak self] in self?.events.append(event) }
  }

  func test_blocks_runInOrder() {
    // when:
    let playback = AnimationTimeline.sequence(
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 0.05)))
        .onStart(log("1 start"))
        .onComplete(log("1 complete"))
        .onComplete(log("1 complete again")),
      .execute(log("run")),
      layer.sequence(.opacity(to: 1).timing(.linear(duration: 0.05)))
        .onStart(log("2 start"))
        .onComplete(log("2 complete"))
    )
    .onStart(log("start"))
    .onComplete(log("complete"))
    .play()

    // then: the blocks at the start run right away
    expect(playback.isPlaying) == true
    expect(self.events) == ["start", "1 start"]
    expect(playback.isPlaying).toEventually(beFalse())
    expect(self.events) == ["start", "1 start", "1 complete", "1 complete again", "run", "2 start", "2 complete", "complete"]
  }

  func test_blocks_parallel() {
    // when:
    let playback = AnimationTimeline.parallel(
      .delay(0.1).onComplete(log("long")),
      .delay(0.05).onComplete(log("short"))
    )
    .play()

    // then:
    expect(playback.isPlaying).toEventually(beFalse())
    expect(self.events) == ["short", "long"]
  }

  func test_empty_endsRightAway() {
    // when:
    let playback = AnimationTimeline.sequence().onComplete(log("complete")).play()

    // then:
    expect(playback.isPlaying) == false
    expect(self.events) == ["complete"]
  }

  func test_play_withoutALayer_asserts() {
    // given:
    var messages: [String] = []
    Assert.setTestAssertionFailureHandler { message, _, _, _, _ in
      messages.append(message)
    }
    defer { Assert.resetTestAssertionFailureHandler() }

    // when:
    let animation = AnimationTimeline.opacity(to: 0).timing(.linear(duration: 0.05))
    let playback = animation.play()
    let repeatedPlayback = animation.repeated().play()

    // then: the rest of the timeline still plays, and one that repeats forever has nothing to repeat
    expect(messages) == Array(repeating: "an animation needs a layer to play, use layer.play or layer.sequence", count: 2)
    expect(playback.isPlaying) == true
    expect(playback.isPlaying).toEventually(beFalse())
    expect(repeatedPlayback.isPlaying) == false
  }

  func test_play_again() {
    // given:
    let timeline = AnimationTimeline.execute(log("run"))

    // when:
    timeline.play()
    timeline.play()

    // then:
    expect(self.events) == ["run", "run"]
  }

  func test_animations_areRemovedOnCompletion() {
    // when:
    layer.play(
      .opacity(to: 0),
      .delay(0.05),
      .move(by: CGVector(dx: 10, dy: 0))
    )

    // then: Core Animation removes them when they end
    let animations = layer.animationKeys()?.compactMap { layer.animation(forKey: $0) }
    expect(animations?.isEmpty) == false
    expect(animations?.allSatisfy(\.isRemovedOnCompletion)) == true
  }

  func test_blocks_atTheSameTime_runInTheirOrder() {
    // when: the times differ by a rounding error
    let playback = AnimationTimeline.parallel(
      .sequence(.delay(0.1), .delay(0.2), .execute(log("first"))),
      .sequence(.delay(0.3), .execute(log("second")))
    )
    .play()

    // then:
    expect(playback.isPlaying).toEventually(beFalse())
    expect(self.events) == ["first", "second"]
  }

  func test_stop() {
    // given:
    let playback = AnimationTimeline.sequence(
      .delay(0.05),
      .execute(log("run"))
    )
    .onComplete(log("complete"))
    .play()

    // when:
    playback.stop()
    playback.stop()
    wait(timeout: 0.1)

    // then:
    expect(playback.isPlaying) == false
    expect(self.events) == []
  }

  func test_stop_inBlock() {
    // given:
    var playback: AnimationTimelinePlayback?
    playback = AnimationTimeline.sequence(
      .delay(0.01),
      .execute { playback?.stop() },
      .execute(log("run"))
    )
    .play()

    // then:
    expect(playback?.isPlaying).toEventually(beEqual(to: false))
    wait(timeout: 0.05)
    expect(self.events) == []
  }

  func test_repeatedForever_playsUntilStopped() {
    // when:
    let playback = AnimationTimeline.sequence(
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 0.4))),
      .execute(log("pass"))
    )
    .repeated()
    .play()

    // then: it adds passes past the ones it starts with
    expect(self.events.count >= 5).toEventually(beTrue(), timeout: 10)
    expect(playback.isPlaying) == true
    expect(self.layer.animationKeys()?.isEmpty) == false

    // when:
    playback.stop()
    let count = events.count
    wait(timeout: 0.6)

    // then:
    expect(self.events.count) == count
    expect(self.layer.animationKeys()) == nil
  }

  func test_repeatedForever_catchesUpAfterTheMainThreadWasBusy() {
    // given:
    let playback = AnimationTimeline.sequence(
      .delay(0.2),
      .execute(log("pass"))
    )
    .repeated()
    .play()

    // when: the main thread is busy past the passes that were added
    Thread.sleep(forTimeInterval: 3)
    wait(timeout: 0.1)

    // then: the passes that were missed are skipped
    expect(self.events.count < 10) == true
    let count = events.count
    expect(self.events.count > count).toEventually(beTrue())
    playback.stop()
  }

  func test_repeatedForever_blockSlowerThanItsPass_letsTheMainThreadWork() {
    // given: several passes are due when the block returns
    var playback: AnimationTimelinePlayback?
    var count = 0
    var mainThreadTurns = 0
    var turnsBeforeBlocks: [Int] = []
    let block = {
      turnsBeforeBlocks.append(mainThreadTurns)
      DispatchQueue.main.async { mainThreadTurns += 1 }
      count += 1
      if count == 5 {
        playback?.stop()
      } else if count < 20 {
        // a playback that never returns fails the test instead of blocking it
        Thread.sleep(forTimeInterval: 0.03)
      }
    }

    // when:
    playback = AnimationTimeline.sequence(.execute(block), .delay(0.01)).repeated().play()

    // then: only the block at the start runs right away
    expect(count) == 1

    // then: the main thread does other work before each block, and a block can stop the playback
    expect(playback?.isPlaying).toEventually(beEqual(to: false))
    expect(turnsBeforeBlocks) == [0, 1, 2, 3, 4]
  }

  func test_repeatedForever_shortPasses_areLimited() {
    // when: a pass is shorter than a frame
    let playback = layer.sequence(.move(by: CGVector(dx: 1, dy: 0)).timing(.linear(duration: 0.005))).repeated().play()

    // then: the passes of the next second are at least a frame apart
    expect((self.layer.animationKeys()?.count ?? 0) < 150) == true
    expect(playback.isPlaying) == true
    playback.stop()
  }

  func test_repeatedForever_endsWhenTheLayersAreGone() {
    // given:
    weak var weakPlayback: AnimationTimelinePlayback?
    weak var weakLayer: CALayer?
    autoreleasepool {
      var otherLayer: CALayer? = CALayer()
      weakLayer = otherLayer
      weakPlayback = otherLayer?.sequence(.opacity(to: 0).timing(.linear(duration: 0.1))).repeated().play()
      otherLayer = nil
      // the transaction keeps the layer until it commits
      CATransaction.flush()
    }

    // then:
    expect(weakLayer) == nil
    expect(weakPlayback) != nil
    expect(weakPlayback).toEventually(beNil(), timeout: 5)
  }

  func test_layersAreGone_onlyLoopsStopTheirBlocks() {
    // given:
    weak var weakLayer: CALayer?
    let playback = autoreleasepool { () -> AnimationTimelinePlayback in
      let otherLayer = CALayer()
      weakLayer = otherLayer
      let animation = otherLayer.sequence(.opacity(to: 0).timing(.linear(duration: 0.05)))
      let playback = AnimationTimeline.parallel(
        .sequence(animation, .execute(log("loop"))).repeated(),
        .sequence(animation, .execute(log("once")))
      )
      .play()
      // the transaction keeps the layer until it commits
      CATransaction.flush()
      return playback
    }

    // then: the passes that were already added don't run their blocks either
    expect(weakLayer) == nil
    expect(playback.isPlaying).toEventually(beFalse(), timeout: 5)
    expect(self.events) == ["once"]
  }
}
