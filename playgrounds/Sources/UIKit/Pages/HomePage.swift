//
//  HomePage.swift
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

import ChouTiUI

/// The first page, with a row for each demo.
final class HomePage: ListPage {

  init(router: Router) {
    super.init(title: "ChouTiUI", router: router)

    var rows: [ListRow] = [
      pageRow("List") { ListDemoPage(router: $0) },
      pageRow("Navigation View") { NavigationDemoPage(title: "Page 1", color: .systemTeal, depth: 1, router: $0) },
    ]
    #if os(iOS)
    rows.append(pageRow("Toolbar") { _ in ToolbarDemoPage() })
    #endif
    rows += [
      pageRow("Presenting View") { _ in PresentingViewPage() },
      pageRow("Theme") { _ in ThemePage() },
      pageRow("Layer Shape") { _ in LayerShapePage() },
      pageRow("Layer Border") { _ in LayerBorderPage() },
      pageRow("Border Metal Layer") { _ in BorderMetalLayerPage() },
      pageRow("Animation Timeline") { _ in AnimationTimelinePage() },
    ]
    listView.rows = rows
  }
}

#endif
