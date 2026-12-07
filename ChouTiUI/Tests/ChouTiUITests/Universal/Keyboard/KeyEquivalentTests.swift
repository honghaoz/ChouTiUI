//
//  KeyEquivalentTests.swift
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

import ChouTiTest
import XCTest

import ChouTiUI

class KeyEquivalentTests: XCTestCase {

  func test_init() {
    // given: shortcuts made each way
    let keyCode = KeyEquivalent(keyCode: 1, modifierFlags: .command)
    let keyString = KeyEquivalent(keyString: "t", modifierFlags: .command)
    let literal: KeyEquivalent = "t"

    // then: they have their key and modifier keys
    expect(keyCode) == KeyEquivalent(1, .command)
    expect(keyCode.key.keyCode) == 1
    expect(keyCode.key.keyString) == nil
    expect(keyString) == KeyEquivalent("t", .command)
    expect(keyString.key.keyString) == "t"
    expect(keyString.key.keyCode) == nil
    expect(literal) == KeyEquivalent("t", [])
  }

  func test_equality() {
    // then: shortcuts are equal only with the same key and the same modifier keys, and equal ones hash the same
    expect(KeyEquivalent("t", .command)) != KeyEquivalent("t", [.command, .control])
    expect(KeyEquivalent("t", .command)) != KeyEquivalent("u", .command)
    expect(KeyEquivalent(17, .command)) != KeyEquivalent("t", .command)
    expect(Set([KeyEquivalent("t", .command), KeyEquivalent("t", .command)]).count) == 1
  }

  #if canImport(AppKit)
  func test_init_event() {
    // given: shortcuts recorded from key presses
    let leftArrow = KeyEquivalent(event: .arrowKey(kVK_LeftArrow, character: NSLeftArrowFunctionKey, modifierFlags: .capsLock, in: nil))
    let commandT = KeyEquivalent(event: .characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: [.command, .capsLock], in: nil))

    // then: they have the key code and the modifier keys, without Caps Lock and the arrow key flags
    expect(leftArrow) == .leftArrow
    expect(commandT) == KeyEquivalent(UInt16(kVK_ANSI_T), .command)

    // then: they match the key presses
    expect(leftArrow.matches(.arrowKey(kVK_LeftArrow, character: NSLeftArrowFunctionKey, in: nil))) == true
    expect(commandT.matches(.characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: .command, in: nil))) == true

    // then: a key up makes the same shortcut as its key down
    expect(KeyEquivalent(event: .arrowKey(kVK_LeftArrow, character: NSLeftArrowFunctionKey, type: .keyUp, in: nil))) == .leftArrow
  }

  func test_matches_keyCode() {
    // then: an arrow key matches its own key down, with Caps Lock or not, but not another key, another modifier key, or
    // its key up
    let shortcut = KeyEquivalent.rightArrow
    expect(shortcut.matches(.arrowKey(kVK_RightArrow, character: NSRightArrowFunctionKey, in: nil))) == true
    expect(shortcut.matches(.arrowKey(kVK_RightArrow, character: NSRightArrowFunctionKey, modifierFlags: .capsLock, in: nil))) == true
    expect(shortcut.matches(.arrowKey(in: nil))) == false
    for modifierFlags in [NSEvent.ModifierFlags.command, .option, .control, .shift] {
      expect(shortcut.matches(.arrowKey(kVK_RightArrow, character: NSRightArrowFunctionKey, modifierFlags: modifierFlags, in: nil))) == false
    }
    expect(shortcut.matches(.arrowKey(kVK_RightArrow, character: NSRightArrowFunctionKey, type: .keyUp, in: nil))) == false

    // then: a key with Shift needs Shift
    expect(KeyEquivalent.showHelp.matches(.characterKey("?", keyCode: kVK_ANSI_Slash, modifierFlags: .shift, in: nil))) == true
    expect(KeyEquivalent.showHelp.matches(.characterKey("/", keyCode: kVK_ANSI_Slash, in: nil))) == false
  }

  func test_matches_keyString() {
    // then: a character matches the key that types it, with exactly its modifier keys
    let shortcut = KeyEquivalent("t", .command)
    expect(shortcut.matches(.characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: .command, in: nil))) == true
    expect(shortcut.matches(.characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: [.command, .capsLock], in: nil))) == true
    expect(shortcut.matches(.characterKey("t", keyCode: kVK_ANSI_T, in: nil))) == false
    expect(shortcut.matches(.characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: [.command, .option], in: nil))) == false
    expect(shortcut.matches(.characterKey("r", keyCode: kVK_ANSI_R, modifierFlags: .command, in: nil))) == false

    // then: the character tells Shift: an uppercase one matches the key with Shift, and a lowercase one doesn't
    let shifted = KeyEquivalent("T", .command)
    expect(shifted.matches(.characterKey("T", keyCode: kVK_ANSI_T, modifierFlags: [.command, .shift], in: nil))) == true
    expect(shifted.matches(.characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: .command, in: nil))) == false
    expect(shortcut.matches(.characterKey("T", keyCode: kVK_ANSI_T, modifierFlags: [.command, .shift], in: nil))) == false

    // then: a key that types no character on its own, such as Option-E, matches by its key's character
    let optionE = KeyEquivalent("e", .option)
    expect(optionE.matches(.characterKey("e", typedCharacters: "", keyCode: kVK_ANSI_E, modifierFlags: .option, in: nil))) == true
    expect(optionE.matches(.characterKey("e", typedCharacters: "", keyCode: kVK_ANSI_E, in: nil))) == false

    // then: no shortcut matches nothing, also a key that types no character
    expect(KeyEquivalent.none.matches(.characterKey("t", keyCode: kVK_ANSI_T, in: nil))) == false
    expect(KeyEquivalent.none.matches(.characterKey("", keyCode: kVK_ANSI_E, in: nil))) == false
  }

  func test_matches_array() {
    // then: a list of shortcuts matches an event that presses any of them, and an empty list matches nothing
    let shortcuts: [KeyEquivalent] = [.leftArrow, KeyEquivalent("t", .command)]
    expect(shortcuts.matches(.arrowKey(kVK_LeftArrow, character: NSLeftArrowFunctionKey, in: nil))) == true
    expect(shortcuts.matches(.characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: .command, in: nil))) == true
    expect(shortcuts.matches(.characterKey("t", keyCode: kVK_ANSI_T, in: nil))) == false
    expect([KeyEquivalent]().matches(.characterKey("t", keyCode: kVK_ANSI_T, in: nil))) == false
    expect(Set(shortcuts).matches(.characterKey("t", keyCode: kVK_ANSI_T, modifierFlags: .command, in: nil))) == true
  }

  func test_presets() {
    // then: the shortcuts have their keys
    expect(KeyEquivalent.enter) == KeyEquivalent("\r", [])
    expect(KeyEquivalent.space) == KeyEquivalent(" ", [])
    expect(KeyEquivalent.esc) == KeyEquivalent(UInt16(kVK_Escape), [])
    expect(KeyEquivalent.closeWindow) == KeyEquivalent("w", .command)
    expect(KeyEquivalent.quit) == KeyEquivalent("q", .command)
    expect(KeyEquivalent.preferences) == KeyEquivalent(",", .command)
    expect(KeyEquivalent.leftArrow) == KeyEquivalent(UInt16(kVK_LeftArrow), [])
    expect(KeyEquivalent.upArrow) == KeyEquivalent(UInt16(kVK_UpArrow), [])
    expect(KeyEquivalent.downArrow) == KeyEquivalent(UInt16(kVK_DownArrow), [])
  }
  #endif
}
