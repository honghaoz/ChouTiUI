//
//  ViewSlides.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi
@_spi(Private) import ComposeUI

/// The slides of a view that a container view, such as a presenting view, moves between places.
///
/// The slides add up, so a view that turns around continues from where it is.
@MainActor
final class ViewSlides {

  /// The duration of the slides, which run until the spring settles so that they don't jump at the end.
  nonisolated static let duration: TimeInterval = Constants.spring.settlingDuration()

  /// The timing of the slides.
  nonisolated static let timing = AnimationTiming(timing: .spring(Constants.spring, duration: duration))

  /// A slide, which is the key of its animation.
  typealias Slide = String

  private let view: View

  /// The slides that haven't ended, in the order that they began.
  private var slides: [(slide: Slide, end: BlockVoid)] = []

  /// The number of slides so far, which gives each slide its own key.
  private var count = 0

  /// Initialize the slides of a view.
  ///
  /// - Parameter view: The view.
  init(view: View) {
    self.view = view
  }

  /// Whether a slide hasn't ended.
  var isSliding: Bool { !slides.isEmpty }

  /// Begins a slide.
  ///
  /// - Parameter end: The block to call once the slide ends.
  /// - Returns: The slide.
  func begin(end: @escaping BlockVoid) -> Slide {
    count += 1
    let slide = "\(Constants.slideKey)-\(count)"
    slides.append((slide, end))
    return slide
  }

  /// Moves the view. A slide with animation ends by itself.
  ///
  /// - Parameters:
  ///   - slide: The slide that moves the view.
  ///   - frame: The frame to move to.
  ///   - animated: Whether to animate the slide.
  /// - Returns: Whether the slide is animated. A view that isn't in a window moves without animation.
  func move(_ slide: Slide, to frame: CGRect, animated: Bool) -> Bool {
    let layer = view.unsafeLayer
    let oldOrigin = layer.frame.origin
    view.frame = frame

    guard animated, view.window != nil else {
      return false
    }

    layer.animate(
      key: slide,
      keyPath: "position",
      timing: Self.timing,
      from: { CGPoint(x: oldOrigin.x - $0.frame.origin.x, y: oldOrigin.y - $0.frame.origin.y) },
      to: { _ in .zero },
      model: { $0.position },
      updateAnimation: {
        $0.isAdditive = true
        // begins once it's on screen, so a page that is slow to lay out doesn't skip the start of the slide
        $0.beginTime = 0
        $0.delegate = AnimationDelegate(animationDidStop: { _, _ in self.end(slide) })
      }
    )
    return true
  }

  /// Moves the view along with another view that slides. The move isn't a slide, so it has no end.
  ///
  /// - Parameters:
  ///   - frame: The frame to move to.
  ///   - animated: Whether to animate the move. A move without animation also stops the earlier ones.
  func moveAlong(to frame: CGRect, animated: Bool) {
    count += 1
    let isAnimated = move("\(Constants.slideKey)-\(count)", to: frame, animated: animated)
    if !isAnimated {
      removeAnimations()
    }
  }

  /// Ends all slides in the order that they began, and removes their animations, so the view is where it belongs.
  func endAll() {
    let slides = slides
    self.slides = []
    removeAnimations()
    for (_, end) in slides {
      end()
    }
  }

  /// Removes the animations of all slides and moves.
  private func removeAnimations() {
    let layer = view.unsafeLayer
    for key in layer.animationKeys() ?? [] where key.hasPrefix(Constants.slideKey) {
      layer.removeAnimation(forKey: key)
    }
  }

  /// Ends a slide, if it hasn't ended.
  ///
  /// - Parameter slide: The slide.
  private func end(_ slide: Slide) {
    guard let index = slides.firstIndex(where: { $0.slide == slide }) else {
      return
    }
    slides.remove(at: index).end()
  }

  // MARK: - Constants

  private enum Constants {

    static let slideKey = "io.chouti.ViewSlides.slide"

    /// The spring of the slides.
    static let spring = SpringDescriptor(mass: 3, stiffness: 1000, damping: 500)
  }
}
