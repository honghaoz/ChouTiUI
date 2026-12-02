//
//  RouterViewItemAppearance.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 6/21/22.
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

import Foundation

public enum RouterViewItemAppearance {

  case viewWillAppear // appearing
  case viewDidAppear // appeared
  case viewWillDisappear // disappearing
  case viewDidDisappear // disappeared

  public var isAppearingOrAppeared: Bool {
    switch self {
    case .viewWillAppear,
         .viewDidAppear:
      return true
    case .viewWillDisappear,
         .viewDidDisappear:
      return false
    }
  }

  public var isAppearing: Bool {
    switch self {
    case .viewWillAppear:
      return true
    case .viewDidAppear,
         .viewWillDisappear,
         .viewDidDisappear:
      return false
    }
  }

  public var isAppeared: Bool {
    switch self {
    case .viewWillAppear,
         .viewWillDisappear,
         .viewDidDisappear:
      return false
    case .viewDidAppear:
      return true
    }
  }

  public var isDisappearingOrDisappeared: Bool {
    switch self {
    case .viewWillAppear,
         .viewDidAppear:
      return false
    case .viewWillDisappear,
         .viewDidDisappear:
      return true
    }
  }

  public var isDisappearing: Bool {
    switch self {
    case .viewWillAppear,
         .viewDidAppear,
         .viewDidDisappear:
      return false
    case .viewWillDisappear:
      return true
    }
  }

  public var isDisappeared: Bool {
    switch self {
    case .viewWillAppear,
         .viewDidAppear,
         .viewWillDisappear:
      return false
    case .viewDidDisappear:
      return true
    }
  }
}
