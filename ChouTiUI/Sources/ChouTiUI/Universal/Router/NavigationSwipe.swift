//
//  NavigationSwipe.swift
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

import ChouTi

/// A swipe that drags a navigation view's pop with the finger.
///
/// The swipe catches the parts of the pop where they show on screen, such as the pages, the page's shadow and the bar's
/// items. The top page's position gives the progress, from 0 where the page is shown to 1 where it's gone, and the other
/// parts move along with it.
///
/// A touch on a page that is pushed holds the push the same way, with the progress from where the push starts to where
/// it ends. A held push isn't dragged: it lets go, or a finger that drags it turns it into a pop.
@MainActor
final class NavigationSwipe {

  /// The size of the navigation view that the swipe's tracks are for.
  let size: CGSize

  /// The slot of the page that the swipe pops, or that a touch holds as it's pushed.
  let slot: PageSlot

  /// Whether a touch holds the parts, and a finger doesn't drag them.
  var isHeld = false

  /// The parts of the pop, with the top page's first.
  private var tracks: [SwipeTrack]

  /// How the top page moves with the progress.
  private let pageLine: SwipeTrack.Line

  /// The progress where the swipe caught the page, which is above 0 for a page that hasn't slid all the way in.
  private let caughtProgress: CGFloat

  /// The progress, from 0 where the page is shown to 1 where it's gone.
  private(set) var progress: CGFloat

  /// How fast the progress changes, per second.
  private(set) var velocity: CGFloat = 0

  /// Initialize a swipe.
  ///
  /// - Parameters:
  ///   - size: The size of the navigation view that the swipe's tracks are for.
  ///   - slot: The slot of the page that the swipe pops, or that a touch holds as it's pushed.
  ///   - page: The track of the page, which moves to the right in a pop, and to the left in a push.
  ///   - tracks: The tracks of the other parts of the transition.
  init(size: CGSize, slot: PageSlot, page: SwipeTrack, tracks: [SwipeTrack]) {
    self.size = size
    self.slot = slot
    self.tracks = [page] + tracks
    let pageLine = page.x ?? SwipeTrack.Line(start: 0, caught: 0, end: 1)
    ChouTi.assert(page.x != nil && pageLine.end != pageLine.start, "the page must move")
    self.pageLine = pageLine
    caughtProgress = (pageLine.caught - pageLine.start) / (pageLine.end - pageLine.start)
    progress = caughtProgress
  }

  /// Drags the parts of a pop with the finger.
  ///
  /// - Parameters:
  ///   - translation: How far the finger moved to the right since the swipe began.
  ///   - velocity: How fast the finger moves to the right, in points per second.
  func drag(by translation: CGFloat, velocity: CGFloat) {
    let distance = pageLine.end - pageLine.start
    // the page stops at where it's shown, or at where it was caught if that's farther left, and at where it's gone
    let x = min(max(pageLine.caught + translation, min(pageLine.caught, pageLine.start)), pageLine.end)
    progress = (x - pageLine.start) / distance
    self.velocity = velocity / distance
    apply()
  }

  /// Shows the parts where they are at the progress, without animations, such as after a layout moved them.
  func apply() {
    // the parts change in the transaction that the system commits with the frame, not in a transaction of their own,
    // which would send them to the screen apart from the rest of the frame
    let disablesActions = CATransaction.disableActions()
    CATransaction.setDisableActions(true)
    for track in tracks {
      track.apply(progress, caughtAt: caughtProgress)
    }
    CATransaction.setDisableActions(disablesActions)
  }

  /// Takes the places of parts that a layout moved, and puts them back where they are at the progress.
  ///
  /// - Parameter layouts: Where the parts are in the layout. A part that the swipe didn't catch stays as it is.
  func relayout(_ layouts: [SwipeTrack.Layout]) {
    for layout in layouts {
      if let index = tracks.firstIndex(where: { $0.layer === layout.layer }) {
        tracks[index].relayout(layout)
      }
    }
    apply()
  }

  /// Whether the pop finishes when the finger lets go: when it's flicked to the right, or when it isn't flicked to the
  /// left and would coast past the middle.
  var isFinishing: Bool {
    let speed = velocity * (pageLine.end - pageLine.start)
    if speed > Constants.flickSpeed {
      return true
    } else if speed < -Constants.flickSpeed {
      return false
    } else {
      return progress + velocity * Constants.coastingTime > 0.5
    }
  }

  /// Lets go of the parts, so their next slides and fades start from where they show, as fast as they move.
  ///
  /// The parts are back where the pop has them, so a push that turns the page around slides them from where they show.
  func letGo() {
    for track in tracks {
      track.letGo(at: progress, caughtAt: caughtProgress, velocity: velocity)
    }
  }

  /// Slides the parts that didn't slide since the swipe let go of them on to where they rest, as fast as they moved.
  func release() {
    for track in tracks {
      track.release()
    }
  }

  // MARK: - Constants

  private enum Constants {

    /// The speed, in points per second, above which a flick decides the swipe's direction.
    static let flickSpeed: CGFloat = 500

    /// How long the page would coast after the finger lets go, which decides where it goes.
    static let coastingTime: CGFloat = 0.2
  }
}
