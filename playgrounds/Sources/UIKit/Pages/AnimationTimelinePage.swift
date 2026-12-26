//
//  AnimationTimelinePage.swift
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

#if !os(tvOS)

import UIKit

import ChouTi

import ChouTiUI

/// A page that plays `AnimationTimeline` demos on two squares.
final class AnimationTimelinePage: BaseView, NavigationPageType {

  private let stage = UIView()
  private let left = BaseCALayer()
  private let right = BaseCALayer()
  private let buttonGrid = UIStackView()

  private var playback: AnimationTimeline.Playback?

  init() {
    super.init(frame: .zero)

    navigationTitle = "Animation Timeline"
    backgroundColor = .systemBackground

    addSubview(stage)
    for square in [left, right] {
      square.cornerRadius = 16
      square.shadowColor = UIColor.systemGray.cgColor
      square.shadowRadius = 8
      stage.layer.addSublayer(square)
    }
    resetSquares()

    buttonGrid.axis = .vertical
    buttonGrid.spacing = Constants.buttonSpacing
    buttonGrid.distribution = .fillEqually
    addSubview(buttonGrid)

    let demoButtons = Demo.all.map { demo in
      makeButton(demo.title) { [weak self] in self?.play(demo) }
    }
    for index in stride(from: 0, to: demoButtons.count, by: 2) {
      let row = UIStackView(arrangedSubviews: Array(demoButtons[index...].prefix(2)))
      row.spacing = Constants.buttonSpacing
      row.distribution = .fillEqually
      buttonGrid.addArrangedSubview(row)
    }
    buttonGrid.addArrangedSubview(makeButton("Stop") { [weak self] in self?.playback?.stop() })
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  override func layoutSubviews() {
    super.layoutSubviews()

    let x = (bounds.width - Constants.stageSize.width) / 2
    stage.frame = CGRect(origin: CGPoint(x: x, y: NavigationBar.defaultHeight), size: Constants.stageSize)
    buttonGrid.frame = CGRect(x: x, y: stage.frame.maxY, width: stage.frame.width, height: Constants.buttonGridHeight)
  }

  // MARK: - Private

  private func play(_ demo: Demo) {
    playback?.stop()
    resetSquares()
    playback = demo.makeTimeline(left, right).play()
  }

  /// Puts the squares back to their first look.
  private func resetSquares() {
    for (square, x, color) in [(left, 0, UIColor.systemBlue), (right, 180, .systemOrange)] {
      square.transform = CATransform3DIdentity
      square.frame = CGRect(x: x, y: 32, width: 80, height: 80)
      square.backgroundColor = color.cgColor
      square.shadowOpacity = 0
      square.shadowOffset = .zero
    }
  }

  private func makeButton(_ title: String, action: @escaping () -> Void) -> UIButton {
    UIButton(configuration: .tinted(), primaryAction: UIAction(title: title) { _ in action() })
  }

  // MARK: - Constants

  private enum Constants {

    static let stageSize = CGSize(width: 320, height: 264)

    static let buttonGridHeight: CGFloat = 252

    static let buttonSpacing: CGFloat = 8
  }
}

/// A timeline to play on the two squares.
private struct Demo {

  let title: String
  let makeTimeline: (_ left: CALayer, _ right: CALayer) -> AnimationTimeline

  static let all = [
    Demo(title: "Sequence") { left, _ in
      left.sequence(
        .move(by: CGVector(dx: 60, dy: 0)),
        .delay(0.3),
        .move(by: CGVector(dx: -60, dy: 0)),
        .color(to: .systemPink)
      )
    },
    Demo(title: "Parallel") { left, _ in
      left.sequence {
        $0.parallel {
          $0.move(by: CGVector(dx: 60, dy: 60))
          $0.scale(to: 1.3)
          $0.rotate(to: .pi / 2)
        }
        $0.parallel {
          $0.move(by: CGVector(dx: -60, dy: -60))
          $0.scale(to: 1)
          $0.rotate(to: 0)
        }
      }
    },
    // the right square starts half a second before the left one ends
    Demo(title: "Overlap") { left, right in
      AnimationTimeline.sequence(
        left.sequence(.move(by: CGVector(dx: 0, dy: 120))),
        right.sequence(.move(by: CGVector(dx: 0, dy: 120))).offset(-0.5)
      )
      .timing(.easeInEaseOut(duration: 1))
    },
    // the left square curves to the right, and the right one turns sharply
    Demo(title: "Blend or Replace") { left, right in
      AnimationTimeline.parallel(
        left.parallel(
          .move(by: CGVector(dx: 0, dy: 120)),
          .move(by: CGVector(dx: 60, dy: 0)).delay(0.75)
        ),
        right.parallel(
          .move(by: CGVector(dx: 0, dy: 120)),
          .move(by: CGVector(dx: 60, dy: 0), isAdditive: false).delay(0.75)
        )
      )
      .timing(.easeInEaseOut(duration: 1.5))
    },
    Demo(title: "Shared") { left, right in
      let pulse = AnimationTimeline.sequence(.scale(to: 1.3), .scale(to: 1))
        .timing(.easeInEaseOut(duration: 0.4))
        .repeated(3)

      return AnimationTimeline.parallel(
        left.sequence(pulse),
        right.sequence(pulse).speed(2)
      )
    },
    Demo(title: "Repeat") { left, right in
      AnimationTimeline.parallel(
        left.sequence(.move(by: CGVector(dx: 0, dy: 120)))
          .timing(.easeInEaseOut(duration: 0.8))
          .autoreversed()
          .repeated(),
        right.sequence(.rotate(from: 0, to: 2 * .pi))
          .timing(.linear(duration: 2))
          .repeated()
      )
    },
    Demo(title: "Colors") { left, _ in
      left.sequence {
        for color in [UIColor.systemRed, .systemGreen, .systemPurple, .systemBlue] {
          $0.color(to: color)
          $0.delay(0.2)
        }
      }
    },
    Demo(title: "Shadow") { left, _ in
      left.sequence(
        .shadow(opacity: 1, offset: CGSize(width: -16, height: -16)),
        .shadow(offset: CGSize(width: 16, height: 16))
      )
    },
  ]
}

#endif
