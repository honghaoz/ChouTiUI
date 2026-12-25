//
//  WindowsManager.swift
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

#if canImport(AppKit)

import AppKit

import ChouTi

/// Shows windows, and keeps them until they close.
///
/// ```swift
/// // keeps the window until it's closed
/// WindowsManager.shared.show(window)
///
/// // shows the settings window, and makes it only if there isn't one
/// WindowsManager.shared.showWindow(identifier: "settings") {
///   SettingsWindow()
/// }
/// ```
@preconcurrency @MainActor
public final class WindowsManager {

  /// The shared manager.
  public static let shared = WindowsManager()

  /// The windows that the manager keeps.
  private var managedWindows: [ObjectIdentifier: ManagedWindow] = [:]

  /// Creates a manager.
  public init() {}

  // MARK: - Showing Windows

  /// Shows a window, and keeps it until it closes.
  ///
  /// If the window is shown already, it brings the window to the front, and the new options replace the earlier ones.
  ///
  /// - Parameters:
  ///   - window: The window.
  ///   - makeKey: Whether to make the window the key window, if it can be.
  ///   - appActivation: How to activate the app.
  ///   - releaseOnClose: Whether to release the window when it closes. Pass `false` to keep it, for example to show it again.
  ///   - assertMemoryLeak: Whether to assert in debug builds that the window is deallocated after it's released.
  ///   - completion: The block to call when the window is open, with whether its transition finished. An
  ///     `OpenTransitionWindow` calls it after its transition. For other windows, it's called before this method returns.
  public func show(_ window: NSWindow,
                   makeKey: Bool = true,
                   appActivation: NSWindow.AppActivation = .always,
                   releaseOnClose: Bool = true,
                   assertMemoryLeak: Bool = true,
                   completion: ((_ isFinished: Bool) -> Void)? = nil)
  {
    assertOnMainThread()

    let managedWindow = managedWindows[ObjectIdentifier(window)] ?? ManagedWindow(window)
    managedWindow.releaseOnClose = releaseOnClose
    managedWindow.assertMemoryLeak = assertMemoryLeak
    show(managedWindow, makeKey: makeKey, appActivation: appActivation, completion: completion)
  }

  /// Shows the window with an identifier, or makes and shows it if there isn't one.
  ///
  /// The identifier is free again after the window is released.
  ///
  /// - Parameters:
  ///   - identifier: The identifier, which is unique in the manager.
  ///   - makeKey: Whether to make the window the key window, if it can be.
  ///   - appActivation: How to activate the app.
  ///   - releaseOnClose: Whether to release the window when it closes. Pass `false` to keep it, for example to show it again.
  ///   - assertMemoryLeak: Whether to assert in debug builds that the window is deallocated after it's released.
  ///   - completion: The block to call when the window is open, with whether its transition finished. An
  ///     `OpenTransitionWindow` calls it after its transition. For other windows, it's called before this method returns.
  ///   - makeWindow: Makes the window.
  /// - Returns: The window.
  @discardableResult
  public func showWindow(identifier: String,
                         makeKey: Bool = true,
                         appActivation: NSWindow.AppActivation = .always,
                         releaseOnClose: Bool = true,
                         assertMemoryLeak: Bool = true,
                         completion: ((_ isFinished: Bool) -> Void)? = nil,
                         makeWindow: () -> NSWindow) -> NSWindow
  {
    assertOnMainThread()

    let managedWindow = managedWindow(identifier: identifier) ?? {
      let window = makeWindow()
      let managedWindow = managedWindows[ObjectIdentifier(window)] ?? ManagedWindow(window)
      managedWindow.identifier = identifier
      return managedWindow
    }()
    managedWindow.releaseOnClose = releaseOnClose
    managedWindow.assertMemoryLeak = assertMemoryLeak
    show(managedWindow, makeKey: makeKey, appActivation: appActivation, completion: completion)
    return managedWindow.window
  }

  private func show(_ managedWindow: ManagedWindow,
                    makeKey: Bool,
                    appActivation: NSWindow.AppActivation,
                    completion: ((_ isFinished: Bool) -> Void)?)
  {
    let window = managedWindow.window
    keep(managedWindow)

    if let completion, let window = window as? OpenTransitionWindow {
      window.addOpenCompletion(completion)
    }

    window.bringToFront(makeKey: makeKey, appActivation: appActivation)

    // a window in its closing transition closes before it opens again, which releases it
    if window.isVisible {
      keep(managedWindow)
    }

    if !(window is OpenTransitionWindow) {
      completion?(true)
    }
  }

  // MARK: - Finding Windows

  /// Gets the window with an identifier.
  ///
  /// - Parameter identifier: The identifier that the window was shown with.
  /// - Returns: The window, or `nil` if the manager doesn't keep one with this identifier.
  public func window(identifier: String) -> NSWindow? {
    assertOnMainThread()

    return managedWindow(identifier: identifier)?.window
  }

  /// Checks whether the manager keeps a window.
  ///
  /// It can keep a window that's closed, see `releaseOnClose` in `show(_:)`.
  ///
  /// - Parameter window: The window.
  /// - Returns: Whether the manager keeps the window.
  public func isManaging(_ window: NSWindow) -> Bool {
    assertOnMainThread()

    return managedWindows[ObjectIdentifier(window)] != nil
  }

  private func managedWindow(identifier: String) -> ManagedWindow? {
    managedWindows.values.first { $0.identifier == identifier }
  }

  // MARK: - Keeping Windows

  private func keep(_ managedWindow: ManagedWindow) {
    let window = managedWindow.window
    guard !isManaging(window) else {
      return
    }

    managedWindows[ObjectIdentifier(window)] = managedWindow

    // the manager releases the window. AppKit would release it once more when it closes, which crashes
    window.isReleasedWhenClosed = false

    managedWindow.closeToken = window.onWillClose { [weak self, weak managedWindow] in
      if let managedWindow, managedWindow.releaseOnClose {
        self?.release(managedWindow)
      }
    }
  }

  private func release(_ managedWindow: ManagedWindow) {
    managedWindows.removeValue(forKey: ObjectIdentifier(managedWindow.window))
    managedWindow.closeToken?.cancel()

    #if DEBUG
    if managedWindow.assertMemoryLeak {
      managedWindow.window.assertDeallocated(after: leakCheckDelay, unless: { [weak self] window in
        window.isVisible || self?.isManaging(window) == true
      })
    }
    #endif
  }

  // MARK: - Testing

  #if DEBUG
  /// The time that a released window has to be deallocated, in seconds.
  var leakCheckDelay: TimeInterval = 3
  #endif
}

// MARK: - ManagedWindow

/// A window that the manager keeps.
private final class ManagedWindow {

  let window: NSWindow
  var identifier: String?
  var releaseOnClose = true
  var assertMemoryLeak = true
  var closeToken: CancellableToken?

  init(_ window: NSWindow) {
    self.window = window
  }
}

#endif
