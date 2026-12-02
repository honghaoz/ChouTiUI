//
//  RouterViewItemType.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 10/16/21.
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

import Combine

import ChouTi

/// A page that a router can show.
///
/// A view becomes a page by conforming to this protocol, with no other code:
/// ```swift
/// final class SettingsPage: BaseView, RouterViewItemType {}
/// ```
///
/// An object that owns a view can be a page too, by returning the view.
public protocol RouterViewItemType: AnyObject {

  /// The view for router page.
  ///
  /// This is the view for presented view, pushed view, etc...
  var view: View { get }
}

private enum AssociateKey {
  static var viewAppearance: UInt8 = 0
}

/// An item's appearance, and the appearance that the item is being brought to.
private final class ItemAppearance {

  private enum Constants {

    /// The number of events after which a chain of observers that change the item's appearance is taken for a loop.
    static let maxEventCount = 100
  }

  let binding = Binding<RouterViewItemAppearance>(.viewDidDisappear)

  private var targetAppearance: RouterViewItemAppearance = .viewDidDisappear
  private var isSending = false

  /// Brings the item to an appearance, one event at a time.
  ///
  /// An observer can call this for the same item, such as when a page presents a view as it appears. Then the event
  /// that is being sent reaches all observers first, and the next events lead to the new appearance.
  ///
  /// - Parameter appearance: The appearance to bring the item to.
  func update(to appearance: RouterViewItemAppearance) {
    targetAppearance = appearance
    guard !isSending else {
      return
    }

    isSending = true
    defer {
      isSending = false
    }

    var eventCount = 0
    while let next = nextAppearance {
      guard eventCount < Constants.maxEventCount else {
        ChouTi.assertFailure("an item's observers keep changing its appearance")
        return
      }
      eventCount += 1
      binding.value = next
    }
  }

  /// The next event on the way to the target appearance, or `nil` when the item is there.
  private var nextAppearance: RouterViewItemAppearance? {
    let current = binding.value
    switch targetAppearance {
    case .viewWillAppear:
      return current.isDisappearingOrDisappeared ? .viewWillAppear : nil
    case .viewDidAppear:
      if current.isDisappearingOrDisappeared {
        return .viewWillAppear
      }
      return current.isAppearing ? .viewDidAppear : nil
    case .viewWillDisappear:
      return current.isAppearingOrAppeared ? .viewWillDisappear : nil
    case .viewDidDisappear:
      if current.isAppearingOrAppeared {
        return .viewWillDisappear
      }
      return current.isDisappearing ? .viewDidDisappear : nil
    }
  }
}

public extension RouterViewItemType {

  /// The item's appearance, which `updateViewAppearance(to:)` changes.
  ///
  /// It's not a protocol requirement, so an item can't have an appearance that container views don't change.
  var viewAppearance: any BindingType<RouterViewItemAppearance> {
    itemAppearance.binding
  }

  /// Brings the item to the given appearance, with each event in order and only once.
  ///
  /// A container view, such as a presenting view or a navigation view, calls it for the items it shows, usually through
  /// a `RouterViewItemAppearanceCoordinator`.
  ///
  /// An item that is appearing or appeared doesn't get `viewWillAppear` again, and an item that skips from disappeared
  /// to `viewDidAppear` gets `viewWillAppear` first. The disappear events work the same way.
  ///
  /// When it is called from an observer of the same item, the event that is being sent reaches all observers first, and
  /// the next events lead to the new appearance. Other items don't wait for it. For example, when a page presents a view
  /// as it appears, the view gets its events before the page starts disappearing.
  ///
  /// - Parameter newAppearance: The appearance to bring the item to.
  func updateViewAppearance(to newAppearance: RouterViewItemAppearance) {
    itemAppearance.update(to: newAppearance)
  }

  /// Sets the item's appearance without the events that lead to it.
  ///
  /// It is for an item that takes the place of another one, which already got those events.
  ///
  /// - Parameter appearance: The appearance to set.
  internal func setViewAppearance(_ appearance: RouterViewItemAppearance) {
    if itemAppearance.binding.value != appearance {
      itemAppearance.binding.value = appearance
    }
  }

  private var itemAppearance: ItemAppearance {
    if let existing = view.getAssociatedObject(for: &AssociateKey.viewAppearance) as? ItemAppearance {
      return existing
    } else {
      let newValue = ItemAppearance()
      view.setAssociatedObject(newValue, for: &AssociateKey.viewAppearance)
      return newValue
    }
  }
}
