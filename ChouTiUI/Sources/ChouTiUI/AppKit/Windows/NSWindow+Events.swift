//
//  NSWindow+Events.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 2/8/21.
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

// MARK: - Close

public extension NSWindow {

  /// Whether the window is calling its `onWillClose(block:)` callbacks.
  ///
  /// It stays `false` while a window without such callbacks closes.
  var isClosing: Bool {
    events.willClose.isClosing
  }

  /// Adds a callback for when the window is about to close.
  ///
  /// - Parameter block: The callback.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onWillClose(block: @escaping () -> Void) -> CancellableToken {
    events.willClose.addCallback(block, to: self)
  }
}

// MARK: - Key Window

public extension NSWindow {

  /// Adds a callback for when the window becomes or resigns the key window.
  ///
  /// - Parameters:
  ///   - callImmediately: Whether to also call the callback immediately, with the current state.
  ///   - block: The callback, with whether the window is the key window.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onKeyChanged(callImmediately: Bool = false, block: @escaping (_ isKey: Bool) -> Void) -> CancellableToken {
    events.keyChange.addCallback(block, to: self, callImmediately: callImmediately)
  }
}

// MARK: - Main Window

public extension NSWindow {

  /// Adds a callback for when the window becomes or resigns the main window.
  ///
  /// - Parameters:
  ///   - callImmediately: Whether to also call the callback immediately, with the current state.
  ///   - block: The callback, with whether the window is the main window.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onMainChanged(callImmediately: Bool = false, block: @escaping (_ isMain: Bool) -> Void) -> CancellableToken {
    events.mainChange.addCallback(block, to: self, callImmediately: callImmediately)
  }
}

// MARK: - Full Screen

public extension NSWindow {

  /// Adds a callback for when the window is about to enter or exit full screen.
  ///
  /// - Parameter block: The callback, with whether the window will be in full screen.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onFullScreenModeWillChange(block: @escaping (_ willBeFullScreen: Bool) -> Void) -> CancellableToken {
    events.fullScreenWillChange.addCallback(block, to: self)
  }

  /// Adds a callback for when the window entered or exited full screen.
  ///
  /// - Parameter block: The callback, with whether the window is in full screen.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onFullScreenModeChanged(block: @escaping (_ isFullScreen: Bool) -> Void) -> CancellableToken {
    events.fullScreenDidChange.addCallback(block, to: self)
  }
}

// MARK: - Move

public extension NSWindow {

  /// Adds a callback for when the user is about to move the window.
  ///
  /// It's called once for each drag.
  ///
  /// - Parameter block: The callback, with the window's frame.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onWillMove(block: @escaping (_ frame: CGRect) -> Void) -> CancellableToken {
    events.willMove.addCallback(block, to: self)
  }

  /// Adds a callback for when the window moved.
  ///
  /// A change of both the origin and the size can be reported as a resize only. Use `onFrameChanged(block:)` to get
  /// every change of the frame.
  ///
  /// - Parameter block: The callback, with the window's frame.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onMoved(block: @escaping (_ frame: CGRect) -> Void) -> CancellableToken {
    events.didMove.addCallback(block, to: self)
  }
}

// MARK: - Resize

public extension NSWindow {

  /// Adds a callback for when a live resize of the window is about to start.
  ///
  /// It's called once for each live resize, such as a drag of the window's edge or an animated frame change.
  ///
  /// - Parameter block: The callback, with the window's size.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onWillStartLiveResize(block: @escaping (_ size: CGSize) -> Void) -> CancellableToken {
    events.willStartLiveResize.addCallback(block, to: self)
  }

  /// Adds a callback for when the window's size changed.
  ///
  /// - Parameter block: The callback, with the window's size.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onResized(block: @escaping (_ size: CGSize) -> Void) -> CancellableToken {
    events.didResize.addCallback({ block($0.size) }, to: self)
  }

  /// Adds a callback for when a live resize of the window ended.
  ///
  /// It's called once for each live resize, such as a drag of the window's edge or an animated frame change.
  ///
  /// - Parameter block: The callback, with the window's size.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onDidEndLiveResize(block: @escaping (_ size: CGSize) -> Void) -> CancellableToken {
    events.didEndLiveResize.addCallback(block, to: self)
  }
}

// MARK: - Frame

public extension NSWindow {

  /// Adds a callback for when the window moved or its size changed.
  ///
  /// - Parameter block: The callback, with the window's frame.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onFrameChanged(block: @escaping (_ frame: CGRect) -> Void) -> CancellableToken {
    CancellableTokenGroup(
      tokens: [
        events.didMove.addCallback(block, to: self),
        events.didResize.addCallback(block, to: self),
      ],
      cancelOnDeallocate: false,
      cancel: { _ in }
    )
  }
}

// MARK: - Miniaturize

public extension NSWindow {

  /// Adds a callback for when the window is about to miniaturize.
  ///
  /// - Parameter block: The callback.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onWillMiniaturize(block: @escaping () -> Void) -> CancellableToken {
    events.willMiniaturize.addCallback(block, to: self)
  }

  /// Adds a callback for when the window miniaturized.
  ///
  /// - Parameter block: The callback.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onMiniaturized(block: @escaping () -> Void) -> CancellableToken {
    events.didMiniaturize.addCallback(block, to: self)
  }

  /// Adds a callback for when the window deminiaturized.
  ///
  /// - Parameter block: The callback.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onDeminiaturized(block: @escaping () -> Void) -> CancellableToken {
    events.didDeminiaturize.addCallback(block, to: self)
  }
}

// MARK: - Occlusion State

public extension NSWindow {

  /// Adds a callback for when the window's occlusion state changed.
  ///
  /// `occlusionState.contains(.visible)` tells whether any part of the window is visible.
  ///
  /// - Parameter block: The callback, with the window's occlusion state.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onOcclusionStateChanged(block: @escaping (_ occlusionState: NSWindow.OcclusionState) -> Void) -> CancellableToken {
    events.didChangeOcclusionState.addCallback(block, to: self)
  }
}

// MARK: - Screen

public extension NSWindow {

  /// Adds a callback for when the window moved to another screen.
  ///
  /// - Parameter block: The callback.
  /// - Returns: A token to cancel the callback. The callback stays added if the token isn't kept.
  @discardableResult
  func onScreenChanged(block: @escaping BlockVoid) -> CancellableToken {
    events.didChangeScreen.addCallback(block, to: self)
  }
}

// MARK: - WindowEvents

private extension NSWindow {

  private enum AssociateKey {
    static let events = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  }

  var events: WindowEvents {
    if let events = getAssociatedObject(for: AssociateKey.events) as? WindowEvents {
      return events
    }

    let events = WindowEvents()
    setAssociatedObject(events, for: AssociateKey.events)
    return events
  }
}

/// The events of a window.
private final class WindowEvents {

  let willClose = WindowWillCloseEvent([NSWindow.willCloseNotification: { _ in }])

  // the window can report that it became key before `isKeyWindow` is true, so check again when the app becomes active
  let keyChange = WindowStateEvent(
    { $0.isKeyWindow },
    windowNotifications: [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification],
    appNotifications: [NSApplication.didBecomeActiveNotification]
  )

  let mainChange = WindowStateEvent(
    { $0.isMainWindow },
    windowNotifications: [NSWindow.didBecomeMainNotification, NSWindow.didResignMainNotification]
  )

  let fullScreenWillChange = WindowEvent<Bool>([
    NSWindow.willEnterFullScreenNotification: { _ in true },
    NSWindow.willExitFullScreenNotification: { _ in false },
  ])

  let fullScreenDidChange = WindowEvent<Bool>([
    NSWindow.didEnterFullScreenNotification: { _ in true },
    NSWindow.didExitFullScreenNotification: { _ in false },
  ])

  let willMove = WindowEvent<CGRect>([NSWindow.willMoveNotification: { $0.frame }])
  let didMove = WindowEvent<CGRect>([NSWindow.didMoveNotification: { $0.frame }])

  let willStartLiveResize = WindowEvent<CGSize>([NSWindow.willStartLiveResizeNotification: { $0.frame.size }])
  let didResize = WindowEvent<CGRect>([NSWindow.didResizeNotification: { $0.frame }])
  let didEndLiveResize = WindowEvent<CGSize>([NSWindow.didEndLiveResizeNotification: { $0.frame.size }])

  let willMiniaturize = WindowEvent<Void>([NSWindow.willMiniaturizeNotification: { _ in }])
  let didMiniaturize = WindowEvent<Void>([NSWindow.didMiniaturizeNotification: { _ in }])
  let didDeminiaturize = WindowEvent<Void>([NSWindow.didDeminiaturizeNotification: { _ in }])

  let didChangeOcclusionState = WindowEvent<NSWindow.OcclusionState>([NSWindow.didChangeOcclusionStateNotification: { $0.occlusionState }])
  let didChangeScreen = WindowEvent<Void>([NSWindow.didChangeScreenNotification: { _ in }])
}

// MARK: - WindowEvent

/// An event of a window: the notifications that report it, and the callbacks to call.
///
/// It observes the notifications only while it has callbacks.
private class WindowEvent<Value> {

  /// The notifications that report the event, each with how to get the callbacks' value from the window.
  typealias Notifications = [Notification.Name: (NSWindow) -> Value]

  private let windowNotifications: Notifications
  private let appNotifications: Notifications

  private var observers: [NSObjectProtocol] = []

  /// The callbacks by id, in the order they were added.
  private var callbacks = OrderedDictionary<Int, (Value) -> Void>()
  private var nextCallbackId = 0

  /// Creates an event.
  ///
  /// - Parameters:
  ///   - windowNotifications: The notifications that the window posts.
  ///   - appNotifications: The notifications that the app posts.
  init(_ windowNotifications: Notifications, appNotifications: Notifications = [:]) {
    self.windowNotifications = windowNotifications
    self.appNotifications = appNotifications
  }

  deinit {
    stopObserving()
  }

  /// Adds a callback.
  ///
  /// - Parameters:
  ///   - callback: The callback.
  ///   - window: The window of the event.
  /// - Returns: A token to cancel the callback.
  func addCallback(_ callback: @escaping (Value) -> Void, to window: NSWindow) -> CancellableToken {
    assertOnMainThread()

    if callbacks.isEmpty {
      startObserving(window)
    }

    let id = nextCallbackId
    nextCallbackId += 1
    callbacks[id] = callback

    // the token doesn't hold the callback, so a callback that captures its own token doesn't leak
    return SimpleCancellableToken(cancelOnDeallocate: false, cancel: { [weak self] _ in
      self?.removeCallback(id)
    })
  }

  private func removeCallback(_ id: Int) {
    assertOnMainThread()

    callbacks.removeValue(forKey: id)
    if callbacks.isEmpty {
      stopObserving()
    }
  }

  private func startObserving(_ window: NSWindow) {
    func observe(_ notifications: Notifications, from object: Any?) {
      for (name, value) in notifications {
        let observer = NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) { [weak self, weak window] _ in
          assertOnMainThread()
          guard let self, let window else {
            return
          }
          self.callCallbacks { value(window) }
        }
        observers.append(observer)
      }
    }

    observe(windowNotifications, from: window)
    observe(appNotifications, from: nil)
  }

  private func stopObserving() {
    assertOnMainThread()
    observers.forEach { NotificationCenter.default.removeObserver($0) }
    observers = []
  }

  /// Calls the callbacks in the order they were added, except the ones that an earlier callback cancelled.
  ///
  /// - Parameter value: Gets the current value for each callback, since an earlier callback can change it.
  func callCallbacks(value: () -> Value) {
    for id in callbacks.keys {
      callbacks[id]?(value())
    }
  }
}

// MARK: - WindowStateEvent

/// The event of a change of a window's state, such as whether it's the key window.
///
/// It calls a callback only when the state differs from the last one that the callback knows.
private final class WindowStateEvent: WindowEvent<Bool> {

  private let state: (NSWindow) -> Bool

  /// Creates an event.
  ///
  /// - Parameters:
  ///   - state: Gets the current state from the window.
  ///   - windowNotifications: The notifications that the window posts when the state may have changed.
  ///   - appNotifications: The notifications that the app posts when the state may have changed.
  init(_ state: @escaping (NSWindow) -> Bool, windowNotifications: [Notification.Name], appNotifications: [Notification.Name] = []) {
    self.state = state
    super.init(
      Dictionary(uniqueKeysWithValues: windowNotifications.map { ($0, state) }),
      appNotifications: Dictionary(uniqueKeysWithValues: appNotifications.map { ($0, state) })
    )
  }

  /// Adds a callback.
  ///
  /// - Parameters:
  ///   - callback: The callback.
  ///   - window: The window of the event.
  ///   - callImmediately: Whether to also call the callback immediately, with the current state.
  /// - Returns: A token to cancel the callback.
  func addCallback(_ callback: @escaping (Bool) -> Void, to window: NSWindow, callImmediately: Bool) -> CancellableToken {
    // an earlier callback can change the state, which reports the event again inside the first report, so keep the last
    // state for each callback instead of sharing it
    var lastState = state(window)
    let token = addCallback(
      { state in
        guard state != lastState else {
          return
        }
        lastState = state
        callback(state)
      },
      to: window
    )
    if callImmediately {
      callback(state(window))
    }
    return token
  }
}

// MARK: - WindowWillCloseEvent

/// The event of a window that is about to close.
private final class WindowWillCloseEvent: WindowEvent<Void> {

  /// Whether the event is calling its callbacks.
  private(set) var isClosing = false

  override func callCallbacks(value: () -> Void) {
    // a callback can close the window again, which reports the event again, so ignore it instead of recursing
    guard !isClosing else {
      logger.warning("window is already being closed")
      return
    }

    isClosing = true
    super.callCallbacks(value: value)
    isClosing = false
  }
}

#endif
