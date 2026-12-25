//
//  TopHighlightLayerTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/6/26.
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
import QuartzCore

import ChouTi
@_spi(Private) import ComposeUI

import ChouTiTest

@testable import ChouTiUI

class TopHighlightLayerTests: XCTestCase {

  private var window: TestWindow!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    window.orderInOffScreen()
  }

  override func tearDown() {
    window.orderOutOffScreen()
    window = nil
    super.tearDown()
  }

  func test_init() {
    // given: a new layer
    let layer = TopHighlightLayer()

    // then: it fills its line with the even-odd rule and cuts what runs past its edges
    expect(layer.topCornerRadius) == 0
    expect(layer.fillRule) == .evenOdd
    expect(layer.masksToBounds) == true
    expect(layer.fillColor) == TopHighlightLayer.color()
    if #available(iOS 26.0, macOS 26.0, tvOS 26.0, visionOS 26.0, *) {
      expect(layer.preferredDynamicRange) == .high
    }
  }

  func test_path_followsSize() throws {
    // given: a layer
    let layer = TopHighlightLayer()

    // when: it gets a size
    layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    layer.layoutIfNeeded()

    // then: the line runs along its top edge
    var image = try Bitmap(path: layer.path.unwrap(), size: layer.bounds.size)
    expect(image.row(0)) == Array(repeating: true, count: 200)
    expect(image.row(1).contains(true)) == false

    // when: its size changes
    layer.frame = CGRect(x: 0, y: 0, width: 300, height: 100)
    layer.layoutIfNeeded()

    // then: the line runs along the new top edge
    image = try Bitmap(path: layer.path.unwrap(), size: layer.bounds.size)
    expect(image.row(0)) == Array(repeating: true, count: 300)
  }

  func test_path_followsCornerRadius() throws {
    // given: a layer with square corners
    let layer = TopHighlightLayer()
    layer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    layer.layoutIfNeeded()
    expect(try Bitmap(path: layer.path.unwrap(), size: layer.bounds.size).isFilled(x: 0, y: 0)) == true

    // when: its corners become round
    layer.topCornerRadius = 12

    // then: the line follows the round corners
    let image = try Bitmap(path: layer.path.unwrap(), size: layer.bounds.size)
    expect(image.isFilled(x: 0, y: 0)) == false
    expect(image.isFilled(x: 0, y: 9)) == true
  }

  func test_addTo() throws {
    // given: a host layer in a window
    let hostLayer = CALayer()
    hostLayer.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
    hostLayer.addSublayer(CALayer())
    window.layer.addSublayer(hostLayer)

    // when: the layer is added to it
    let layer = TopHighlightLayer()
    layer.topCornerRadius = 12
    layer.add(to: hostLayer)

    // then: it's above the host layer's sublayers, at its size
    expect(layer.superlayer) === hostLayer
    expect(hostLayer.sublayers?.last) === layer
    expect(layer.zPosition) > 0
    expect(layer.frame) == hostLayer.bounds

    // when: the host layer's size changes
    hostLayer.frame = CGRect(x: 0, y: 0, width: 300, height: 100)
    layer.layoutIfNeeded()

    // then: the layer and its line follow
    expect(layer.frame) == hostLayer.bounds
    expect(try layer.path.unwrap()) == TopHighlightLayer.path(size: CGSize(width: 300, height: 100), cornerRadius: 12)
    expect(layer.animationKeys()) == nil

    // when: the layer is taken away
    layer.removeFromSuperlayer()

    // then: it no longer follows the host layer
    expect(layer.superlayer) == nil
    hostLayer.frame = CGRect(x: 0, y: 0, width: 400, height: 100)
    expect(layer.frame.width) == 300
  }

  func test_addTo_animatedSize() throws {
    // given: a layer on a host layer
    let (hostLayer, layer) = makeHostLayer()

    // when: the host layer's size animates
    hostLayer.add(sizeAnimation(), forKey: "size")
    hostLayer.bounds.size.width = 300

    // then: the line follows the size on screen
    try expectLineOnScreen(of: layer, width: 200 ... 250)
  }

  func test_addTo_animatedSize_afterLayout() throws {
    // given: a layer on a host layer
    let (hostLayer, layer) = makeHostLayer()

    // when: the host layer lays out at its new size before the size's animation is added
    hostLayer.bounds.size.width = 300
    layer.layoutIfNeeded()
    hostLayer.add(sizeAnimation(), forKey: "size")

    // then: the line follows the size on screen
    try expectLineOnScreen(of: layer, width: 200 ... 250)
  }

  func test_addTo_animatedSize_paused() throws {
    // given: a layer on a host layer in the middle of a resize
    let (hostLayer, layer) = makeHostLayer()
    hostLayer.bounds.size.width = 300
    let animation = sizeAnimation()
    animation.timeOffset = animation.duration / 2
    hostLayer.add(animation, forKey: "size")
    try expectLineOnScreen(of: layer, width: 250 ... 270)

    // when: the resize is paused, by replacing its animation with a frozen one
    let pausedAnimation = sizeAnimation()
    pausedAnimation.speed = 0
    pausedAnimation.timeOffset = pausedAnimation.duration / 2
    hostLayer.add(pausedAnimation, forKey: "size")

    // then: the line is at the size on screen
    try expectLineOnScreen(of: layer, width: 249 ... 251)
  }

  func test_addTo_animatedSize_cancelled() throws {
    // given: a layer on a host layer in the middle of a resize
    let (hostLayer, layer) = makeHostLayer()
    hostLayer.bounds.size.width = 300
    hostLayer.add(sizeAnimation(), forKey: "size")
    try expectLineOnScreen(of: layer, width: 200 ... 250)

    // when: the resize is cancelled
    hostLayer.removeAllAnimations()

    // then: the line is at the final size, at rest
    try expectLineOnScreen(of: layer, width: 300 ... 300)
    expect(layer.animationKeys()) == nil
  }

  func test_path_noWidth() {
    // the path has the same points without a width, so that the line can grow from it
    let path = TopHighlightLayer.path(size: CGSize(width: 0, height: 100), cornerRadius: 12)
    let widePath = TopHighlightLayer.path(size: CGSize(width: 300, height: 100), cornerRadius: 12)
    expect(PathPoints(path).hasSameSegments(as: PathPoints(widePath))) == true
  }

  func test_addTo_animatedSize_fromNoWidth() throws {
    // given: a layer on a host layer that has no size yet
    let (hostLayer, layer) = makeHostLayer(size: .zero)

    // when: the host layer's size animates from no size
    let animation = sizeAnimation()
    animation.fromValue = CGSize.zero
    hostLayer.bounds.size = CGSize(width: 300, height: 100)
    hostLayer.add(animation, forKey: "size")

    // then: the line grows with the layer
    try expectLineOnScreen(of: layer, width: 1 ... 100)
  }

  func test_addTo_midResize() throws {
    // given: a host layer in the middle of a resize
    let (hostLayer, _) = makeHostLayer()
    hostLayer.bounds.size.width = 300
    hostLayer.add(sizeAnimation(), forKey: "size")
    wait(timeout: 0.1)

    // when: a layer is added to it
    let layer = TopHighlightLayer()
    layer.add(to: hostLayer)

    // then: the line follows the size on screen
    try expectLineOnScreen(of: layer, width: 200 ... 250)
  }

  func test_addTo_anotherHost_midResize() throws {
    // given: a layer on a host layer in the middle of a resize
    let (hostLayer, layer) = makeHostLayer()
    hostLayer.bounds.size.width = 300
    hostLayer.add(sizeAnimation(), forKey: "size")
    try expectLineOnScreen(of: layer, width: 200 ... 250)

    // when: it's added to another host layer
    let (anotherHostLayer, _) = makeHostLayer(size: CGSize(width: 50, height: 60))
    layer.add(to: anotherHostLayer)

    // then: the line leaves the resize too
    try expectLineOnScreen(of: layer, width: 50 ... 50)
  }

  func test_addTo_anotherHost() {
    // given: a layer on a host layer
    let layer = TopHighlightLayer()
    let hostLayer = CALayer()
    layer.add(to: hostLayer)

    // when: it's added to another host layer, and both resize
    let anotherHostLayer = CALayer()
    layer.add(to: anotherHostLayer)
    anotherHostLayer.bounds = CGRect(x: 0, y: 0, width: 200, height: 100)
    hostLayer.bounds = CGRect(x: 0, y: 0, width: 10, height: 10)

    // then: it follows the other host layer
    expect(layer.superlayer) === anotherHostLayer
    expect(layer.frame) == anotherHostLayer.bounds
  }

  #if os(macOS)
  func test_addTo_view() throws {
    for isFlipped in [false, true] {
      // given: a view in a window, whose y-axis goes up or down
      let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
      let view = isFlipped ? FlippedView(frame: CGRect(x: 0, y: 0, width: 200, height: 100)) : NSView(frame: CGRect(x: 0, y: 0, width: 200, height: 100))
      view.wantsLayer = true
      window.contentView = view
      let hostLayer = try view.layer.unwrap()
      expect(hostLayer.contentsAreFlipped()) == isFlipped

      // when: the layer is added to the view's layer
      let layer = TopHighlightLayer()
      layer.add(to: hostLayer)
      layer.layoutIfNeeded()

      // then: its y-axis goes down, so the line is along the view's top edge
      expect(layer.contentsAreFlipped()) == true
    }
  }
  #endif

  func test_path() {
    // given: the line of a layer with round corners
    let image = Bitmap(path: TopHighlightLayer.path(size: CGSize(width: 200, height: 100), cornerRadius: 12), size: CGSize(width: 200, height: 100))

    // then: it's along the top edge, 1 point tall
    expect(image.isFilled(x: 100, y: 0)) == true
    expect(image.isFilled(x: 100, y: 1)) == false

    // then: it goes down the round corners, and not past them
    expect(image.isFilled(x: 0, y: 0)) == false
    expect(image.isFilled(x: 199, y: 0)) == false
    expect(image.isFilled(x: 0, y: 9)) == true
    expect(image.isFilled(x: 199, y: 9)) == true
    expect((12 ..< 100).contains { image.isFilled(x: 0, y: $0) || image.isFilled(x: 199, y: $0) }) == false

    // then: nothing shows inside or along the bottom edge, where the rounded rectangles run past it
    expect((2 ..< 100).contains { image.row($0)[20 ..< 180].contains(true) }) == false
    expect(image.row(99).contains(true)) == false
  }

  func test_path_squareCorners() {
    // given: the line of a layer with square corners
    let image = Bitmap(path: TopHighlightLayer.path(size: CGSize(width: 200, height: 100), cornerRadius: 0), size: CGSize(width: 200, height: 100))

    // then: it's only the top row
    expect(image.row(0)) == Array(repeating: true, count: 200)
    expect((1 ..< 100).contains { image.row($0).contains(true) }) == false
  }

  func test_color() {
    // given: a color that can't be brighter than white
    // then: the line is white
    let white = TopHighlightLayer.color(allowsHighDynamicRange: false)
    expect(white.components) == [1, 1, 1, 1]
    expect(white.colorSpace?.name) == CGColorSpace.sRGB

    // given: a color that can be brighter than white
    let color = TopHighlightLayer.color()
    if #available(iOS 26.0, macOS 26.0, tvOS 26.0, visionOS 26.0, *) {
      // then: the line is twice as bright as white
      expect(color.contentHeadroom) == 2
      expect(color.components) == [2, 2, 2, 1]
      expect(color.colorSpace?.name) == CGColorSpace.extendedLinearSRGB
    } else {
      // then: the line is white, since the system doesn't support it
      expect(color) == white
    }
  }

  // MARK: - Helpers

  /// Returns a host layer in the window, with a layer on it.
  ///
  /// - Parameter size: The size of the host layer.
  /// - Returns: The host layer, and the highlight layer on it.
  private func makeHostLayer(size: CGSize = CGSize(width: 200, height: 100)) -> (hostLayer: CALayer, layer: TopHighlightLayer) {
    let hostLayer = CALayer()
    hostLayer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    hostLayer.frame = CGRect(origin: .zero, size: size)
    window.layer.addSublayer(hostLayer)
    let layer = TopHighlightLayer()
    layer.add(to: hostLayer)
    wait(timeout: 0.05)
    return (hostLayer, layer)
  }

  /// Returns an animation of the size, slow enough that the line and the layer are at about the same size in a test.
  ///
  /// - Returns: The animation, from a width of 200 to 300.
  private func sizeAnimation() -> CABasicAnimation {
    let animation = CABasicAnimation(keyPath: "bounds.size")
    animation.fromValue = CGSize(width: 200, height: 100)
    animation.toValue = CGSize(width: 300, height: 100)
    animation.duration = 20
    return animation
  }

  /// Expects the line on screen to be as wide as the layer on screen, a few times in a row.
  ///
  /// - Parameters:
  ///   - layer: The layer.
  ///   - width: The widths that the layer can have.
  private func expectLineOnScreen(of layer: TopHighlightLayer, width: ClosedRange<CGFloat>, file: StaticString = #filePath, line: UInt = #line) throws {
    wait(timeout: 0.2)
    for _ in 0 ..< 5 {
      wait(timeout: 0.02)
      let presentationLayer = try layer.presentation().unwrap(file: file, line: line)
      let layerWidth = presentationLayer.bounds.width
      expect(width.contains(layerWidth), file: file, line: line) == true
      expect(try presentationLayer.path.unwrap().boundingBoxOfPath.width, file: file, line: line).to(beApproximatelyEqual(to: layerWidth, within: 1))
    }
  }
}

#if os(macOS)
/// A view whose y-axis goes down.
private final class FlippedView: NSView {

  override var isFlipped: Bool { true }
}
#endif

/// A path drawn at 1 pixel per point, with the y-axis going down like the layer's.
private struct Bitmap {

  private let width: Int
  private let pixels: [UInt8]

  /// Draws a path with the even-odd rule.
  ///
  /// - Parameters:
  ///   - path: The path.
  ///   - size: The size of the drawing.
  init(path: CGPath, size: CGSize) {
    let width = Int(size.width)
    let height = Int(size.height)
    var pixels = [UInt8](repeating: 0, count: width * height)
    pixels.withUnsafeMutableBytes { buffer in
      let context = CGContext(
        data: buffer.baseAddress,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width,
        space: CGColorSpaceCreateDeviceGray(),
        bitmapInfo: CGImageAlphaInfo.none.rawValue
      )
      context?.translateBy(x: 0, y: size.height)
      context?.scaleBy(x: 1, y: -1)
      context?.setFillColor(gray: 1, alpha: 1)
      context?.addPath(path)
      context?.fillPath(using: .evenOdd)
    }
    self.width = width
    self.pixels = pixels
  }

  /// Returns whether a pixel is at least partly filled.
  ///
  /// - Parameters:
  ///   - x: The pixel's column.
  ///   - y: The pixel's row, from the top.
  /// - Returns: Whether the pixel is filled.
  func isFilled(x: Int, y: Int) -> Bool {
    pixels[y * width + x] > Constants.filledThreshold
  }

  /// Returns which pixels of a row are at least partly filled.
  ///
  /// - Parameter y: The row, from the top.
  /// - Returns: Whether each pixel is filled.
  func row(_ y: Int) -> [Bool] {
    (0 ..< width).map { isFilled(x: $0, y: y) }
  }

  // MARK: - Constants

  private enum Constants {

    /// The gray level above which a pixel counts as filled, so the faint edges of curves don't count.
    static let filledThreshold: UInt8 = 30
  }
}
