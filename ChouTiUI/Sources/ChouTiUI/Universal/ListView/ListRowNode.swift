//
//  ListRowNode.swift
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

#if canImport(AppKit)
import AppKit
#endif
#if canImport(UIKit)
import UIKit
#endif

import ComposeUI

extension ListRow {

  /// Makes the node that shows the row, which fills the space that the list gives it.
  ///
  /// - Parameters:
  ///   - isSelected: Whether the row stays highlighted.
  ///   - listHighlight: The list's highlight, for a row without its own.
  ///   - onTap: The block to call when a row with an action is tapped.
  /// - Returns: The node.
  func makeNode(isSelected: Bool, listHighlight: ListRowHighlight, onTap: @escaping () -> Void) -> some ComposeNode {
    ZStack(alignment: .bottom) {
      ColorNode(ListStyle.separatorColor)
        .frame(width: .flexible, height: ListStyle.separatorHeight)
      if action != nil {
        let button = makeButton(isSelected: isSelected, highlight: highlight ?? listHighlight, onTap: onTap)
        if let reuseId {
          makeReusable(button, reuseId: reuseId)
        } else {
          button
        }
      } else {
        makeContent(shownHighlight: nil)
      }
    }
  }

  /// Returns the row's height.
  ///
  /// - Parameters:
  ///   - width: The row's width.
  ///   - context: The layout context.
  /// - Returns: The height.
  func height(width: CGFloat, context: ComposeNodeLayoutContext) -> CGFloat {
    if let fixedHeight {
      return fixedHeight
    }
    var node = makeContent(shownHighlight: nil)
    node.layout(containerSize: CGSize(width: width, height: ListStyle.rowHeight), context: context)
    return node.size.height
  }

  /// Makes the button of a row with an action.
  ///
  /// - Parameters:
  ///   - isSelected: Whether the row stays highlighted.
  ///   - highlight: The row's highlight.
  ///   - onTap: The block to call when the row is tapped.
  /// - Returns: The node.
  private func makeButton(isSelected: Bool, highlight: ListRowHighlight, onTap: @escaping () -> Void) -> some ComposeNode {
    // only the end of a highlight fades, not the other changes to a row, so the button's last look is kept
    var wasHighlighted = false

    return ButtonNode(
      content: { state, view in
        let isHighlighted = state == .pressed || state == .selected
        let fades = wasHighlighted && !isHighlighted
        // without a view, the button is only measured
        if view != nil {
          wasHighlighted = isHighlighted
        }
        return makeButtonContent(shownHighlight: isHighlighted ? highlight : nil, fades: fades)
      },
      onTap: onTap
    )
    .selected(isSelected)
    .pressedStateDurationAfterTap(Constants.pressedStateDurationAfterTap)
    .pressedStateDelay(Constants.pressedStateDelay)
    .willUpdate { renderable, context in
      // a refresh of the list makes a new node for the button that shows the last one
      guard context.updateType == .refresh, let button = renderable.view as? ButtonView else {
        return
      }
      wasHighlighted = button.isSelected

      if wasHighlighted, !isSelected {
        // the row can change as its highlight ends, such as its detail text, so the highlighted row takes the changes
        // first. otherwise, the texts would also slide and stretch to their new frames during the fade
        button.frame = context.newFrame
        button.configure(content: { _, _ in makeButtonContent(shownHighlight: highlight, fades: false) }, onTap: onTap)
        button.refresh(animated: false)
      }
    }
    .onUpdate { renderable, _ in
      #if canImport(AppKit)
      renderable.view?.setAccessibilityLabel(accessibilityLabel)
      #endif
      #if canImport(UIKit)
      renderable.view?.accessibilityLabel = accessibilityLabel
      #endif
      renderable.view?.setSelectedForAccessibility(isSelected || isChecked)
    }
  }

  /// Lets the button show another row after its row leaves the list.
  ///
  /// The new row can come before the button renders again, so it updates the views of the old row.
  ///
  /// - Parameters:
  ///   - button: The button.
  ///   - reuseId: The id of the rows that can take over the button.
  /// - Returns: The node.
  private func makeReusable(_ button: some ComposeNode, reuseId: String) -> some ComposeNode {
    button
      .onResetForReuse { renderable in
        guard let button = renderable.view as? ButtonView else {
          return
        }
        // the view can wait for its next row for long, so it doesn't keep this row, whose action can hold on to a page.
        // it keeps its content, so that the next row updates the views in it instead of making new ones
        let content = makeButtonContent(shownHighlight: nil, fades: false)
        button.configure(content: { _, _ in content }, onTap: {})
        // without an animation, so that the highlight of this row doesn't fade out on the next one
        button.setNeedsRefresh(animated: false)
        // the refresh doesn't end a fade that is running
        renderable.layer.removeSublayerAnimations()
      }
      .reuseId(reuseId)
  }

  /// Makes the content of the row's button.
  ///
  /// The highlight shows at once. As it ends, it fades out while the content fades to its normal look.
  ///
  /// The content has the button's height, which changes with the list's width while the button keeps its content.
  ///
  /// - Parameters:
  ///   - shownHighlight: The highlight that the row shows now, or `nil` for none.
  ///   - fades: Whether the content fades to its new look.
  /// - Returns: The content.
  @ComposeContentBuilder
  private func makeButtonContent(shownHighlight: ListRowHighlight?, fades: Bool) -> ComposeContent {
    makeContent(shownHighlight: shownHighlight)
      .frame(width: .flexible, height: .flexible, alignment: .top)
      .if(fades) { $0.animation(Constants.highlightFadeTiming) }
      .underlay {
        if let shownHighlight {
          ZStack {
            shownHighlight.content()
          }
          .transition(Self.highlightTransition)
        }
      }
  }

  /// Makes the row's content, which is at least as high as a standard row.
  ///
  /// - Parameter shownHighlight: The highlight that the row shows now, or `nil` for none.
  /// - Returns: The node.
  private func makeContent(shownHighlight: ListRowHighlight?) -> some ComposeNode {
    ZStack {
      Spacer(height: ListStyle.rowHeight)
      VStack {
        content(shownHighlight)
      }
    }
  }

  /// Fades out the highlight as it ends.
  private static let highlightTransition: RenderableTransition = {
    let fade = RenderableTransition.opacity(timing: Constants.highlightFadeTiming, options: .remove)
    return RenderableTransition(insert: nil, remove: fade.remove.map { fade in
      RenderableTransition.RemoveTransition(
        animatedKeyPaths: fade.animatedKeyPaths,
        animate: { renderable, context, completion in
          // a press can end before it shows on the screen, such as when a swipe back starts, and then it has nothing to
          // fade out from
          if renderable.layer.presentation() == nil {
            completion()
          } else {
            fade.animate(renderable: renderable, context: context, completion: completion)
          }
        },
        resetForReuse: { fade.resetForReuse(renderable: $0) }
      )
    })
  }()

  // MARK: - Constants

  private enum Constants {

    /// How long a row looks pressed after a tap, which covers the time until the list shows it as selected.
    static let pressedStateDurationAfterTap: TimeInterval = 0.1

    /// How long a press waits before it shows, so that a scroll that starts on a row doesn't flash it.
    static let pressedStateDelay: TimeInterval = 0.1

    static let highlightFadeTiming: AnimationTiming = .easeInEaseOut(duration: 0.3)
  }
}

private extension CALayer {

  /// Removes the animations of the sublayers at all levels.
  func removeSublayerAnimations() {
    sublayers?.forEach {
      $0.removeAllAnimations()
      $0.removeSublayerAnimations()
    }
  }
}

extension View {

  /// Sets whether VoiceOver says that the view is selected.
  func setSelectedForAccessibility(_ isSelected: Bool) {
    #if canImport(AppKit)
    setAccessibilitySelected(isSelected)
    #endif
    #if canImport(UIKit)
    if isSelected {
      accessibilityTraits.insert(.selected)
    } else {
      accessibilityTraits.remove(.selected)
    }
    #endif
  }
}
