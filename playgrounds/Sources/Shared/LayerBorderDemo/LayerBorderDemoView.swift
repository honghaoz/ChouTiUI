//
//  LayerBorderDemoView.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi
import ComposeUI

import ChouTiUI

/// A view with a border for each content and outline, and controls that change and animate all of them.
final class LayerBorderDemoView: BaseView {

  /// A choice between a few options.
  private struct Picker {

    let title: String
    let options: [String]
    let selectedIndex: Int
    let select: (Int) -> Void
  }

  private var settings = LayerBorderDemoSettings()
  private var isSpring = false
  private var isSlow = false

  /// The number of pixels in a point, `0` until the view knows its display.
  private var displayScale: CGFloat = 0 {
    didSet {
      if displayScale != oldValue {
        updateWidthPicker()
      }
    }
  }

  private lazy var pickers = [
    makeWidthPicker(),
    Picker(title: "Offset", options: Constants.offsets.map { "\(Int($0))" }, selectedIndex: 2) { [weak self] in
      self?.settings.offset = Constants.offsets[$0]
    },
    Picker(title: "Timing", options: ["Ease", "Spring"], selectedIndex: 0) { [weak self] in
      self?.isSpring = $0 == 1
    },
    Picker(title: "Speed", options: ["Normal", "Slow"], selectedIndex: 0) { [weak self] in
      self?.isSlow = $0 == 1
    },
    Picker(title: "API", options: LayerBorderDemoAPI.allCases.map(\.rawValue), selectedIndex: 1) { [weak self] in
      self?.settings.api = LayerBorderDemoAPI.allCases[$0]
    },
  ]

  /// The buttons that animate all borders. `BorderLayer` only animates its size.
  private lazy var actions: [(title: String, action: () -> Void)] = [
    ("Resize", { [weak self] in self?.resize() }),
    ("Resize and Turn Back", { [weak self] in self?.resizeAndTurnBack() }),
    ("Width", { [weak self] in self?.animate { $0.isWide.toggle() } }),
    ("Color", { [weak self] in self?.animate { $0.colorIndex = ($0.colorIndex + 1) % LayerBorderDemoSettings.colorCount } }),
    ("Corners", { [weak self] in self?.animate { $0.hasOtherCorners.toggle() } }),
    ("On/Off", { [weak self] in self?.animate { $0.isRemoved.toggle() } }),
  ]

  private lazy var pickerControls = pickers.indices.map { makeControl(for: pickers[$0], tag: $0) }
  private lazy var actionControls = actions.indices.map { makeButton(title: actions[$0].title, tag: $0) }

  private lazy var bordersView = ComposeView { [weak self] in
    if let self {
      self.makeBorders()
    }
  }

  private lazy var controlsView = ComposeView { [weak self] in
    if let self {
      self.makeControls()
    }
  }

  init() {
    super.init(frame: .zero)

    addSubview(bordersView)
    addSubview(controlsView)
    updateOffsetControl()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  #if canImport(AppKit)
  override var isFlipped: Bool { true }

  override func viewDidChangeBackingProperties() {
    super.viewDidChangeBackingProperties()
    needsLayout = true
  }

  override func layout() {
    super.layout()
    displayScale = window?.backingScaleFactor ?? displayScale
    layoutViews()
  }
  #endif

  #if canImport(UIKit)
  override func layoutSubviews() {
    super.layoutSubviews()
    displayScale = traitCollection.displayScale
    layoutViews()
  }
  #endif

  private func layoutViews() {
    let controlsHeight = Constants.controlHeight * CGFloat(pickers.count + 2) + Constants.spacing * CGFloat(pickers.count + 3)
    let bordersHeight = max(0, bounds.height - controlsHeight)
    bordersView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: bordersHeight)
    controlsView.frame = CGRect(x: 0, y: bordersHeight, width: bounds.width, height: controlsHeight)
  }

  // MARK: - Content

  @ComposeContentBuilder
  private func makeBorders() -> ComposeContent {
    let outlines = LayerBorderDemoOutline.allCases
    let columnCount = max(1, Int(bounds.width / Constants.cellSize.width))

    VStack(spacing: Constants.spacing) {
      for content in settings.api.contents {
        LabelNode(content.rawValue)
          .font(.systemFont(ofSize: 15, weight: .bold))
        for start in stride(from: 0, to: outlines.count, by: columnCount) {
          HStack {
            for outline in outlines[start...].prefix(columnCount) {
              self.makeBorder(content: content, outline: outline)
            }
          }
        }
      }
    }
    .padding(Constants.spacing)
  }

  private func makeBorder(content: LayerBorderDemoContent, outline: LayerBorderDemoOutline) -> ComposeNode {
    let settings = settings
    return VStack {
      LayerNode<LayerBorderDemoLayer>(update: { layer, _ in
        layer.update(content: content, outline: outline, settings: settings)
      })
      LabelNode(outline.rawValue)
        .font(.systemFont(ofSize: 11))
    }
    .frame(Constants.cellSize)
  }

  @ComposeContentBuilder
  private func makeControls() -> ComposeContent {
    VStack(spacing: Constants.spacing) {
      for (picker, control) in zip(pickers, pickerControls) {
        HStack(spacing: Constants.spacing) {
          LabelNode(picker.title)
            .font(.systemFont(ofSize: 13))
            .frame(width: Constants.pickerTitleWidth, height: Constants.controlHeight)
          ViewNode(control)
            .flexibleSize()
            .frame(width: Constants.pickerWidth, height: Constants.controlHeight)
        }
      }
      for controls in [actionControls.prefix(Constants.resizeActionCount), actionControls.dropFirst(Constants.resizeActionCount)] {
        HStack(spacing: Constants.spacing) {
          for control in controls {
            ViewNode(control)
          }
        }
        .frame(width: .flexible, height: Constants.controlHeight)
      }
    }
  }

  // MARK: - Width

  /// Makes a picker with the thin borders of the display, in pixels and in points.
  private func makeWidthPicker() -> Picker {
    let pixel = 1 / max(displayScale, 1)
    var widths: [(title: String, width: CGFloat)] = []
    for (title, width) in [("1 px", pixel), ("1 pt", 1), ("3 pt", Constants.defaultWidth), ("2 px", 2 * pixel), ("0.5 pt", 0.5)] {
      // 2 pixels are a point at 2x, for example
      if !widths.contains(where: { $0.width == width }) {
        widths.append((title, width))
      }
    }
    widths.sort { $0.width < $1.width }

    let selectedIndex = widths.firstIndex { $0.width == Constants.defaultWidth } ?? 0
    return Picker(title: "Width (\(Int(displayScale))x)", options: widths.map(\.title), selectedIndex: selectedIndex) { [weak self] in
      self?.settings.width = widths[$0].width
    }
  }

  private func updateWidthPicker() {
    pickers[0] = makeWidthPicker()
    pickerControls[0] = makeControl(for: pickers[0], tag: 0)
    settings.width = Constants.defaultWidth
    controlsView.refresh(animated: false)
    bordersView.refresh(animated: false)
  }

  // MARK: - Animations

  private func resize() {
    settings.timing = timing
    settings.isLarge.toggle()
    bordersView.refresh(animated: false)
  }

  /// Animates a change of the borders other than their size.
  private func animate(_ change: (inout LayerBorderDemoSettings) -> Void) {
    change(&settings)
    settings.timing = timing
    settings.animationCount += 1
    bordersView.refresh(animated: false)
  }

  private var timing: AnimationTiming {
    let speed: CGFloat = isSlow ? Constants.slowSpeed : 1
    return isSpring
      ? .spring(dampingRatio: Constants.springDampingRatio, response: Constants.springResponse, speed: speed)
      : .easeInEaseOut(duration: Constants.easeDuration, speed: speed)
  }

  private func resizeAndTurnBack() {
    resize()
    delay(Constants.turnBackDelay / (isSlow ? Constants.slowSpeed : 1)) { [weak self] in
      self?.resize()
    }
  }

  // MARK: - Native Controls

  #if canImport(AppKit)
  private func makeControl(for picker: Picker, tag: Int) -> NSSegmentedControl {
    let control = NSSegmentedControl(labels: picker.options, trackingMode: .selectOne, target: self, action: #selector(pickerChanged(_:)))
    control.segmentDistribution = .fillEqually
    control.selectedSegment = picker.selectedIndex
    control.tag = tag
    return control
  }

  @objc private func pickerChanged(_ sender: NSSegmentedControl) {
    select(sender.selectedSegment, inPickerAt: sender.tag)
  }

  private func makeButton(title: String, tag: Int) -> NSButton {
    let button = NSButton(title: title, target: self, action: #selector(buttonPressed(_:)))
    button.tag = tag
    button.sizeToFit()
    return button
  }
  #endif

  #if canImport(UIKit)
  private func makeControl(for picker: Picker, tag: Int) -> UISegmentedControl {
    let control = UISegmentedControl(items: picker.options)
    control.addTarget(self, action: #selector(pickerChanged(_:)), for: .valueChanged)
    control.selectedSegmentIndex = picker.selectedIndex
    control.tag = tag
    return control
  }

  @objc private func pickerChanged(_ sender: UISegmentedControl) {
    select(sender.selectedSegmentIndex, inPickerAt: sender.tag)
  }

  private func makeButton(title: String, tag: Int) -> UIButton {
    let button = UIButton(type: .system)
    button.setTitle(title, for: .normal)
    button.addTarget(self, action: #selector(buttonPressed(_:)), for: .touchUpInside)
    button.tag = tag
    button.sizeToFit()
    return button
  }
  #endif

  private func select(_ index: Int, inPickerAt pickerIndex: Int) {
    pickers[pickerIndex].select(index)
    updateOffsetControl()
    bordersView.refresh(animated: false)
  }

  private func updateOffsetControl() {
    pickerControls[1].isEnabled = settings.api == .borderLayer // `CALayer.border` has no offset
  }

  @objc private func buttonPressed(_ sender: View) {
    actions[sender.tag].action()
  }

  // MARK: - Constants

  private enum Constants {

    static let defaultWidth: CGFloat = 3
    static let offsets: [CGFloat] = [-10, -3, 0, 3, 10]

    static let easeDuration: TimeInterval = 1
    static let springDampingRatio: CGFloat = 0.5
    static let springResponse: CGFloat = 0.6
    static let slowSpeed: CGFloat = 0.2

    /// How long a resize runs before it turns back, at the normal speed.
    static let turnBackDelay: TimeInterval = 0.4

    /// The size of a border's cell, with room for the largest border and its title.
    static let cellSize = CGSize(width: 120, height: 124)

    /// How many of the buttons resize, which are in the first row.
    static let resizeActionCount = 2

    static let spacing: CGFloat = 8
    static let controlHeight: CGFloat = 30
    static let pickerTitleWidth: CGFloat = 70
    static let pickerWidth: CGFloat = 270
  }
}
