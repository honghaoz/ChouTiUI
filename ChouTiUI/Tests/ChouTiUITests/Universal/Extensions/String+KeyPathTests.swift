//
//  String+KeyPathTests.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/30/26.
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

import ChouTiTest

@testable import ChouTiUI

class String_KeyPathTests: XCTestCase {

  func test_rootKeyPath() {
    expect("transform.rotation.z".rootKeyPath) == "transform"
    expect("opacity".rootKeyPath) == "opacity"
    expect("".rootKeyPath) == ""
  }

  func test_isSubKeyPath() {
    expect("transform.scale".isSubKeyPath(of: "transform")) == true
    expect("transform.rotation.z".isSubKeyPath(of: "transform")) == true
    expect("transform".isSubKeyPath(of: "transform.scale")) == false
    expect("transform".isSubKeyPath(of: "transform")) == false
    expect("anchorPointZ".isSubKeyPath(of: "anchorPoint")) == false
  }

  func test_overlapsKeyPath() {
    expect("transform.scale".overlapsKeyPath("transform.scale")) == true
    expect("transform.scale".overlapsKeyPath("transform")) == true
    expect("transform".overlapsKeyPath("transform.scale")) == true
    expect("transform.scale".overlapsKeyPath("transform.rotation.z")) == false
    expect("anchorPoint".overlapsKeyPath("anchorPointZ")) == false
  }
}
