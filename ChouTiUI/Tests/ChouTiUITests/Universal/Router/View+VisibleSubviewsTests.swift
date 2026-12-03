//
//  View+VisibleSubviewsTests.swift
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

@testable import ChouTi

import ChouTiTest
import XCTest

@testable import ChouTiUI

@MainActor
class View_VisibleSubviewsTests: XCTestCase {

  func test_updateSubviews() {
    // given: a view, and views that it manages
    let container = BaseView()
    let views = (0 ..< 4).map { _ in BaseView() }
    var added: [View] = []

    // when: show some of them
    container.updateSubviews(of: views, visible: [views[0], views[3]], willAdd: { added.append($0) })

    // then: they are added in order
    expect(container.subviews) == [views[0], views[3]]
    expect(added) == [views[0], views[3]]

    // when: show the ones between, and hide the first one
    added = []
    container.updateSubviews(of: views, visible: [views[1], views[2], views[3]], willAdd: { added.append($0) })

    // then: only the new ones are added, below the one that stays
    expect(container.subviews) == [views[1], views[2], views[3]]
    expect(added) == [views[1], views[2]]

    // when: hide all of them
    container.updateSubviews(of: views, visible: [], willAdd: { added.append($0) })

    // then: all are removed
    expect(container.subviews) == []
  }

  func test_updateSubviews_above() {
    // given: a view that shows the first and the last of its views
    let container = BaseView()
    let views = (0 ..< 3).map { _ in BaseView() }
    container.updateSubviews(of: views, visible: [views[0], views[2]], willAdd: { _ in })

    // when: show the one between
    container.updateSubviews(of: views, visible: views, willAdd: { _ in })

    // then: it goes right above the one below it
    expect(container.subviews) == views
  }

  func test_updateSubviews_otherSubviews() {
    // given: a view with a subview that isn't managed
    let container = BaseView()
    let other = BaseView()
    container.addSubview(other)
    let view = BaseView()

    // when: show a managed view, and hide it
    container.updateSubviews(of: [view], visible: [view], willAdd: { _ in })
    expect(container.subviews) == [view, other]
    container.updateSubviews(of: [view], visible: [], willAdd: { _ in })

    // then: the other subview stays
    expect(container.subviews) == [other]
  }

  func test_updateSubviews_viewInAnotherView() {
    // given: a managed view that is in another view
    let container = BaseView()
    let otherContainer = BaseView()
    let view = BaseView()
    otherContainer.addSubview(view)

    // when: hide it
    container.updateSubviews(of: [view], visible: [], willAdd: { _ in })

    // then: it stays there
    expect(view.superview) === otherContainer

    // when: show it
    container.updateSubviews(of: [view], visible: [view], willAdd: { _ in })

    // then: it moves
    expect(view.superview) === container
  }
}
