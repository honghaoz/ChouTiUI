//
//  ClassicRowsPage.swift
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

import ChouTiUI

/// Every variant of the predefined rows.
final class ClassicRowsPage: ListPage {

  private var sound = "Marimba"

  init(router: Router) {
    super.init(title: "Classic Rows", router: router)
    updateRows()
  }

  private func updateRows() {
    listView.rows = [
      // title only
      ListRow(id: "about", title: "About", action: open("About")),
      ListRow(id: "general", title: "General", accessory: .arrow, action: open("General")),

      // detail text
      ListRow(id: "language", title: "Language", detail: "English", accessory: .arrow, action: open("Language")),
      ListRow(id: "version", title: "Version", detail: "6.1.4"), // no action
      ListRow(id: "capacity", title: "Capacity", detail: "13.5 GB"), // no action

      // icon
      ListRow(id: "wifi", icon: makeIcon("wifi", color: .systemBlue), title: "Wi-Fi", detail: "Home", accessory: .arrow, action: open("Wi-Fi")),
      ListRow(id: "sounds", icon: makeIcon("speaker.wave.2.fill", color: .systemRed), title: "Sounds", accessory: .arrow, action: open("Sounds")),

      // subtitle
      ListRow(id: "update", title: "Software Update", subtitle: "Last checked today", accessory: .arrow, action: open("Software Update")),
      ListRow(id: "backup", icon: makeIcon("externaldrive.fill", color: .systemGreen), title: "Backup", subtitle: "Yesterday, 9:41 PM", detail: "On", accessory: .arrow, action: open("Backup")),

      // checkmark
      soundRow("Marimba"),
      soundRow("Crickets"),
      soundRow("Old Phone"),

      // long texts
      ListRow(id: "long", title: "A long title that doesn’t fit in the width of the row", accessory: .arrow, action: open("Long Title")),
      ListRow(id: "long-detail", title: "A long title that runs into a detail text", detail: "Detail", accessory: .arrow, action: open("Long Title")),
      ListRow(id: "long-subtitle", icon: makeIcon("text.alignleft", color: .systemOrange), title: "Notes", subtitle: "A long subtitle that also doesn’t fit in the width of the row", accessory: .arrow, action: open("Notes")),
    ]
  }

  private func open(_ title: String) -> () -> Void {
    { [weak self] in self?.pushDetail(title) }
  }

  private func soundRow(_ name: String) -> ListRow {
    ListRow(id: "sound-\(name)", title: name, accessory: sound == name ? .checkmark : .none) { [weak self] in
      self?.sound = name
      self?.updateRows()
      self?.listView.deselectRow()
    }
  }
}

/// Makes a rounded icon with a white symbol.
///
/// - Parameters:
///   - symbol: The name of the system symbol.
///   - color: The color behind the symbol.
/// - Returns: The icon.
private func makeIcon(_ symbol: String, color: UIColor) -> UIImage {
  let size = CGSize(width: 29, height: 29)
  return UIGraphicsImageRenderer(size: size).image { _ in
    color.setFill()
    UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 6).fill()

    let configuration = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
    guard let image = UIImage(systemName: symbol, withConfiguration: configuration)?.withTintColor(.white) else {
      return
    }
    image.draw(at: CGPoint(x: (size.width - image.size.width) / 2, y: (size.height - image.size.height) / 2))
  }
}

#endif
