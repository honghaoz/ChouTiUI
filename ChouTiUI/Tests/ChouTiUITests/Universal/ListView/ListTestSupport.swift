//
//  ListTestSupport.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ComposeUI

@testable import ChouTiUI

/// Makes a view that shows a row, as wide as a phone, and renders it.
///
/// - Parameters:
///   - row: The row.
///   - isSelected: Whether the row is selected.
/// - Returns: The view.
@MainActor
func makeRowView(_ row: ListRow, isSelected: Bool = false) -> ComposeView {
  let view = ComposeView {
    row.makeNode(isSelected: isSelected, listHighlight: .blue, onTap: { row.action?() })
      .frame(width: .flexible, height: row.testHeight)
  }
  view.frame = CGRect(x: 0, y: 0, width: 320, height: 200)
  view.refresh(animated: false)
  view.listButtons.forEach { $0.refresh(animated: false) }
  return view
}

/// Makes an empty image.
///
/// - Parameter size: The image's size.
/// - Returns: The image.
func makeImage(size: CGSize) -> Image {
  #if canImport(AppKit)
  return NSImage(size: size)
  #endif
  #if canImport(UIKit)
  return UIGraphicsImageRenderer(size: size).image { _ in }
  #endif
}

extension View {

  /// The subviews at all levels.
  var allSubviews: [View] {
    subviews + subviews.flatMap(\.allSubviews)
  }

  /// The buttons in the view, from top to bottom.
  var listButtons: [ButtonView] {
    allSubviews.compactMap { $0 as? ButtonView }.sorted { $0.convert($0.bounds, to: self).minY < $1.convert($1.bounds, to: self).minY }
  }

  /// The layers in the view and its subviews that aren't a view's own layer, with the view that shows each.
  ///
  /// The views are walked instead of only the layers, since AppKit doesn't connect the layers of views without a window.
  private var contentLayers: [(view: View, layer: CALayer)] {
    func layers(in layer: CALayer?) -> [CALayer] {
      (layer?.sublayers ?? []).filter { !($0.delegate is View) }.flatMap { [$0] + layers(in: $0) }
    }
    return ([self] + allSubviews).flatMap { view in layers(in: view.layer).map { (view, $0) } }
  }

  /// The frames of the separators from the view's top left corner, from top to bottom.
  var separatorFrames: [CGRect] {
    contentLayers
      .filter { $0.layer.backgroundColor == ListStyle.separatorColor.cgColor && $0.layer.bounds.height == ListStyle.separatorHeight }
      .map { $0.view.convert($0.layer.convert($0.layer.bounds, to: $0.view.layer), to: self) }
      // a scroll view's bounds move as it scrolls on UIKit, but not on AppKit
      .map { $0.offsetBy(dx: -bounds.minX, dy: -bounds.minY) }
      .sorted { $0.minY < $1.minY }
  }

  /// The layers of the marks, such as an arrow.
  var markLayers: [CAShapeLayer] {
    contentLayers.compactMap { $0.layer as? CAShapeLayer }.filter { $0.path != nil }
  }

  /// The layers with a background color, from bottom to top in each view.
  ///
  /// - Parameter color: The color.
  /// - Returns: The layers.
  func layers(withColor color: Color) -> [CALayer] {
    contentLayers.map(\.layer).filter { $0.backgroundColor == color.cgColor }
  }

  /// The background colors of the layers that fill the view, from bottom to top, such as a color highlight's.
  var highlightColors: [CGColor] {
    contentLayers.filter { $0.layer.frame.size == bounds.size }.compactMap(\.layer.backgroundColor)
  }

  /// The labels, in the order of their row's parts.
  var labels: [TextLabelView] {
    allSubviews.compactMap { $0 as? TextLabelView }
  }

  /// The views of the icons.
  var iconViews: [ImageView] {
    allSubviews.compactMap { $0 as? ImageView }
  }

  /// What a row's button shows, in no special order: the frame and the look of each text, icon, mark and highlight.
  var rowParts: Set<String> {
    let texts = zip(labels, textColors)
      .filter { label, _ in !label.isHidden } // ComposeUI can keep a label in place for later use
      .map { label, color in "\(label.frame) \(label.attributedString.string) \(color?.cgColor.components ?? [])" }
    let icons = iconViews.map { "\($0.frame) icon \($0.image?.size ?? .zero)" }
    let marks = markLayers.map { "\($0.frame) mark \($0.path?.boundingBox ?? .zero) \($0.fillColor?.components ?? [])" }
    let highlights = highlightLayers.map { "\($0.frame) highlight" }
    return Set(texts + icons + marks + highlights)
  }

  /// The colors of the labels' texts.
  var textColors: [Color?] {
    labels.map { $0.attributedString.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? Color }
  }

  /// The gradient layers of the blue highlights, without other gradients, such as the ones of a window on macOS.
  var highlightLayers: [CAGradientLayer] {
    let colors = [Color.hex("#058CF5").cgColor, Color.hex("#015DE6").cgColor]
    return contentLayers.compactMap { $0.layer as? CAGradientLayer }.filter { $0.colors as? [CGColor] == colors }
  }
}

extension ListRow {

  /// The height of the row in a list that is 320 points wide.
  var testHeight: CGFloat {
    height(width: 320, context: ComposeNodeLayoutContext(scaleFactor: 2))
  }
}
