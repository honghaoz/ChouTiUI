//
//  AnimationTimeline+Animations.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 9/25/23.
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

// MARK: - Arrangement

public extension AnimationTimeline {

  /// Makes a timeline that plays its content one after another.
  ///
  /// - Parameter content: The timelines to play in order.
  /// - Returns: A timeline.
  static func sequence(_ content: AnimationTimeline...) -> AnimationTimeline {
    AnimationTimeline(content: .sequence(content))
  }

  /// Makes a timeline that plays its content one after another.
  ///
  /// - Parameter content: Makes the timelines. Its argument is `AnimationTimeline`, as in `$0.opacity(to: 0)`.
  /// - Returns: A timeline.
  static func sequence(@ArrayBuilder<AnimationTimeline> _ content: (AnimationTimeline.Type) -> [AnimationTimeline]) -> AnimationTimeline {
    AnimationTimeline(content: .sequence(content(AnimationTimeline.self)))
  }

  /// Makes a timeline that plays its content at the same time.
  ///
  /// - Parameter content: The timelines to play together.
  /// - Returns: A timeline that ends when the last one of its content ends.
  static func parallel(_ content: AnimationTimeline...) -> AnimationTimeline {
    AnimationTimeline(content: .parallel(content))
  }

  /// Makes a timeline that plays its content at the same time.
  ///
  /// - Parameter content: Makes the timelines. Its argument is `AnimationTimeline`, as in `$0.opacity(to: 0)`.
  /// - Returns: A timeline that ends when the last one of its content ends.
  static func parallel(@ArrayBuilder<AnimationTimeline> _ content: (AnimationTimeline.Type) -> [AnimationTimeline]) -> AnimationTimeline {
    AnimationTimeline(content: .parallel(content(AnimationTimeline.self)))
  }

  /// Makes a timeline that does nothing for a while.
  ///
  /// - Parameter duration: The time to wait, in seconds.
  /// - Returns: A timeline.
  static func delay(_ duration: TimeInterval) -> AnimationTimeline {
    ChouTi.assert(duration >= 0 && duration.isFinite, "the duration must be finite and not negative", metadata: ["duration": "\(duration)"])
    return AnimationTimeline(content: .delay(duration >= 0 && duration.isFinite ? duration : 0))
  }

  /// Makes a timeline that runs a block and takes no time.
  ///
  /// - Parameter block: The block to run on the main thread.
  /// - Returns: A timeline.
  static func execute(_ block: @escaping () -> Void) -> AnimationTimeline {
    AnimationTimeline(content: .block(block))
  }
}

// MARK: - Position and Size

public extension AnimationTimeline {

  /// Makes an animation of the frame.
  ///
  /// - Parameters:
  ///   - from: The frame to start from. `nil` to start from the current one.
  ///   - to: The frame to end at.
  ///   - isAdditive: Whether the change blends with the running animations. When it's `false`, the change removes them and
  ///     starts from what the layer shows.
  /// - Returns: A timeline.
  static func frame(from: CGRect? = nil, to: CGRect, isAdditive: Bool = true) -> AnimationTimeline {
    AnimationTimeline(content: .change { layer in
      [
        .geometry(.position, from: from.map { CGVector(layer.position(from: $0)) }, to: .value(CGVector(layer.position(from: to))), isAdditive: isAdditive),
        .geometry(.size, from: from.map { CGVector($0.size) }, to: .value(CGVector(to.size)), isAdditive: isAdditive),
      ]
    })
  }

  /// Makes an animation of the position.
  ///
  /// - Parameters:
  ///   - from: The position to start from. `nil` to start from the current one.
  ///   - to: The position to end at.
  ///   - isAdditive: Whether the change blends with the running animations. When it's `false`, the change removes them and
  ///     starts from what the layer shows.
  /// - Returns: A timeline.
  static func move(from: CGPoint? = nil, to: CGPoint, isAdditive: Bool = true) -> AnimationTimeline {
    geometry(.position, from: from.map { CGVector($0) }, to: .value(CGVector(to)), isAdditive: isAdditive)
  }

  /// Makes an animation that moves a layer from its current position.
  ///
  /// - Parameters:
  ///   - offset: The distance to move.
  ///   - isAdditive: Whether the change blends with the running animations. When it's `false`, the change removes them and
  ///     starts from what the layer shows.
  /// - Returns: A timeline.
  static func move(by offset: CGVector, isAdditive: Bool = true) -> AnimationTimeline {
    geometry(.position, from: nil, to: .offset(offset), isAdditive: isAdditive)
  }

  /// Makes an animation of the size, around the anchor point.
  ///
  /// - Parameters:
  ///   - from: The size to start from. `nil` to start from the current one.
  ///   - to: The size to end at.
  ///   - isAdditive: Whether the change blends with the running animations. When it's `false`, the change removes them and
  ///     starts from what the layer shows.
  /// - Returns: A timeline.
  static func resize(from: CGSize? = nil, to: CGSize, isAdditive: Bool = true) -> AnimationTimeline {
    geometry(.size, from: from.map { CGVector($0) }, to: .value(CGVector(to)), isAdditive: isAdditive)
  }

  /// Makes an animation that grows or shrinks a layer from its current size, around the anchor point.
  ///
  /// - Parameters:
  ///   - offset: The width and the height to add.
  ///   - isAdditive: Whether the change blends with the running animations. When it's `false`, the change removes them and
  ///     starts from what the layer shows.
  /// - Returns: A timeline.
  static func resize(by offset: CGSize, isAdditive: Bool = true) -> AnimationTimeline {
    geometry(.size, from: nil, to: .offset(CGVector(offset)), isAdditive: isAdditive)
  }

  private static func geometry(_ property: LayerGeometryProperty, from: CGVector?, to: LayerPropertyChange.Target, isAdditive: Bool) -> AnimationTimeline {
    AnimationTimeline(content: .change { _ in [.geometry(property, from: from, to: to, isAdditive: isAdditive)] })
  }

  /// Makes an animation of the anchor point.
  ///
  /// - Parameters:
  ///   - from: The anchor point to start from. `nil` to start from the current one.
  ///   - to: The anchor point to end at.
  /// - Returns: A timeline.
  static func anchorPoint(from: CGPoint? = nil, to: CGPoint) -> AnimationTimeline {
    keyPath("anchorPoint", from: from, to: to)
  }
}

// MARK: - Transform

public extension AnimationTimeline {

  /// Makes an animation of the whole transform.
  ///
  /// - Parameters:
  ///   - from: The transform to start from. `nil` to start from the current one.
  ///   - to: The transform to end at.
  /// - Returns: A timeline.
  static func transform(from: CATransform3D? = nil, to: CATransform3D) -> AnimationTimeline {
    keyPath("transform", from: from, to: to)
  }

  /// Makes an animation of the scale of the transform.
  ///
  /// A scale of 0 becomes a tiny one that doesn't show, since a transform scaled to 0 loses its rotation.
  ///
  /// - Parameters:
  ///   - from: The scale to start from. `nil` to start from the current one.
  ///   - to: The scale to end at.
  /// - Returns: A timeline.
  static func scale(from: CGFloat? = nil, to: CGFloat) -> AnimationTimeline {
    func rotatable(_ scale: CGFloat) -> CGFloat {
      scale == 0 ? Constants.tinyScale : scale
    }
    return keyPath("transform.scale", from: from.map(rotatable), to: rotatable(to))
  }

  /// Makes an animation of the rotation of the transform around the z axis.
  ///
  /// ```swift
  /// spinner.play(.rotate(from: 0, to: 2 * .pi).timing(.linear(duration: 1)).repeated())
  /// ```
  ///
  /// - Parameters:
  ///   - from: The angle to start from, in radians. `nil` to start from the current one, between -π and π.
  ///   - to: The angle to end at, in radians.
  /// - Returns: A timeline.
  static func rotate(from: CGFloat? = nil, to: CGFloat) -> AnimationTimeline {
    keyPath("transform.rotation.z", from: from, to: to)
  }
}

// MARK: - Appearance

public extension AnimationTimeline {

  /// Makes an animation of the opacity.
  ///
  /// - Parameters:
  ///   - from: The opacity to start from. `nil` to start from the current one.
  ///   - to: The opacity to end at.
  /// - Returns: A timeline.
  static func opacity(from: CGFloat? = nil, to: CGFloat) -> AnimationTimeline {
    keyPath("opacity", from: from.map { Float($0) }, to: Float(to))
  }

  /// Makes an animation of the background color.
  ///
  /// - Parameters:
  ///   - from: The color to start from. `nil` to start from the current one.
  ///   - to: The color to end at.
  /// - Returns: A timeline.
  static func color(from: Color? = nil, to: Color) -> AnimationTimeline {
    keyPath("backgroundColor", from: from?.cgColor, to: to.cgColor)
  }

  /// Makes an animation of the corner radius.
  ///
  /// - Parameters:
  ///   - from: The radius to start from. `nil` to start from the current one.
  ///   - to: The radius to end at.
  /// - Returns: A timeline.
  static func cornerRadius(from: CGFloat? = nil, to: CGFloat) -> AnimationTimeline {
    keyPath("cornerRadius", from: from, to: to)
  }

  /// Makes an animation of the border color.
  ///
  /// - Parameters:
  ///   - from: The color to start from. `nil` to start from the current one.
  ///   - to: The color to end at.
  /// - Returns: A timeline.
  static func borderColor(from: Color? = nil, to: Color) -> AnimationTimeline {
    keyPath("borderColor", from: from?.cgColor, to: to.cgColor)
  }

  /// Makes an animation of the border width.
  ///
  /// - Parameters:
  ///   - from: The width to start from. `nil` to start from the current one.
  ///   - to: The width to end at.
  /// - Returns: A timeline.
  static func borderWidth(from: CGFloat? = nil, to: CGFloat) -> AnimationTimeline {
    keyPath("borderWidth", from: from, to: to)
  }

  /// Makes an animation of the shadow. The values that are `nil` stay the same.
  ///
  /// - Parameters:
  ///   - color: The color to end at.
  ///   - opacity: The opacity to end at.
  ///   - radius: The radius to end at.
  ///   - offset: The offset to end at.
  ///   - path: The path to end at. It needs the same number of points as the current one.
  /// - Returns: A timeline.
  static func shadow(color: Color? = nil,
                     opacity: CGFloat? = nil,
                     radius: CGFloat? = nil,
                     offset: CGSize? = nil,
                     path: CGPath? = nil) -> AnimationTimeline
  {
    let values: [(keyPath: String, value: Any?)] = [
      ("shadowColor", color?.cgColor),
      ("shadowOpacity", opacity.map { Float($0) }),
      ("shadowRadius", radius),
      ("shadowOffset", offset),
      ("shadowPath", path),
    ]
    let changes = values.compactMap { keyPath, value in
      value.map { LayerPropertyChange.value(keyPath: keyPath, from: nil, to: $0) }
    }
    return AnimationTimeline(content: .change { _ in changes })
  }
}

// MARK: - Any Key Path

public extension AnimationTimeline {

  /// Makes an animation of any animatable property, such as `strokeEnd` of a `CAShapeLayer`.
  ///
  /// - Important: The values must have the property's type. Otherwise, a crash can occur.
  ///
  /// - Parameters:
  ///   - keyPath: The key path of the property.
  ///   - from: The value to start from. `nil` to start from the current one.
  ///   - to: The value to end at.
  /// - Returns: A timeline.
  static func keyPath(_ keyPath: String, from: Any? = nil, to: Any) -> AnimationTimeline {
    AnimationTimeline(content: .change { _ in [.value(keyPath: keyPath, from: from, to: to)] })
  }
}

// MARK: - Constants

private enum Constants {

  /// The scale to use for 0. A layer of 1000 points shows as 0.01 points.
  static let tinyScale: CGFloat = 1e-5
}
