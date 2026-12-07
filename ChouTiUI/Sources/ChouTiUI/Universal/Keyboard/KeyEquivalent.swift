//
//  KeyEquivalent.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/6/26.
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
import Carbon.HIToolbox.Events
#endif
#if canImport(UIKit)
import UIKit
#endif

import ChouTi

/// A keyboard shortcut: a key and the modifier keys held with it.
///
/// A key is either a key on the keyboard, such as an arrow key, or the character that a key types. A character already
/// tells whether Shift is down, so Shift is left out of its modifier keys:
///
/// ```swift
/// // Command-T
/// KeyEquivalent("t", .command)
///
/// // Command-Shift-T
/// KeyEquivalent("T", .command)
///
/// // the right arrow key
/// KeyEquivalent.rightArrow
/// ```
public struct KeyEquivalent: Hashable {

  /// A key.
  public enum Key: Hashable {

    /// A key on the keyboard, by its virtual key code, such as `kVK_LeftArrow`.
    case keyCode(UInt16)

    /// The character that a key types, such as "t".
    case keyString(String)

    /// The virtual key code, if the key is one.
    public var keyCode: UInt16? {
      switch self {
      case .keyCode(let keyCode):
        return keyCode
      case .keyString:
        return nil
      }
    }

    /// The character, if the key is one.
    public var keyString: String? {
      switch self {
      case .keyCode:
        return nil
      case .keyString(let keyString):
        return keyString
      }
    }
  }

  /// No shortcut, which no key presses.
  public static let none = KeyEquivalent("", [])

  /// The Return key.
  public static let enter = KeyEquivalent("\r", [])

  /// The space bar.
  public static let space = KeyEquivalent(" ", [])

  #if canImport(AppKit)
  /// The Escape key.
  public static let esc = KeyEquivalent(UInt16(kVK_Escape), [])

  /// Command-W, which closes a window.
  public static let closeWindow = KeyEquivalent("w", .command)

  /// Command-Q, which quits an app.
  public static let quit = KeyEquivalent("q", .command)

  /// Command-Comma, which opens an app's settings.
  public static let preferences = KeyEquivalent(",", .command)

  /// The left arrow key.
  public static let leftArrow = KeyEquivalent(UInt16(kVK_LeftArrow), [])

  /// The right arrow key.
  public static let rightArrow = KeyEquivalent(UInt16(kVK_RightArrow), [])

  /// The up arrow key.
  public static let upArrow = KeyEquivalent(UInt16(kVK_UpArrow), [])

  /// The down arrow key.
  public static let downArrow = KeyEquivalent(UInt16(kVK_DownArrow), [])

  /// The question mark key, Shift-Slash, which opens help.
  public static let showHelp = KeyEquivalent(UInt16(kVK_ANSI_Slash), .shift)
  #endif

  /// The key.
  public let key: Key

  /// The modifier keys held with the key.
  public let modifierFlags: KeyModifierFlags

  /// Initialize a shortcut with a key on the keyboard.
  ///
  /// - Parameters:
  ///   - keyCode: The key's virtual key code, such as `kVK_LeftArrow`.
  ///   - modifierFlags: The modifier keys held with the key.
  public init(keyCode: UInt16, modifierFlags: KeyModifierFlags) {
    self.key = .keyCode(keyCode)
    self.modifierFlags = modifierFlags
  }

  /// Initialize a shortcut with a key on the keyboard.
  ///
  /// - Parameters:
  ///   - keyCode: The key's virtual key code, such as `kVK_LeftArrow`.
  ///   - modifierFlags: The modifier keys held with the key.
  public init(_ keyCode: UInt16, _ modifierFlags: KeyModifierFlags) {
    self.init(keyCode: keyCode, modifierFlags: modifierFlags)
  }

  /// Initialize a shortcut with the character that a key types.
  ///
  /// - Parameters:
  ///   - keyString: The character, such as "t", or "T" for the key with Shift.
  ///   - modifierFlags: The modifier keys held with the key, apart from Shift, which the character tells.
  public init(keyString: String, modifierFlags: KeyModifierFlags) {
    ChouTi.assert(!modifierFlags.contains(.shift), "the character tells Shift, such as \"T\" for Shift-T", metadata: ["keyString": keyString])
    self.key = .keyString(keyString)
    self.modifierFlags = modifierFlags
  }

  /// Initialize a shortcut with the character that a key types.
  ///
  /// - Parameters:
  ///   - keyString: The character, such as "t", or "T" for the key with Shift.
  ///   - modifierFlags: The modifier keys held with the key, apart from Shift, which the character tells.
  public init(_ keyString: String, _ modifierFlags: KeyModifierFlags) {
    self.init(keyString: keyString, modifierFlags: modifierFlags)
  }

  #if canImport(AppKit)
  /// Initialize a shortcut with a key press, such as the press of a user who records a shortcut.
  ///
  /// The shortcut has the event's key code and modifier keys, without Caps Lock and the flags that the arrow and function
  /// keys add. So a recorded left arrow key equals `.leftArrow`. A recorded Command-W isn't equal to `.closeWindow`,
  /// since that one names the character that the key types. They match the same presses until the keyboard layout
  /// changes, after which the recorded one still follows the key and `.closeWindow` follows the character.
  ///
  /// - Parameter event: A key down event, the event that `matches(_:)` takes. A key up can miss a modifier key that was
  ///   let go first, a modifier key alone isn't a shortcut, and other events have no key.
  public init(event: NSEvent) {
    ChouTi.assert(event.type == .keyDown, "the event must be a key down event", metadata: ["type": "\(event.type)"])
    self.init(
      keyCode: event.keyCode,
      modifierFlags: event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(Constants.ignoredModifierFlags)
    )
  }

  /// Returns whether a key event presses the shortcut: a key down of the key with exactly its modifier keys. Caps Lock,
  /// and the flags that the arrow and function keys add, don't count.
  ///
  /// - Parameter event: The key event.
  /// - Returns: Whether the event presses the shortcut.
  public func matches(_ event: NSEvent) -> Bool {
    guard event.type == .keyDown else {
      return false
    }
    var eventModifierFlags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(Constants.ignoredModifierFlags)
    let modifierFlags = modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(Constants.ignoredModifierFlags)
    switch key {
    case .keyCode(let keyCode):
      guard event.keyCode == keyCode else {
        return false
      }
    case .keyString(let keyString):
      guard !keyString.isEmpty else {
        return false
      }
      // the character tells whether Shift is down
      guard event.charactersIgnoringModifiers == keyString else {
        return false
      }
      eventModifierFlags.remove(.shift)
    }
    return eventModifierFlags == modifierFlags
  }
  #endif

  // MARK: - Hashable

  public static func == (lhs: KeyEquivalent, rhs: KeyEquivalent) -> Bool {
    lhs.key == rhs.key && lhs.modifierFlags.rawValue == rhs.modifierFlags.rawValue
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(key)
    hasher.combine(modifierFlags.rawValue)
  }

  // MARK: - Constants

  #if canImport(AppKit)
  private enum Constants {

    /// The modifier flags that don't tell shortcuts apart.
    static let ignoredModifierFlags: NSEvent.ModifierFlags = [.capsLock, .numericPad, .function]
  }
  #endif
}

// MARK: - Sequence

#if canImport(AppKit)
public extension Sequence<KeyEquivalent> {

  /// Returns whether a key event presses any of the shortcuts.
  ///
  /// - Parameter event: The key event.
  /// - Returns: Whether the event presses one of the shortcuts.
  func matches(_ event: NSEvent) -> Bool {
    contains { $0.matches(event) }
  }
}
#endif

// MARK: - ExpressibleByStringLiteral

extension KeyEquivalent: ExpressibleByStringLiteral {

  /// Initialize a shortcut with the character that a key types, without modifier keys.
  ///
  /// - Parameter value: The character.
  public init(stringLiteral value: String) {
    self.init(keyString: value, modifierFlags: [])
  }
}
