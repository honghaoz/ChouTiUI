//
//  SizedPathMorphTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/24/26.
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

import ChouTiTest

@testable import ChouTiUI

class SizedPathMorphTests: XCTestCase {

  private let size = CGSize(width: 100, height: 50)

  func test_progress() {
    // given: a morph that begins at 10 and takes 2 seconds
    let morph = makeMorph(to: Self.rect(scale: 2))

    // then: it's at the start before, and at the end after
    let progress = [9, 10, 10.5, 11, 12, 13].map { morph.progress(at: $0) }
    for (progress, expected) in zip(progress, [0, 0, 0.25, 0.5, 1, 1] as [CGFloat]) {
      expect(progress).to(beApproximatelyEqual(to: expected, within: 1e-5))
    }
  }

  func test_progress_uncommitted() {
    // given: a morph that begins at the commit
    let morph = makeMorph(to: Self.rect(scale: 2), beginTime: 0, commitTime: 20)

    // then: it's counted from there
    expect(morph.progress(at: 21)).to(beApproximatelyEqual(to: 0.5, within: 1e-5))
  }

  func test_path() {
    // the path on the way, at the size
    expect(self.makeMorph(to: Self.rect(scale: 2)).path(for: self.size, progress: 0.5)?.boundingBoxOfPath.size) == CGSize(width: 150, height: 75)
    // no path between different segments
    expect(self.makeMorph(to: { CGPath(ellipseIn: CGRect(origin: .zero, size: $0), transform: nil) }).path(for: self.size, progress: 0.5)) == nil
  }

  func test_pathAnimation() throws {
    // when: it's animated at a size
    let animation = try (makeMorph(to: Self.rect(scale: 2)).pathAnimation(for: size) as? CABasicAnimation).unwrap()

    // then: the animation goes from path to path with the morph's timing
    expect(animation.keyPath) == "path"
    expect((animation.fromValue as! CGPath).boundingBoxOfPath.size) == size // swiftlint:disable:this force_cast
    expect((animation.toValue as! CGPath).boundingBoxOfPath.size) == CGSize(width: 200, height: 100) // swiftlint:disable:this force_cast
    expect(animation.beginTime) == 10
    expect(animation.duration) == 2
  }

  // MARK: - Helpers

  /// Returns a change from a rectangle that takes 2 seconds.
  ///
  /// - Parameters:
  ///   - toPath: Returns the path to end at, for a size.
  ///   - beginTime: The time that it begins at.
  ///   - commitTime: The time of the commit if it isn't committed yet.
  /// - Returns: The change.
  private func makeMorph(to toPath: @escaping (CGSize) -> CGPath, beginTime: TimeInterval = 10, commitTime: TimeInterval = 0) -> SizedPathMorph {
    let animation = CABasicAnimation(keyPath: "progress")
    animation.fromValue = CGFloat(0)
    animation.toValue = CGFloat(1)
    animation.beginTime = beginTime
    animation.duration = 2
    animation.fillMode = .both
    return SizedPathMorph(fromPath: Self.rect(scale: 1), toPath: toPath, progressAnimation: animation, commitTime: commitTime)
  }

  /// Returns rectangles that are larger or smaller than the size.
  ///
  /// - Parameter scale: The scale of the size.
  /// - Returns: A block that returns the path for a size.
  private static func rect(scale: CGFloat) -> (CGSize) -> CGPath {
    { CGPath(rect: CGRect(x: 0, y: 0, width: $0.width * scale, height: $0.height * scale), transform: nil) }
  }
}
