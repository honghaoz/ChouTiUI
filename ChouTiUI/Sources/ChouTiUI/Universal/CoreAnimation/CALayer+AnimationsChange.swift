//
//  CALayer+AnimationsChange.swift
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

import QuartzCore

import ChouTi
@_spi(Private) import ComposeUI

extension CALayer {

  /// Adds a block to be called after an animation is added to or removed from the layer, implicit animations included.
  ///
  /// An animation that is added without a key gets one, so that `animationKeys()` lists it. Without one, nothing can find it.
  ///
  /// The block isn't called when an animation finishes and Core Animation removes it.
  ///
  /// This method should be called on the main thread. Call it before observing the layer with KVO when possible, see
  /// `InstanceMethodInterceptor`.
  ///
  /// - Parameter block: The block to be called with the layer.
  /// - Returns: A cancellable token that can be used to remove the block.
  func onAnimationsChange(_ block: @escaping (_ layer: CALayer) -> Void) -> CancellableToken {
    assertOnMainThread()

    let notify = { [weak self] in
      guard let self else {
        return
      }
      block(self)
    }

    let tokens = [
      intercept(selector: #selector(CALayer.add(_:forKey:))) { [weak self] (_, _, animation: CAAnimation, key: String?, callOriginal) in
        callOriginal(animation, key ?? self?.uniqueAnimationKey(key: Constants.defaultKey))
        notify()
      },
      intercept(selector: #selector(CALayer.removeAnimation(forKey:))) { (_, _, key: String?, callOriginal) in
        callOriginal(key)
        notify()
      },
      intercept(selector: #selector(CALayer.removeAllAnimations)) { _, _, callOriginal in
        callOriginal()
        notify()
      },
    ]
    return SimpleCancellableToken { _ in
      tokens.forEach { $0.cancel() }
    }
  }
}

// MARK: - Constants

private enum Constants {

  /// The key of an animation that is added without one.
  static let defaultKey = "io.chouti.ChouTiUI.animation"
}
