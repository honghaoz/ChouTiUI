//
//  AnimationTimeline+PlaybackTests.swift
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

class AnimationTimeline_PlaybackTests: XCTestCase {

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

  func test_blocks_atTheStart_allRunRightAway() {
    // when: the first block is slow
    let playback = AnimationTimeline.parallel(
      .execute { Thread.sleep(forTimeInterval: 0.03) },
      .execute(log("start")),
      .sequence(.delay(0.01), .execute(log("later")))
    )
    .play()

    // then: only the blocks at the start run before the method returns
    expect(self.events) == ["start"]
    expect(playback.isPlaying).toEventually(beFalse())
    expect(self.events) == ["start", "later"]
  }

  func test_blocks_afterTheStart_runAfterPlayReturns() {
    // when: the second block is already due when the first one ends
    var playback: AnimationTimeline.Playback?
    playback = AnimationTimeline.sequence(
      .execute { Thread.sleep(forTimeInterval: 0.003) },
      .delay(0.001),
      .execute {
        self.events.append("run")
        playback?.stop()
      },
      .delay(60)
    )
    .play()

    // then: it runs later, so it can stop the playback
    expect(self.events) == []
    expect(self.events).toEventually(beEqual(to: ["run"]), timeout: 5)
    expect(playback?.isPlaying) == false
    playback?.stop()
  }

  func test_blocks_overdue_runTogether() {
    // given: 100 blocks at different times
    var mainThreadTurns = 0
    var turnsBeforeBlocks: [Int] = []
    let block = AnimationTimeline.execute {
      turnsBeforeBlocks.append(mainThreadTurns)
      DispatchQueue.main.async { mainThreadTurns += 1 }
    }
    let playback = AnimationTimeline.sequence(.delay(0.001), block).repeated(100).play()

    // when: the main thread is busy until all of them are due
    Thread.sleep(forTimeInterval: 0.15)

    // then: they don't each wait for a turn of the main thread
    expect(playback.isPlaying).toEventually(beFalse())
    expect(turnsBeforeBlocks.count) == 100
    expect(Set(turnsBeforeBlocks).count < 50) == true
  }

  func test_blocks_areReleasedAfterTheyRan() {
    // given:
    weak var weakFirstObject: NSObject?
    weak var weakSecondObject: NSObject?
    let playback = autoreleasepool { () -> AnimationTimeline.Playback in
      let firstObject = NSObject()
      let secondObject = NSObject()
      weakFirstObject = firstObject
      weakSecondObject = secondObject
      return AnimationTimeline.sequence(
        .execute { _ = firstObject },
        .delay(0.05),
        .execute { _ = secondObject },
        .delay(60),
        .execute(log("run"))
      )
      .play()
    }

    // then: the block that waits doesn't keep the others
    expect(weakFirstObject) == nil
    expect(weakSecondObject).toEventually(beNil())
    expect(playback.isPlaying) == true
    playback.stop()
  }

  func test_end_rightAfterTheLastBlock() {
    // when: the times have a rounding error
    var playback: AnimationTimeline.Playback?
    var isPlayingAfterwards: Bool?
    playback = AnimationTimeline.sequence(.delay(0.1), .delay(0.2))
      .onComplete {
        DispatchQueue.main.async { isPlayingAfterwards = playback?.isPlaying }
      }
      .play()

    // then:
    expect(isPlayingAfterwards).toEventuallyNot(beNil())
    expect(isPlayingAfterwards) == false
  }

  func test_play_inBlock() {
    // given:
    let layer: CALayer = layer
    var otherPlayback: AnimationTimeline.Playback?
    let playback = AnimationTimeline.sequence(
      .delay(0.01),
      .execute {
        otherPlayback = layer.play(
          .execute(self.log("other start")),
          .opacity(to: 0.5).timing(.linear(duration: 0.05)),
          .execute(self.log("other end"))
        )
      },
      .execute(log("next"))
    )
    .play()

    // then: both play to their end
    expect(playback.isPlaying).toEventually(beFalse())
    expect(otherPlayback?.isPlaying).toEventually(beEqual(to: false))
    expect(self.events) == ["other start", "next", "other end"]
    expect(layer.opacity) == 0.5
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

  func test_changes_areReleasedAfterTheEndAndAfterAStop() {
    for stops in [false, true] {
      // given: two timelines that overlap, with changes that ComposeUI animates and changes that the timeline does
      var weakChanges: [() -> AnyObject?] = []
      autoreleasepool {
        let playbacks = [0.2, 0.6].map {
          let playback = layer.parallel(.opacity(to: $0), .move(by: CGVector(dx: 10, dy: 0)), .color(to: .red))
            .timing(.linear(duration: stops ? 10 : 0.05))
            .play()
          weakChanges += layer.timelineChanges.changes.suffix(3).map { change in { [weak change] in change } }
          // what marks the animations as the playback's
          weakChanges.append { [weak playbackID = layer.timelineChanges.changes.last?.playbackID] in playbackID }
          return playback
        }
        CATransaction.flush()
        expect(weakChanges.count) == 8

        // when: they end, or stop
        if stops {
          playbacks.forEach { $0.stop() }
        } else {
          expect(playbacks.contains { $0.isPlaying }).toEventually(beFalse())
          RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        }
      }

      // then: they're gone with the next commit, as Core Animation keeps its animations until then on iOS
      autoreleasepool {
        layer.zPosition += 1
        CATransaction.flush()
      }
      expect(weakChanges.allSatisfy { $0() == nil }, "stops: \(stops)").toEventually(beTrue())
      expect(layer.timelineChanges.changes.count, "stops: \(stops)") == 0
    }
  }

  func test_stop_inBlock() {
    // given:
    var playback: AnimationTimeline.Playback?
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
    var playback: AnimationTimeline.Playback?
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

  func test_repeatedForever_slowBlocks_dontDelayTheAnimations() {
    // given: a loop with more work than time
    let layer: CALayer = layer
    var isAnimating: [Bool] = []
    let playback = AnimationTimeline.parallel(
      layer.sequence(.opacity(to: 0).timing(.linear(duration: 0.1))).repeated(),
      .sequence(
        .execute {
          let endTimes = (layer.animationKeys() ?? []).compactMap { layer.animation(forKey: $0) }.map { $0.beginTime + $0.duration }
          isAnimating.append((endTimes.max() ?? 0) > CACurrentMediaTime())
          Thread.sleep(forTimeInterval: 0.02)
        },
        .delay(0.01)
      )
      .repeated()
    )
    .play()

    // then: the layer has animations also past the passes that were added at the start
    expect(isAnimating.count >= 100).toEventually(beTrue(), timeout: 20)
    playback.stop()
    expect(isAnimating.allSatisfy { $0 }) == true
  }

  func test_repeatedForever_slowBlocks_skipWholePasses() {
    // given: a loop whose first blocks take much longer than its passes
    let passDuration: TimeInterval = 0.01
    let startTime = CACurrentMediaTime()
    var lastSlowBlockTime: TimeInterval?
    let playback = AnimationTimeline.sequence(
      .execute {
        self.events.append("start")
        if self.events.count < 60 {
          Thread.sleep(forTimeInterval: 0.1)
        } else if lastSlowBlockTime == nil {
          lastSlowBlockTime = CACurrentMediaTime()
        }
      },
      .delay(passDuration),
      .execute(log("end"))
    )
    .repeated()
    .play()

    // when: the blocks have time to catch up
    expect(lastSlowBlockTime.map { CACurrentMediaTime() - $0 > 0.5 }).toEventually(beEqual(to: true), timeout: 20)
    let playedPassCount = (CACurrentMediaTime() - startTime) / passDuration
    playback.stop()

    // then: the passes that ended long before their blocks could run are skipped, each with all of its blocks
    let passCount = events.count / 2
    expect(Double(passCount) < playedPassCount - 100) == true
    expect(self.events.prefix(passCount * 2).elementsEqual((0 ..< passCount).flatMap { _ in ["start", "end"] })) == true
  }

  func test_repeatedForever_slowBlocks_dontHoldUpOtherBlocks() {
    // given: loops with about ten times more work than time
    let startTime = CACurrentMediaTime()
    var otherBlockTime: TimeInterval?
    let loop = AnimationTimeline.sequence(.execute { Thread.sleep(forTimeInterval: 0.005) }, .delay(0.01)).repeated()
    let playback = AnimationTimeline.parallel { _ in
      for _ in 0 ..< 20 {
        loop
      }
      AnimationTimeline.sequence(.delay(1.5), .execute { otherBlockTime = CACurrentMediaTime() - startTime })
    }
    .play()

    // then: the loops skip passes instead of running all of them first, which takes 15 seconds
    expect(otherBlockTime).toEventuallyNot(beNil(), timeout: 30)
    playback.stop()
    expect((otherBlockTime ?? .infinity) < 7) == true
  }

  func test_repeatedForever_busyMainThread_keepsThePassThatIsPlaying() {
    // given: a loop that has the animations of its second pass
    let startTime = CACurrentMediaTime()
    var blockTimes: [TimeInterval] = []
    let playback = AnimationTimeline.sequence(
      layer.sequence(.opacity(from: 0, to: 1).timing(.linear(duration: 1.5))),
      .execute { blockTimes.append(CACurrentMediaTime() - startTime) }
    )
    .repeated()
    .play()
    let firstPassTime = layer.timelineChanges.changes.last?.beginTime
    expect(self.layer.timelineChanges.changes.last?.beginTime != firstPassTime).toEventually(beTrue(), timeout: 5)

    // when: the main thread is busy until the second pass has played for more than a second
    Thread.sleep(forTimeInterval: max(0, 2.7 - (CACurrentMediaTime() - startTime)))

    // then: the second pass still runs its block when it ends, a pass before the third one
    expect(blockTimes.count >= 2).toEventually(beTrue(), timeout: 5)
    playback.stop()
    expect(blockTimes[1] < 4.5) == true
  }

  func test_repeatedForever_blocksAtTheSameTime_runInTheirOrder() {
    // when: the loop adds its second pass after the timeline started
    let playback = AnimationTimeline.parallel(
      .sequence(.execute(log("loop")), .delay(1.2)).repeated(),
      .sequence(.delay(1.2), .execute(log("once"))),
      .sequence(.execute(log("other loop")), .delay(1.2)).repeated()
    )
    .play()

    // then:
    expect(self.events.count >= 5).toEventually(beTrue(), timeout: 5)
    playback.stop()
    expect(Array(self.events.prefix(5))) == ["loop", "other loop", "loop", "once", "other loop"]
  }

  func test_repeatedForever_delayed_blocksAtTheSameTime_runInTheirOrder() {
    // when: the times aren't whole nanoseconds
    let frame: TimeInterval = 1 / 60
    let playback = AnimationTimeline.parallel(
      .sequence(.execute(log("loop")), .delay(frame)).repeated().delay(frame),
      .execute(log("once")).delay(2 * frame)
    )
    .play()

    // then:
    expect(self.events.count >= 3).toEventually(beTrue(), timeout: 5)
    playback.stop()
    expect(Array(self.events.prefix(3))) == ["loop", "loop", "once"]
  }

  func test_repeatedForever_stop_inBlock() {
    // given:
    var playback: AnimationTimeline.Playback?
    playback = AnimationTimeline.parallel(
      .sequence(.delay(0.05), .execute { playback?.stop() }).repeated(),
      .sequence(.delay(0.05), .execute(log("run"))).repeated()
    )
    .play()

    // then: the other loop doesn't run its block at the same time or later
    expect(playback?.isPlaying).toEventually(beEqual(to: false))
    wait(timeout: 0.2)
    expect(self.events) == []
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
    weak var weakPlayback: AnimationTimeline.Playback?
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

  func test_layersAreGoneBeforePlay_loopEndsRightAway() {
    // given:
    let timeline = autoreleasepool {
      CALayer().sequence(.opacity(to: 0), .delay(60)).repeated()
    }

    // when:
    let playback = timeline.play()

    // then:
    expect(playback.isPlaying) == false
    playback.stop()
  }

  func test_layersAreGone_onlyLoopsStopTheirBlocks() {
    // given:
    weak var weakLayer: CALayer?
    let playback = autoreleasepool { () -> AnimationTimeline.Playback in
      let otherLayer = CALayer()
      weakLayer = otherLayer
      let animation = otherLayer.sequence(.opacity(to: 0).timing(.linear(duration: 0.05)))
      let playback = AnimationTimeline.parallel(
        .sequence(animation, .execute(log("loop")), .delay(0.25)).repeated(),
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

  func test_loopLayerIsGone_playsUntilTheOtherAnimationsEnd() {
    // given:
    let duration: TimeInterval = 0.5
    let startTime = CACurrentMediaTime()

    // when: the layer of the loop is gone while the other one still moves
    let playback = playNextToLoopOfReleasedLayer(
      layer.sequence(.move(by: CGVector(dx: 10, dy: 0)).timing(.linear(duration: duration)))
    )

    // then:
    expect(playback.isPlaying).toEventually(beFalse(), timeout: 5)
    expect(CACurrentMediaTime() - startTime >= duration) == true
  }

  func test_loopLayerIsGone_stop_stopsTheOtherAnimations() {
    // given: the loop ended, and the other layer still moves
    weak var weakLoopObject: NSObject?
    let playback = autoreleasepool { () -> AnimationTimeline.Playback in
      let loopObject = NSObject()
      weakLoopObject = loopObject
      return playNextToLoopOfReleasedLayer(
        layer.sequence(.move(by: CGVector(dx: 10, dy: 0)).timing(.linear(duration: 60))),
        loopBlock: { _ = loopObject }
      )
    }
    expect(weakLoopObject).toEventually(beNil(), timeout: 5)
    expect(playback.isPlaying) == true
    expect(self.layer.animationKeys()?.isEmpty) == false

    // when:
    playback.stop()

    // then:
    expect(self.layer.animationKeys()) == nil
  }

  /// Plays a timeline next to a loop that animates a layer, and releases that layer.
  ///
  /// - Parameters:
  ///   - timeline: The timeline.
  ///   - loopBlock: A block that the loop runs.
  /// - Returns: The playback.
  private func playNextToLoopOfReleasedLayer(_ timeline: AnimationTimeline, loopBlock: @escaping () -> Void = {}) -> AnimationTimeline.Playback {
    weak var weakLayer: CALayer?
    let playback = autoreleasepool { () -> AnimationTimeline.Playback in
      let otherLayer = CALayer()
      weakLayer = otherLayer
      let animation = otherLayer.sequence(.opacity(to: 0).timing(.linear(duration: 0.1)))
      let playback = AnimationTimeline.parallel(
        .sequence(animation, .execute(loopBlock)).repeated(),
        timeline
      )
      .play()
      // the transaction keeps the layer until it commits
      CATransaction.flush()
      return playback
    }
    expect(weakLayer) == nil
    return playback
  }
}
