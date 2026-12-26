//
//  CALayer+AnimationTimeline.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/24/23.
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

public extension CALayer {

  /// Plays animations of the layer one after another.
  ///
  /// ```swift
  /// layer.play(
  ///   .move(by: CGVector(dx: 0, dy: -40)),
  ///   .opacity(to: 0).timing(.easeOut(duration: 0.3))
  /// )
  /// ```
  ///
  /// - Parameter content: The timelines to play in order. The ones that already have a layer keep it.
  /// - Returns: The playback, to stop the animations. They keep playing without a reference to it.
  @discardableResult
  func play(_ content: AnimationTimeline...) -> AnimationTimeline.Playback {
    AnimationTimeline(content: .sequence(content)).layer(self).play()
  }

  /// Plays animations of the layer one after another.
  ///
  /// - Parameter content: Makes the timelines. Its argument is `AnimationTimeline`, as in `$0.opacity(to: 0)`.
  /// - Returns: The playback, to stop the animations. They keep playing without a reference to it.
  @discardableResult
  func play(@ArrayBuilder<AnimationTimeline> _ content: (AnimationTimeline.Type) -> [AnimationTimeline]) -> AnimationTimeline.Playback {
    AnimationTimeline(content: .sequence(content(AnimationTimeline.self))).layer(self).play()
  }

  /// Makes a timeline that animates the layer, with its content one after another.
  ///
  /// - Parameter content: The timelines to play in order. The ones that already have a layer keep it.
  /// - Returns: A timeline. It doesn't keep the layer alive.
  func sequence(_ content: AnimationTimeline...) -> AnimationTimeline {
    AnimationTimeline(content: .sequence(content)).layer(self)
  }

  /// Makes a timeline that animates the layer, with its content one after another.
  ///
  /// - Parameter content: Makes the timelines. Its argument is `AnimationTimeline`, as in `$0.opacity(to: 0)`.
  /// - Returns: A timeline. It doesn't keep the layer alive.
  func sequence(@ArrayBuilder<AnimationTimeline> _ content: (AnimationTimeline.Type) -> [AnimationTimeline]) -> AnimationTimeline {
    AnimationTimeline(content: .sequence(content(AnimationTimeline.self))).layer(self)
  }

  /// Makes a timeline that animates the layer, with its content at the same time.
  ///
  /// - Parameter content: The timelines to play together. The ones that already have a layer keep it.
  /// - Returns: A timeline that ends when the last one of its content ends. It doesn't keep the layer alive.
  func parallel(_ content: AnimationTimeline...) -> AnimationTimeline {
    AnimationTimeline(content: .parallel(content)).layer(self)
  }

  /// Makes a timeline that animates the layer, with its content at the same time.
  ///
  /// - Parameter content: Makes the timelines. Its argument is `AnimationTimeline`, as in `$0.opacity(to: 0)`.
  /// - Returns: A timeline that ends when the last one of its content ends. It doesn't keep the layer alive.
  func parallel(@ArrayBuilder<AnimationTimeline> _ content: (AnimationTimeline.Type) -> [AnimationTimeline]) -> AnimationTimeline {
    AnimationTimeline(content: .parallel(content(AnimationTimeline.self))).layer(self)
  }
}
