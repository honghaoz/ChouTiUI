//
//  NavigationBackButtonShape.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/3/26.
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

import ChouTi

/// The shape of a navigation bar's back button, with an arrow on its left side.
///
/// It is only for the size of a button, which is always wide enough for the arrow and the corners.
struct NavigationBackButtonShape: Shape {

  /// The scale of the display.
  let scale: DisplayScale

  // MARK: - Shape

  func path(in rect: CGRect) -> CGPath {
    let cornerRadius = Constants.cornerRadius
    let arrowCornerRadius = cornerRadius + Constants.arrowCornerRadiusIncrease
    let arrowWidth = (rect.height * Constants.arrowWidthRatio).round(nearest: scale.pixel)
    ChouTi.assert(rect.width > arrowWidth + cornerRadius + arrowCornerRadius && rect.height >= arrowCornerRadius * 2, "too small for a back button")
    let body = CGRect(x: rect.minX + arrowWidth, y: rect.minY, width: rect.width - arrowWidth, height: rect.height)

    // the angle of the arrow's sides from the vertical
    let angle = atan(arrowWidth / (rect.height / 2))
    let turn = CGFloat.pi / 2 - angle

    // the arrow's sides are tangent to the arcs that join them to the top and the bottom edges
    let sideLength = (rect.height / 2 - arrowCornerRadius) / cos(angle) + arrowCornerRadius * tan(angle)
    let arcStart = CGPoint(x: rect.minX + sideLength * sin(angle), y: rect.midY - sideLength * cos(angle))
    let arcCenter = CGPoint(x: arcStart.x + arrowCornerRadius * cos(angle), y: arcStart.y + arrowCornerRadius * sin(angle))

    let path = CGMutablePath()
    path.move(to: CGPoint(x: rect.minX, y: rect.midY))
    path.addLine(to: arcStart)
    path.addArc(center: arcCenter, radius: arrowCornerRadius, startAngle: .pi + angle, endAngle: .pi + angle + turn, clockwise: false)
    path.addLine(to: CGPoint(x: body.maxX - cornerRadius, y: body.minY))
    path.addArc(center: CGPoint(x: body.maxX - cornerRadius, y: body.minY + cornerRadius), radius: cornerRadius, startAngle: -.pi / 2, endAngle: 0, clockwise: false)
    path.addLine(to: CGPoint(x: body.maxX, y: body.maxY - cornerRadius))
    path.addArc(center: CGPoint(x: body.maxX - cornerRadius, y: body.maxY - cornerRadius), radius: cornerRadius, startAngle: 0, endAngle: .pi / 2, clockwise: false)
    let bottomArcCenter = CGPoint(x: arcCenter.x, y: rect.maxY - (arcCenter.y - rect.minY))
    path.addLine(to: CGPoint(x: bottomArcCenter.x, y: body.maxY))
    path.addArc(center: bottomArcCenter, radius: arrowCornerRadius, startAngle: .pi / 2, endAngle: .pi / 2 + turn, clockwise: false)
    path.closeSubpath()
    return path
  }

  // MARK: - Constants

  private enum Constants {

    static let cornerRadius: CGFloat = Sizing.iOS.navigationBarButtonCornerRadius

    /// How much rounder the corners next to the arrow are.
    static let arrowCornerRadiusIncrease: CGFloat = 2

    /// The arrow's width for each point of the button's height.
    static let arrowWidthRatio: CGFloat = 0.36
  }
}
