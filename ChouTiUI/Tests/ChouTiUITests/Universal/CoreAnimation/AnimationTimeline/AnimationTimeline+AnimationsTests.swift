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
    for (timeline, expectedKeyPath, expectedFrom, expectedTo) in changes {
      let changes = propertyChanges(timeline)
      expect(changes.map(\.keyPath)) == [expectedKeyPath]
      expect(changes.first?.from as? AnyHashable) == (expectedFrom as? AnyHashable)
      expect(changes.first?.to as? AnyHashable) == (expectedTo as? AnyHashable)
      expect(changes.first?.isOffset) == false
    }

    let change = try propertyChanges(.transform(to: transform)).first.unwrap()
    expect(change.keyPath) == "transform"
    expect(change.from == nil) == true
    expect((change.to as? CATransform3D).map { CATransform3DEqualToTransform($0, transform) }) == true
  }

  func test_shadow_changesOnlyTheGivenValues() {
    // given:
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 1, height: 1), transform: nil)

    func values(_ timeline: AnimationTimeline) -> [String: AnyHashable] {
      propertyChanges(timeline).reduce(into: [:]) { values, change in
        values[change.keyPath] = change.to as? AnyHashable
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

  func test_isAdditive() {
    // given:
    func isAdditive(_ timeline: AnimationTimeline) -> [Bool] {
      propertyChanges(timeline).map(\.isAdditive)
    }
    let path = CGPath(rect: CGRect(x: 0, y: 0, width: 1, height: 1), transform: nil)

    // then: numbers, points and sizes add up
    expect(isAdditive(.frame(to: .zero))) == [true, true]
    for timeline in [
      .move(to: .zero), .move(by: .zero), .resize(to: .zero), .resize(by: .zero), .anchorPoint(to: .zero), .scale(to: 1), .rotate(to: 1),
      .opacity(to: 1), .cornerRadius(to: 1), .borderWidth(to: 1), .shadow(opacity: 1), .shadow(radius: 1), .shadow(offset: .zero),
    ] as [AnimationTimeline] {
      expect(isAdditive(timeline)) == [true]
    }

    // then: others replace, and so does a key path that isn't known to add up
    for timeline in [
      .transform(to: CATransform3DIdentity), .color(to: .red), .borderColor(to: .red), .shadow(color: .red), .shadow(path: path),
      .keyPath("zPosition", to: 1.0), .keyPath("bounds", to: CGRect.zero),
    ] as [AnimationTimeline] {
      expect(isAdditive(timeline)) == [false]
    }
  }

  func test_additive_change() {
    // given:
    func change(_ isAdditive: Bool) -> AnimationTimeline.PropertyChange {
      AnimationTimeline.PropertyChange(keyPath: "zPosition", to: 1.0, isAdditive: isAdditive)
    }

    // then: a change that replaces can't be made to add up
    expect(change(true).additive(true).isAdditive) == true
    expect(change(true).additive(false).isAdditive) == false
    expect(change(false).additive(true).isAdditive) == false
    expect(AnimationTimeline.PropertyChange(keyPath: "bounds", to: CGRect.zero).isAdditive) == false
  }

  func test_offsets() throws {
    // given:
    let changes = propertyChanges(.move(from: CGPoint(x: 1, y: 2), by: CGVector(dx: 3, dy: 4))) + propertyChanges(.resize(from: CGSize(width: 5, height: 6), by: CGSize(width: 7, height: 8)))

    // then:
    expect(changes.map(\.keyPath)) == ["position", "bounds.size"]
    expect(changes.map(\.isOffset)) == [true, true]
    expect(changes[0].from as? CGPoint) == CGPoint(x: 1, y: 2)
    expect(changes[0].to as? CGPoint) == CGPoint(x: 3, y: 4)
    expect(changes[1].from as? CGSize) == CGSize(width: 5, height: 6)
    expect(changes[1].to as? CGSize) == CGSize(width: 7, height: 8)
  }

  func test_frame_usesTheAnchorPoint() {
    // given:
    let layer = CALayer()
    layer.anchorPoint = CGPoint(x: 0, y: 1)

    // when:
    let changes = propertyChanges(.frame(to: CGRect(x: 10, y: 20, width: 30, height: 40)), on: layer)

    // then:
    expect(changes.first?.to as? CGPoint) == CGPoint(x: 10, y: 60)
    expect(changes.last?.to as? CGSize) == CGSize(width: 30, height: 40)
  }
}
