//
//  HostBorderLayerTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 1/1/27.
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

@_spi(Private) @testable import ChouTiUI

class HostBorderLayerTests: XCTestCase {

  private let solidBorder = Border(.red, 2)
  private let gradientBorder = Border(LinearGradientColor([.red, .blue]), 2)

  private let long: AnimationTiming = .linear(duration: 10)

  private var window: TestWindow!
  private var hostLayer: CALayer!
  private var borderLayer: HostBorderLayer!

  override func setUp() {
    super.setUp()

    window = TestWindow()
    hostLayer = CALayer()
    hostLayer.delegate = CALayer.DisableImplicitAnimationDelegate.shared
    hostLayer.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
    hostLayer.cornerRadius = 12
    window.layer.addSublayer(hostLayer)
    borderLayer = HostBorderLayer()
    hostLayer.addFullSizeSublayer(borderLayer, corners: .host)
  }

  override func tearDown() {
    window = nil
    hostLayer = nil
    borderLayer = nil

    super.tearDown()
  }

  // MARK: - Show

  func test_solid_corners() throws {
    for isClipped in [false, true] {
      // when: it shows a solid border along round corners
      borderLayer.show(solidBorder, along: .corners(isClipped: isClipped))
      borderLayer.layoutIfNeeded()

      // then: the ring has the color, and runs past the edge when the host layer clips
      let ringLayer = try unwrap(borderLayer.sublayers?.first)
      let expansion: CGFloat = isClipped ? 1 : 0
      expect(self.borderLayer.sublayers?.count) == 1
      expect(self.borderLayer.mask) == nil
      expect(ringLayer.borderColor) == Color.red.cgColor
      expect(ringLayer.borderWidth) == 2 + expansion
      expect(ringLayer.frame) == hostLayer.bounds.expanded(by: expansion)
      expect(ringLayer.cornerRadius) == 12 + expansion
    }
  }

  func test_solid_shape() throws {
    // when: it shows a solid border along a shape
    let pathTracker = makePathTracker()
    borderLayer.show(solidBorder, along: .shape(pathTracker))
    borderLayer.layoutIfNeeded()

    // then: the ring is a stroke along the path, the host layer cuts off its outer half
    let ringLayer = try unwrap(borderLayer.sublayers?.first as? CAShapeLayer)
    expect(self.borderLayer.sublayers?.count) == 1
    expect(self.borderLayer.mask) == nil
    expect(ringLayer.strokeColor) == Color.red.cgColor
    expect(ringLayer.fillColor) == nil
    expect(ringLayer.lineWidth) == 4
    expect(ringLayer.path) == Ellipse().path(in: hostLayer.bounds)
  }

  func test_gradient() throws {
    let pathTracker = makePathTracker()
    for (hostEdge, width) in [(.corners(isClipped: false), 2), (.corners(isClipped: true), 3), (.shape(pathTracker), 4)] as [(HostBorderLayer.HostEdge, CGFloat)] {
      // when: it shows a gradient
      borderLayer.show(gradientBorder, along: hostEdge)
      borderLayer.layoutIfNeeded()

      // then: the ring cuts the border from the gradient, which runs past the edge
      let fillLayer = try unwrap(borderLayer.sublayers?.first)
      expect(self.borderLayer.sublayers?.count) == 1
      expect(fillLayer.background) == gradientBorder.color
      expect(fillLayer.frame) == hostLayer.bounds.expanded(by: 1)
      let ringLayer = try unwrap(borderLayer.mask)
      expect((ringLayer as? CAShapeLayer)?.lineWidth ?? ringLayer.borderWidth) == width
    }
  }

  func test_show_keepsLayers() throws {
    for border in [solidBorder, gradientBorder] {
      // given: a border
      borderLayer.show(border, along: .corners(isClipped: false))
      borderLayer.layoutIfNeeded()
      let contentLayer = try unwrap(borderLayer.sublayers?.first)
      let maskLayer = borderLayer.mask

      // when: only the width changes
      borderLayer.show(Border(border.color, 5), along: .corners(isClipped: true))
      borderLayer.layoutIfNeeded()

      // then: the layers stay
      expect(self.borderLayer.sublayers) == [contentLayer]
      expect(self.borderLayer.mask) === maskLayer
    }
  }

  func test_contentsScale() {
    for border in [solidBorder, gradientBorder] {
      for scale in [1, 3] as [CGFloat] {
        // when: the scale changes
        borderLayer.show(border, along: .corners(isClipped: false))
        borderLayer.contentsScale = scale
        borderLayer.layoutIfNeeded()

        // then: the layers follow
        expect(self.borderLayer.sublayers?.map(\.contentsScale)) == [scale]
        expect(self.borderLayer.mask?.contentsScale ?? scale) == scale
      }
    }
  }

  func test_hitTest() throws {
    // given: a border on screen
    borderLayer.show(solidBorder, along: .corners(isClipped: false))
    CATransaction.flush()

    // then: a point on it doesn't hit it, also in the copy on screen
    expect(self.borderLayer.hitTest(CGPoint(x: 50, y: 1))) == nil
    expect(try unwrap(self.borderLayer.presentation()).hitTest(CGPoint(x: 50, y: 1))) == nil
  }

  // MARK: - Animations

  func test_animate_solidToSolid() throws {
    // given: a solid border
    borderLayer.show(solidBorder, along: .corners(isClipped: true))
    expect(self.borderLayer.isAnimating) == false
    expect(self.borderLayer.animatingColor) == nil

    // when: it animates to another one, from the color on screen
    borderLayer.animate(from: .green, to: Border(.blue, 10), timing: long)

    // then: the ring animates both
    let ringLayer = try unwrap(borderLayer.sublayers?.first)
    let color = try unwrap(ringLayer.animation(forKey: "borderColor") as? CABasicAnimation)
    expect(Color.from(cgColor: color.fromValue as! CGColor)) == .green // swiftlint:disable:this force_cast
    expect((ringLayer.animation(forKey: "borderWidth") as? CABasicAnimation)?.fromValue as? CGFloat) == -8
    expect(ringLayer.borderWidth) == 11
    expect(self.borderLayer.isAnimating) == true
    expect(self.borderLayer.animatingColor) != nil

    // then: a layout pass keeps the new border and the animations
    borderLayer.layoutIfNeeded()
    expect(ringLayer.borderColor) == Color.blue.cgColor
    expect(ringLayer.animationKeys()?.count) == 2
  }

  func test_animate_solidToGradient() throws {
    // given: a solid border
    borderLayer.show(solidBorder, along: .corners(isClipped: false))

    // when: it animates to a gradient
    borderLayer.animate(from: nil, to: gradientBorder, timing: long)

    // then: the gradient starts with the solid color, and the ring is its mask
    let gradientLayer = try unwrap(borderLayer.sublayers?.first?.backgroundGradientLayer)
    let colors = try unwrap(gradientLayer.animation(forKey: "colors") as? CABasicAnimation)
    expect((colors.fromValue as? [CGColor])?.map { Color.from(cgColor: $0) }) == [.red, .red]
    expect(self.borderLayer.mask) != nil
    expect(self.borderLayer.animatingColor) == nil
  }

  func test_animate_end() {
    // given: a gradient border
    var endCount = 0
    borderLayer.onAnimationEnd = { endCount += 1 }
    borderLayer.show(gradientBorder, along: .corners(isClipped: false))

    // when: it animates to a solid color
    borderLayer.animate(from: nil, to: solidBorder, timing: .linear(duration: 0.05))
    borderLayer.layoutIfNeeded()

    // then: the ring is the mask until the end, and has the color itself after that
    expect(self.borderLayer.mask) != nil
    expect(endCount).toEventually(beEqual(to: 1))
    borderLayer.setNeedsLayout()
    borderLayer.layoutIfNeeded()
    expect(self.borderLayer.mask) == nil
    expect(self.borderLayer.sublayers?.first?.borderColor) == Color.red.cgColor
  }

  func test_edgeChanges_midAnimation() throws {
    // given: a border that is animating
    borderLayer.show(solidBorder, along: .corners(isClipped: false))
    borderLayer.animate(from: nil, to: Border(.blue, 10), timing: long)

    // when: the host layer gets a shape
    let pathTracker = makePathTracker()
    borderLayer.show(Border(.blue, 10), along: .shape(pathTracker))
    borderLayer.layoutIfNeeded()

    // then: the animations go on in the new ring, at twice the width
    let ringLayer = try unwrap(borderLayer.sublayers?.first as? CAShapeLayer)
    expect((ringLayer.animation(forKey: "lineWidth") as? CABasicAnimation)?.fromValue as? CGFloat) == -16
    expect(ringLayer.animation(forKey: "strokeColor")) != nil
    expect(self.borderLayer.isAnimating) == true
  }

  func test_takeOverAnimations() throws {
    for (border, count) in [(solidBorder, 2), (gradientBorder, 1)] {
      // given: a native border that is animating
      let nativeBorder = BorderRing(nativeBorderOf: hostLayer)
      nativeBorder.animateWidth(to: 2, timing: long, completion: {})
      nativeBorder.animateColor(from: .green, to: .red, timing: long)

      // when: the border layer takes its place
      let borderLayer = HostBorderLayer()
      hostLayer.addFullSizeSublayer(borderLayer, corners: .host)
      borderLayer.show(border, along: .corners(isClipped: false))
      borderLayer.takeOverAnimations(from: nativeBorder)

      // then: it has the animations, the color only when the ring has one
      let ringLayer = try unwrap(borderLayer.mask ?? borderLayer.sublayers?.first)
      expect(ringLayer.animationKeys()?.count) == count
      expect(borderLayer.isAnimating) == true
      expect(nativeBorder.isAnimating) == false
      borderLayer.removeFromSuperlayer()
    }
  }

  // MARK: - Helpers

  /// Makes the tracker of an ellipse that the host layer is cut to.
  private func makePathTracker() -> SizedPathTracker {
    let maskLayer = CAShapeLayer()
    let pathTracker = SizedPathTracker(hostLayer: hostLayer, pathLayer: maskLayer, sizedPath: { Ellipse().path(in: CGRect(origin: .zero, size: $0)) })
    hostLayer.setFullSizeMask(maskLayer)
    return pathTracker
  }
}
