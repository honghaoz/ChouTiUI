//
//  ListRowIds.swift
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

/// The ids of a list's rows, which find a row by its id.
///
/// They are kept apart from the rows, so that an animated change doesn't keep the rows that it removed.
final class ListRowIds {

  private let ids: [String]

  /// The rows' indices by their ids, made for the first search, since a list whose rows don't change needs none.
  private lazy var indices: [String: Int] = Dictionary(zip(ids, ids.indices), uniquingKeysWith: { first, _ in first })

  /// Initialize ids.
  ///
  /// - Parameter ids: The ids of the rows, from top to bottom.
  init(_ ids: [String]) {
    self.ids = ids
  }

  var count: Int {
    ids.count
  }

  subscript(index: Int) -> String {
    ids[index]
  }

  /// Returns whether other ids are the same, in the same order.
  func hasSameIds(as other: ListRowIds) -> Bool {
    ids == other.ids
  }

  /// Returns the index of a row.
  ///
  /// - Parameter id: The row's id.
  /// - Returns: The index, or `nil` if no row has the id.
  func index(of id: String) -> Int? {
    indices[id]
  }
}
