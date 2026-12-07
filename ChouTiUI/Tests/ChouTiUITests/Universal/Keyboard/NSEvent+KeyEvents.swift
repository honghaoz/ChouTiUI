//
//  NSEvent+KeyEvents.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/4/26.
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

extension NSEvent {

  /// Makes a key down event of an arrow key in a window.
  ///
  /// - Parameters:
  ///   - keyCode: The arrow key's code, such as `kVK_LeftArrow`.
  ///   - character: The arrow key's character, such as `NSLeftArrowFunctionKey`.
  ///   - modifierFlags: The modifier keys that are down with the key.
  ///   - type: The type of the event.
  ///   - isARepeat: Whether the event repeats a key held down.
  ///   - window: The window.
  /// - Returns: The event.
  static func arrowKey(_ keyCode: Int = kVK_LeftArrow,
                       character: Int = NSLeftArrowFunctionKey,
                       modifierFlags: NSEvent.ModifierFlags = [],
                       type: NSEvent.EventType = .keyDown,
                       isARepeat: Bool = false,
                       in window: NSWindow?) -> NSEvent
  {
    let characters = String(utf16CodeUnits: [unichar(character)], count: 1)
    return NSEvent.keyEvent(
      with: type,
      location: .zero,
      modifierFlags: modifierFlags.union([.numericPad, .function]),
      timestamp: ProcessInfo.processInfo.systemUptime,
      windowNumber: window?.windowNumber ?? 0,
      context: nil,
      characters: characters,
      charactersIgnoringModifiers: characters,
      isARepeat: isARepeat,
      keyCode: UInt16(keyCode)
    )! // swiftlint:disable:this force_unwrapping
  }

  /// Makes a key down event of a key that types a character in a window.
  ///
  /// - Parameters:
  ///   - characters: The characters that the key types with the modifier keys, apart from Shift's, such as "t".
  ///   - typedCharacters: The characters that the key types with all the modifier keys, such as none for a key that
  ///     waits for the next one, or `nil` for `characters`.
  ///   - keyCode: The key's code, such as `kVK_ANSI_T`.
  ///   - modifierFlags: The modifier keys that are down with the key.
  ///   - isARepeat: Whether the event repeats a key held down.
  ///   - window: The window.
  /// - Returns: The event.
  static func characterKey(_ characters: String,
                           typedCharacters: String? = nil,
                           keyCode: Int,
                           modifierFlags: NSEvent.ModifierFlags = [],
                           isARepeat: Bool = false,
                           in window: NSWindow?) -> NSEvent
  {
    NSEvent.keyEvent(
      with: .keyDown,
      location: .zero,
      modifierFlags: modifierFlags,
      timestamp: ProcessInfo.processInfo.systemUptime,
      windowNumber: window?.windowNumber ?? 0,
      context: nil,
      characters: typedCharacters ?? characters,
      charactersIgnoringModifiers: characters,
      isARepeat: isARepeat,
      keyCode: UInt16(keyCode)
    )! // swiftlint:disable:this force_unwrapping
  }
}

#endif
