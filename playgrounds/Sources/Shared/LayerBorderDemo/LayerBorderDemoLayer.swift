//
//  LayerBorderDemoLayer.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/31/26.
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

import CoreGraphics
import QuartzCore

import ChouTi
@_spi(Private) import ComposeUI

import ChouTiUI

/// What a border in the demo is, and how its size changes.
struct LayerBorderDemoSettings {

  var api: LayerBorderDemoAPI = .border
  var width: CGFloat = 3
  var offset: CGFloat = 0

  /// Whether the border has the larger one of its two sizes.
  var isLarge = false

  /// Whether the border has the wide width instead of `width`.
  var isWide = false

  /// Which of its colors the border has, one of `LayerBorderDemoSettings.colorCount`.
  var colorIndex = 0

  /// Whether the outline has its other corners. An outline without corners stays the same.
  var hasOtherCorners = false

  /// Whether the border is removed.
  var isRemoved = false

  /// How many changes of the border and its outline animated. Each one increases it, so that a layer animates to the
  /// change once. Changes of the size always animate.
  var animationCount = 0

  /// The timing of the animations.
  var timing: AnimationTiming = .easeInEaseOut(duration: 1)

  static let colorCount = 3
}

/// What draws a border in the demo.
enum LayerBorderDemoAPI: String, CaseIterable {

  /// A `BorderLayer` above the filled layer.
  case borderLayer = "BorderLayer"

  /// The `border` of the filled layer.
  case border

  /// The `border` of the filled layer, which clips.
  case clippedBorder = "border, clips"

  /// The contents that the border can have.
  var contents: [LayerBorderDemoContent] {
    self == .borderLayer ? LayerBorderDemoContent.allCases : LayerBorderDemoContent.allCases.filter { $0 != .custom }
  }
}

/// What a border in the demo is filled with.
enum LayerBorderDemoContent: String, CaseIterable {

  case solid = "Solid Color"
  case linear = "Linear Gradient"
  case radial = "Radial Gradient"
  case angular = "Angular Gradient"
  case custom = "Custom Layer"
}

/// The outline of a border in the demo.
enum LayerBorderDemoOutline: String, CaseIterable {

  case cornerRadius = "Corner Radius"
  case capsule = "Capsule"
  case circle = "Circle"
  case ellipse = "Ellipse"
  case superEllipse = "SuperEllipse"
  case someCorners = "Two Corners"
  case notOffsetable = "Not Offsetable"

  /// Returns the shape, `nil` for a corner radius.
  ///
  /// - Parameter hasOtherCorners: Whether the shape has its other corners.
  /// - Returns: The shape.
  fileprivate func shape(hasOtherCorners: Bool) -> (any Shape)? {
    let cornerRadius = hasOtherCorners ? Constants.otherCornerRadius : Constants.cornerRadius
    switch self {
    case .cornerRadius:
      return nil
    case .capsule:
      return Capsule()
    case .circle:
      return Circle()
    case .ellipse:
      return Ellipse()
    case .superEllipse:
      return SuperEllipse(
        cornerRadius: hasOtherCorners
          ? SuperEllipse.CornerRadius(topLeft: 22, topRight: 16, bottomRight: 10, bottomLeft: 4)
          : SuperEllipse.CornerRadius(topLeft: 4, topRight: 10, bottomRight: 16, bottomLeft: 22)
      )
    case .someCorners:
      return Rectangle(cornerRadius: cornerRadius, roundingCorners: [.topLeft, .bottomRight])
    case .notOffsetable:
      return NotOffsetableRectangle(cornerRadius: cornerRadius)
    }
  }
}

/// A layer with a filled outline in the middle and a border along it.
final class LayerBorderDemoLayer: BaseCALayer {

  private let fillLayer = BaseCALayer()
  private let borderLayer = BorderLayer()
  private lazy var customContentLayer = Self.makeCustomContentLayer()

  private var isLarge = false
  private var animationCount = 0

  override init() {
    super.init()

    addSublayer(fillLayer)
    addSublayer(borderLayer)
  }

  override init(layer: Any) {
    super.init(layer: layer)
  }

  /// Shows a border. A change of its size animates, the other changes do when the settings have another animation count.
  ///
  /// - Parameters:
  ///   - content: What the border is filled with.
  ///   - outline: The outline of the border.
  ///   - settings: The other settings of the border.
  func update(content: LayerBorderDemoContent, outline: LayerBorderDemoOutline, settings: LayerBorderDemoSettings) {
    fillLayer.backgroundColor = Color.systemGray.cgColor
    fillLayer.cornerCurve = .continuous
    fillLayer.contentsScale = contentsScale
    fillLayer.masksToBounds = settings.api == .clippedBorder

    let shape = outline.shape(hasOtherCorners: settings.hasOtherCorners)
    let cornerRadius = settings.hasOtherCorners ? Constants.otherCornerRadius : Constants.cornerRadius
    let width = settings.isWide ? Constants.wideWidth : settings.width
    let borderContent = borderContent(content, colorIndex: settings.colorIndex)
    let border = settings.api == .borderLayer || settings.isRemoved ? nil : border(borderContent, width: width)
    let hasLayout = !fillLayer.bounds.isEmpty // a layer that scrolls into view has nothing to animate from yet
    let isAnimated = hasLayout && animationCount != settings.animationCount
    animationCount = settings.animationCount
    if isAnimated {
      if let shape {
        fillLayer.animateShape(to: shape, timing: settings.timing)
      } else {
        fillLayer.animate(keyPath: "cornerRadius", to: cornerRadius, timing: settings.timing)
      }
      fillLayer.animateBorder(to: border, timing: settings.timing)
    } else {
      fillLayer.shape = shape
      fillLayer.cornerRadius = shape == nil ? cornerRadius : 0
      fillLayer.border = border
    }

    borderLayer.isHidden = settings.api != .borderLayer || settings.isRemoved
    borderLayer.contentsScale = contentsScale
    borderLayer.borderWidth = width
    borderLayer.borderContent = borderContent
    if let shape {
      borderLayer.borderMask = .shape(shape, offset: settings.offset)
    } else {
      borderLayer.borderMask = .cornerRadius(cornerRadius, offset: settings.offset)
    }

    guard isLarge != settings.isLarge else {
      return
    }
    isLarge = settings.isLarge
    if hasLayout {
      fillLayer.animateFrame(to: borderFrame, timing: settings.timing)
      if borderLayer.isHidden {
        borderLayer.frame = borderFrame // its work for an animation would slow down the ones that show
      } else {
        borderLayer.animateFrame(to: borderFrame, timing: settings.timing)
      }
    } else {
      setNeedsLayout()
    }
  }

  override func layoutSublayers() {
    super.layoutSublayers()

    fillLayer.frame = borderFrame
    borderLayer.frame = borderFrame
  }

  private var borderFrame: CGRect {
    let size = isLarge ? Constants.largeSize : Constants.smallSize
    return CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2, width: size.width, height: size.height)
  }

  private func border(_ content: BorderLayer.BorderContent, width: CGFloat) -> Border? {
    switch content {
    case .color(let color):
      return Border(.color(color), width)
    case .gradient(let gradient):
      return Border(.gradient(gradient), width)
    case .layer:
      return nil
    }
  }

  /// Returns what a border is filled with.
  ///
  /// - Parameters:
  ///   - content: The content.
  ///   - colorIndex: `0` for the content's first color, `1` for another one, and `2` for a gradient instead of a solid
  ///     color or the other way around.
  private func borderContent(_ content: LayerBorderDemoContent, colorIndex: Int) -> BorderLayer.BorderContent {
    let isSwitched = colorIndex == 2
    let colors = colorIndex == 1 ? Constants.otherGradientColors : Constants.gradientColors
    switch content {
    case .solid where !isSwitched:
      return .color(colorIndex == 1 ? .systemRed : .systemBlue)
    case .linear where isSwitched,
         .radial where isSwitched,
         .angular where isSwitched:
      return .color(.systemBlue)
    case .solid,
         .linear:
      return .gradient(.linearGradient(LinearGradientColor(colors: colors, startPoint: .topLeft, endPoint: .bottomRight)))
    case .radial:
      return .gradient(.radialGradient(RadialGradientColor(colors: colors, centerPoint: .topLeft, endPoint: .bottomRight)))
    case .angular:
      return .gradient(.angularGradient(AngularGradientColor(colors: colors + colors.prefix(1), centerPoint: .center, aimingPoint: .right)))
    case .custom:
      return .layer(customContentLayer)
    }
  }

  /// Makes a layer with a checkerboard, which stretches with the layer's size.
  private static func makeCustomContentLayer() -> CALayer {
    let count = Constants.checkerboardSize
    let context = CGContext(data: nil, width: count, height: count, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    for row in 0 ..< count {
      for column in 0 ..< count {
        context?.setFillColor((row + column).isMultiple(of: 2) ? Color.systemOrange.cgColor : Color.systemPurple.cgColor)
        context?.fill(CGRect(x: column, y: row, width: 1, height: 1))
      }
    }

    let layer = CALayer()
    layer.contents = context?.makeImage()
    layer.magnificationFilter = .nearest
    return layer
  }
}

/// A rounded rectangle that only knows its own path.
private struct NotOffsetableRectangle: Shape {

  let cornerRadius: CGFloat

  func path(in rect: CGRect) -> CGPath {
    Rectangle(cornerRadius: cornerRadius).path(in: rect)
  }
}

private enum Constants {

  static let cornerRadius: CGFloat = 10
  static let otherCornerRadius: CGFloat = 3

  static let wideWidth: CGFloat = 10

  static let smallSize = CGSize(width: 60, height: 46)
  static let largeSize = CGSize(width: 92, height: 72)

  static let gradientColors: [Color] = [.systemRed, .systemYellow, .systemBlue]
  static let otherGradientColors: [Color] = [.systemGreen, .systemPurple, .systemOrange]

  /// How many squares a side of the checkerboard has.
  static let checkerboardSize = 12
}
