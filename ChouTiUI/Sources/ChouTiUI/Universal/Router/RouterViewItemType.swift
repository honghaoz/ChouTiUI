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
  static var viewAppearanceBinding: UInt8 = 0
}

public extension RouterViewItemType {

  /// The item's appearance, which `updateViewAppearance(to:)` changes.
  ///
  /// It's not a protocol requirement, so an item can't have an appearance that container views don't change.
  var viewAppearance: any BindingType<RouterViewItemAppearance> {
    viewAppearanceBinding
  }

  /// helper subject to send view appearance event
  private var viewAppearanceBinding: Binding<RouterViewItemAppearance> {
    if let existing = (view.getAssociatedObject(for: &AssociateKey.viewAppearanceBinding) as? Binding<RouterViewItemAppearance>) {
      return existing
    } else {
      let newValue = Binding<RouterViewItemAppearance>(.viewDidDisappear)
      view.setAssociatedObject(newValue, for: &AssociateKey.viewAppearanceBinding)
      return newValue
    }
  }

  /// Brings the item to the given appearance, with each event in order and only once.
  ///
  /// A container view, such as a presenting view or a navigation view, calls it for the items it shows.
  ///
  /// An item that is appearing or appeared doesn't get `viewWillAppear` again, and an item that skips from disappeared
  /// to `viewDidAppear` gets `viewWillAppear` first. The disappear events work the same way.
  func updateViewAppearance(to newAppearance: RouterViewItemAppearance) {
    let binding = viewAppearanceBinding
    switch newAppearance {
    case .viewWillAppear:
      if binding.value.isDisappearingOrDisappeared {
        binding.value = .viewWillAppear
      }
    case .viewDidAppear:
      updateViewAppearance(to: .viewWillAppear)
      if binding.value.isAppearing {
        binding.value = .viewDidAppear
      }
    case .viewWillDisappear:
      if binding.value.isAppearingOrAppeared {
        binding.value = .viewWillDisappear
      }
    case .viewDidDisappear:
      updateViewAppearance(to: .viewWillDisappear)
      if binding.value.isDisappearing {
        binding.value = .viewDidDisappear
      }
    }
  }

  /// Sets the item's appearance without the events that lead to it.
  ///
  /// It is for an item that takes the place of another one, which already got those events.
  internal func setViewAppearance(_ appearance: RouterViewItemAppearance) {
    if viewAppearanceBinding.value != appearance {
      viewAppearanceBinding.value = appearance
    }
  }
}
