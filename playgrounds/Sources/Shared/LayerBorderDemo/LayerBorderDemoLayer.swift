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

  var api: LayerBorderDemoAPI = .borderLayer
  var width: CGFloat = 3
  var offset: CGFloat = 0

  /// Whether the border has the larger one of its two sizes.
  var isLarge = false

  /// The timing of a change between the sizes.
  var timing: AnimationTiming = .easeInEaseOut(duration: 1)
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

  /// The shape, `nil` for a corner radius.
  fileprivate var shape: (any Shape)? {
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
      return SuperEllipse(cornerRadius: SuperEllipse.CornerRadius(topLeft: 4, topRight: 10, bottomRight: 16, bottomLeft: 22))
    case .someCorners:
      return Rectangle(cornerRadius: Constants.cornerRadius, roundingCorners: [.topLeft, .bottomRight])
    case .notOffsetable:
      return NotOffsetableRectangle(cornerRadius: Constants.cornerRadius)
    }
  }
}

/// A layer with a filled outline in the middle and a border along it.
final class LayerBorderDemoLayer: BaseCALayer {

  private let fillLayer = BaseCALayer()
  private let borderLayer = BorderLayer()
  private lazy var customContentLayer = Self.makeCustomContentLayer()

  private var isLarge: Bool?

  override init() {
    super.init()

    addSublayer(fillLayer)
    addSublayer(borderLayer)
  }

  override init(layer: Any) {
    super.init(layer: layer)
  }

  /// Shows a border. When only its size changes, the change animates.
  ///
  /// - Parameters:
  ///   - content: What the border is filled with.
  ///   - outline: The outline of the border.
  ///   - settings: The other settings of the border.
  func update(content: LayerBorderDemoContent, outline: LayerBorderDemoOutline, settings: LayerBorderDemoSettings) {
    fillLayer.backgroundColor = Color.systemGray.cgColor
    fillLayer.cornerRadius = outline == .cornerRadius ? Constants.cornerRadius : 0
    fillLayer.cornerCurve = .continuous
    fillLayer.shape = outline.shape

    fillLayer.contentsScale = contentsScale
    fillLayer.masksToBounds = settings.api == .clippedBorder
    fillLayer.border = settings.api == .borderLayer ? nil : border(content, width: settings.width)

    borderLayer.isHidden = settings.api != .borderLayer
    borderLayer.contentsScale = contentsScale
    borderLayer.borderWidth = settings.width
    borderLayer.borderContent = borderContent(content)
    if let shape = outline.shape {
      borderLayer.borderMask = .shape(shape, offset: settings.offset)
    } else {
      borderLayer.borderMask = .cornerRadius(Constants.cornerRadius, offset: settings.offset)
    }

    guard isLarge != settings.isLarge else {
      return
    }
    let isResize = isLarge != nil
    isLarge = settings.isLarge
    if isResize {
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
    let size = isLarge == true ? Constants.largeSize : Constants.smallSize
    return CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2, width: size.width, height: size.height)
  }

  private func border(_ content: LayerBorderDemoContent, width: CGFloat) -> Border? {
    switch borderContent(content) {
    case .color(let color):
      return Border(.color(color), width)
    case .gradient(let gradient):
      return Border(.gradient(gradient), width)
    case .layer:
      return nil
    }
  }

  private func borderContent(_ content: LayerBorderDemoContent) -> BorderLayer.BorderContent {
    switch content {
    case .solid:
      return .color(.systemBlue)
    case .linear:
      return .gradient(.linearGradient(LinearGradientColor(colors: Constants.gradientColors, startPoint: .topLeft, endPoint: .bottomRight)))
    case .radial:
      return .gradient(.radialGradient(RadialGradientColor(colors: Constants.gradientColors, centerPoint: .topLeft, endPoint: .bottomRight)))
    case .angular:
      return .gradient(.angularGradient(AngularGradientColor(colors: Constants.gradientColors + Constants.gradientColors.prefix(1), centerPoint: .center, aimingPoint: .right)))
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

  static let smallSize = CGSize(width: 60, height: 46)
  static let largeSize = CGSize(width: 92, height: 72)

  static let gradientColors: [Color] = [.systemRed, .systemYellow, .systemBlue]

  /// How many squares a side of the checkerboard has.
  static let checkerboardSize = 12
}
