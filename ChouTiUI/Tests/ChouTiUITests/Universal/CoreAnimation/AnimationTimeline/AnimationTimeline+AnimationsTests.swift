//
//  AnimationTimeline+AnimationsTests.swift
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

import QuartzCore

import ChouTi
@_spi(Private) import ComposeUI

import ChouTiTest

@testable import ChouTiUI

class AnimationTimeline_AnimationsTests: XCTestCase {

  /// The property changes that a timeline makes on a layer.
  private func propertyChanges(_ timeline: AnimationTimeline, on layer: CALayer = CALayer()) -> [AnimationTimeline.PropertyChange] {
    guard case .change(let propertyChanges) = timeline.content else {
      fail("expected a change")
      return []
    }
    return propertyChanges(layer)
  }

  func test_values() throws {
    // given: a change from and to a value for each property
    let transform = CATransform3DMakeScale(2, 2, 1)
    let changes: [(AnimationTimeline, keyPath: String, from: Any, to: Any)] = [
      (.anchorPoint(from: .zero, to: CGPoint(x: 1, y: 1)), "anchorPoint", CGPoint.zero, CGPoint(x: 1, y: 1)),
      (.scale(from: 1, to: 2), "transform.scale", CGFloat(1), CGFloat(2)),
      (.rotate(from: 1, to: 2), "transform.rotation.z", CGFloat(1), CGFloat(2)),
      (.opacity(from: 0.25, to: 0.5), "opacity", Float(0.25), Float(0.5)),
      (.color(from: .red, to: .blue), "backgroundColor", Color.red.cgColor, Color.blue.cgColor),
      (.cornerRadius(from: 1, to: 2), "cornerRadius", CGFloat(1), CGFloat(2)),
      (.borderColor(from: .red, to: .blue), "borderColor", Color.red.cgColor, Color.blue.cgColor),
      (.borderWidth(from: 1, to: 2), "borderWidth", CGFloat(1), CGFloat(2)),
      (.keyPath("zPosition", from: CGFloat(1), to: CGFloat(2)), "zPosition", CGFloat(1), CGFloat(2)),
    ]

    // then:
    for (change, expectedKeyPath, expectedFrom, expectedTo) in changes {
      let propertyChanges = propertyChanges(change)
      expect(propertyChanges.count) == 1
      switch try propertyChanges.first.unwrap() {
      case .value(let keyPath, let from, let to, _):
        expect(keyPath) == expectedKeyPath
        expect(from as? AnyHashable) == (expectedFrom as? AnyHashable)
        expect(to as? AnyHashable) == (expectedTo as? AnyHashable)
      case .geometry:
        fail("expected a value change for \(expectedKeyPath)")
      }
    }

    switch try propertyChanges(.transform(to: transform)).first.unwrap() {
    case .value(let keyPath, let from, let to, _):
      expect(keyPath) == "transform"
      expect(from == nil) == true
      expect((to as? CATransform3D).map { CATransform3DEqualToTransform($0, transform) }) == true
    case .geometry:
      fail("expected a value change")
    }
  }

  func test_shadow_changesOnlyTheGivenValues() {
    // given:
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 1, height: 1), transform: nil)

    func values(_ timeline: AnimationTimeline) -> [String: AnyHashable] {
      propertyChanges(timeline).reduce(into: [:]) { values, change in
        if case .value(let keyPath, _, let to, _) = change {
          values[keyPath] = to as? AnyHashable
        }
      }
    }

    // CoreGraphics and ChouTi both make CGSize hashable, so the expected values are cast at runtime like the actual ones
    // to compare with the same conformance
    func hashable(_ values: [String: Any]) -> [String: AnyHashable] {
      values.compactMapValues { $0 as? AnyHashable }
    }

    // then:
    expect(values(.shadow())) == [:]
    expect(values(.shadow(opacity: 0.5, offset: .zero))) == hashable(["shadowOpacity": Float(0.5), "shadowOffset": CGSize.zero])
    expect(values(.shadow(color: .red, opacity: 0.5, radius: 2, offset: .zero, path: path))) == hashable([
      "shadowColor": Color.red.cgColor,
      "shadowOpacity": Float(0.5),
      "shadowRadius": CGFloat(2),
      "shadowOffset": CGSize.zero,
      "shadowPath": path,
    ])
  }

  func test_geometry_isAdditive() {
    // given:
    func isAdditive(_ timeline: AnimationTimeline) -> [Bool] {
      propertyChanges(timeline).compactMap { change in
        switch change {
        case .geometry(_, _, _, let isAdditive):
          return isAdditive
        case .value:
          return nil
        }
      }
    }

    // then:
    expect(isAdditive(.frame(to: .zero))) == [true, true]
    expect(isAdditive(.move(to: .zero))) == [true]
    expect(isAdditive(.move(by: .zero))) == [true]
    expect(isAdditive(.resize(to: .zero))) == [true]
    expect(isAdditive(.resize(by: .zero))) == [true]
    expect(isAdditive(.frame(to: .zero, isAdditive: false))) == [false, false]
    expect(isAdditive(.move(to: .zero, isAdditive: false))) == [false]
    expect(isAdditive(.move(by: .zero, isAdditive: false))) == [false]
    expect(isAdditive(.resize(to: .zero, isAdditive: false))) == [false]
    expect(isAdditive(.resize(by: .zero, isAdditive: false))) == [false]
  }

  func test_frame_usesTheAnchorPoint() {
    // given:
    let layer = CALayer()
    layer.anchorPoint = CGPoint(x: 0, y: 1)

    // when:
    let changes = propertyChanges(.frame(to: CGRect(x: 10, y: 20, width: 30, height: 40)), on: layer)

    // then:
    let targets: [CGVector] = changes.compactMap { change in
      switch change {
      case .geometry(_, _, .value(let value), _):
        return value
      default:
        return nil
      }
    }
    expect(targets) == [CGVector(dx: 10, dy: 60), CGVector(dx: 30, dy: 40)]
  }

  func test_geometryProperty_boxing() {
    // given:
    let vector = CGVector(dx: 1, dy: 2)

    // then:
    for property in [AnimationTimeline.GeometryProperty.position, .size] {
      expect(property.unboxed(property.boxed(vector))) == vector
      expect(property.unboxed("not a value")) == nil
      expect(property.unboxed(nil)) == nil
    }
  }
}
