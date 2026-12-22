//
//  NoNotchWindow.swift
//  ChouTiUI
//
//  Created by Honghao Zhang on 12/7/20.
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

#if os(iOS)

import UIKit

/// A window that stays clear of the notch or the Dynamic Island, with rounded corners.
///
/// The window sits below the status bar, so keep the status bar shown. On a phone, it keeps a gap from the screen's round
/// corners at the phone's bottom edge, so on a phone with round screen corners it keeps its size when the device rotates.
/// On an iPad, it fills the rest of the scene, under the home indicator, and fills a scene that the status bar doesn't
/// cover, such as a floating window. Views in it have no safe area insets at its sides, and the top edge effect of its
/// scroll views is hidden.
///
/// Example:
/// ```swift
/// // in `scene(_:willConnectTo:options:)` of the scene delegate
/// if let windowScene = scene as? UIWindowScene {
///   let window = NoNotchWindow(windowScene: windowScene)
///   window.rootViewController = RootViewController()
///   self.window = window
///   window.makeKeyAndVisible()
/// }
/// ```
open class NoNotchWindow: UIWindow {

  /// The radius of the window's corners.
  ///
  /// It's 12 points on an iPhone or an iPad with round screen corners, and 4 points on one with square screen corners.
  /// Views that fill the window can use it to match its corners.
  public static let cornerRadius: CGFloat = cornerRadius(
    idiom: UIDevice.current.userInterfaceIdiom,
    displayCornerRadius: UIScreen.main.displayCornerRadius
  )

  /// Whether the window shows a thin bright line along its top edge, above its content.
  ///
  /// The default value is `true`.
  open var showsTopHighlight: Bool {
    get {
      !topHighlightLayer.isHidden
    }
    set {
      topHighlightLayer.isHidden = !newValue
    }
  }

  /// The layer that draws the line along the top edge.
  private let topHighlightLayer = TopHighlightLayer()

  /// The scene state that the window's frame was last made for.
  private var frameState: FrameState?

  /// Initialize a window for a scene.
  ///
  /// - Parameter windowScene: The scene.
  override public init(windowScene: UIWindowScene) {
    super.init(windowScene: windowScene)

    backgroundColor = .black
    clipsToBounds = true
    layer.cornerCurve = .continuous
    layer.cornerRadius = Self.cornerRadius

    topHighlightLayer.topCornerRadius = Self.cornerRadius
    topHighlightLayer.add(to: layer)

    _ = Self.hideScrollViewTopEdgeEffects
  }

  @available(*, unavailable)
  public required init?(coder: NSCoder) {
    fatalError("init(coder:) is unavailable") // swiftlint:disable:this fatal_error
  }

  /// The window's sides are clear of the notch or the Dynamic Island already, so its views have no safe area insets at the
  /// sides.
  override open var safeAreaInsets: UIEdgeInsets {
    var insets = super.safeAreaInsets
    insets.left = 0
    insets.right = 0
    return insets
  }

  override open func layoutSubviews() {
    updateFrame()
    super.layoutSubviews()
  }

  /// Hides the top edge effect of every scroll view that enters a `NoNotchWindow`.
  ///
  /// The system blurs the content there to keep the status bar readable, but the status bar is never over this window.
  private static let hideScrollViewTopEdgeEffects: Void = {
    // this runs once for all windows, since `UIAppearance` would keep and apply every repeat of the rule
    if #available(iOS 26.0, *) {
      UIScrollView.appearance(whenContainedInInstancesOf: [NoNotchWindow.self]).chouti_hidesTopEdgeEffect = true
    }
  }()

  /// Moves the window clear of the notch or the Dynamic Island for the scene's current size and orientation.
  private func updateFrame() {
    guard let windowScene else {
      return
    }

    let sceneBounds = windowScene.coordinateSpace.bounds
    let orientation = windowScene.interfaceOrientation
    let statusBarHeight = statusBarHeight(in: windowScene)
    if frameState?.sceneBounds != sceneBounds ||
      frameState?.orientation != orientation ||
      frameState?.statusBarHeight != statusBarHeight
    {
      // the safe area of the whole scene, read with the window filling it
      frame = sceneBounds
      let sceneSafeAreaInsets = super.safeAreaInsets
      frameState = FrameState(
        sceneBounds: sceneBounds,
        orientation: orientation,
        statusBarHeight: statusBarHeight,
        frame: Self.frame(
          sceneBounds: sceneBounds,
          safeAreaInsets: sceneSafeAreaInsets,
          statusBarHeight: statusBarHeight,
          orientation: orientation,
          idiom: UIDevice.current.userInterfaceIdiom,
          displayCornerRadius: windowScene.screen.displayCornerRadius
        )
      )
    }

    if let frameState, frame != frameState.frame {
      frame = frameState.frame
    }
  }

  /// Returns the height of the status bar over a scene.
  private func statusBarHeight(in windowScene: UIWindowScene) -> CGFloat {
    let sceneSpace = windowScene.coordinateSpace
    return Self.statusBarHeight(
      sceneFrameInScreen: sceneSpace.convert(sceneSpace.bounds, to: windowScene.screen.coordinateSpace),
      statusBarFrame: windowScene.statusBarManager?.statusBarFrame
    )
  }

  /// Returns the height of the status bar over a scene's top, or 0 when the status bar is hidden or the scene is below it,
  /// such as a floating window.
  ///
  /// - Parameters:
  ///   - sceneFrameInScreen: The scene's frame in the screen's coordinate space.
  ///   - statusBarFrame: The scene's status bar frame, or `nil` when the scene has no status bar manager.
  /// - Returns: The height.
  static func statusBarHeight(sceneFrameInScreen: CGRect, statusBarFrame: CGRect?) -> CGFloat {
    // a scene below the top of the screen reports a status bar frame too, so only the part over the scene counts
    let statusBarHeight = statusBarFrame?.height ?? 0
    return max(0, statusBarHeight - sceneFrameInScreen.minY)
  }

  /// Returns the window's frame in a scene.
  ///
  /// On a phone, the window sits below the top safe area and keeps a gap from the screen's round corners at the phone's
  /// bottom edge, so on a phone with round screen corners it keeps its size when the device rotates. On an iPad, it sits
  /// below the status bar and fills the rest of the scene.
  ///
  /// - Parameters:
  ///   - sceneBounds: The scene's bounds.
  ///   - safeAreaInsets: The scene's safe area insets.
  ///   - statusBarHeight: The height of the status bar over the scene, or 0 when there is none.
  ///   - orientation: The interface orientation.
  ///   - idiom: The device's interface idiom.
  ///   - displayCornerRadius: The radius of the screen's corners.
  /// - Returns: The window's frame.
  static func frame(sceneBounds: CGRect,
                    safeAreaInsets: UIEdgeInsets,
                    statusBarHeight: CGFloat,
                    orientation: UIInterfaceOrientation,
                    idiom: UIUserInterfaceIdiom,
                    displayCornerRadius: CGFloat) -> CGRect
  {
    guard idiom == .phone else {
      // no notch to stay clear of, and the window goes under the home indicator, which hides when it's idle; the
      // screen's corners clip the window's bottom corners
      return sceneBounds.inset(by: UIEdgeInsets(top: statusBarHeight, left: 0, bottom: 0, right: 0))
    }

    // the gap at the phone's bottom edge follows the screen's round corners, which are much larger on big phones, and is
    // a bit smaller than the corners
    let bottomEdgeGap = (displayCornerRadius * Constants.bottomEdgeGapRatio).rounded(.up)
    let insets: UIEdgeInsets
    switch orientation {
    case .portrait,
         .portraitUpsideDown:
      insets = UIEdgeInsets(top: safeAreaInsets.top, left: 0, bottom: bottomEdgeGap, right: 0)
    case .landscapeLeft:
      // the phone's bottom edge is on the left
      insets = UIEdgeInsets(top: 0, left: bottomEdgeGap, bottom: 0, right: safeAreaInsets.right)
    case .landscapeRight:
      // the phone's bottom edge is on the right
      insets = UIEdgeInsets(top: 0, left: safeAreaInsets.left, bottom: 0, right: bottomEdgeGap)
    case .unknown:
      insets = safeAreaInsets
    @unknown default:
      insets = safeAreaInsets
    }
    return sceneBounds.inset(by: insets)
  }

  /// Returns the radius of the window's corners on a device.
  ///
  /// - Parameters:
  ///   - idiom: The device's interface idiom.
  ///   - displayCornerRadius: The radius of the screen's corners.
  /// - Returns: The radius.
  static func cornerRadius(idiom: UIUserInterfaceIdiom, displayCornerRadius: CGFloat) -> CGFloat {
    switch idiom {
    case .phone,
         .pad:
      return displayCornerRadius > 0 ? Constants.roundedScreenCornerRadius : Constants.squareScreenCornerRadius
    default:
      return 0
    }
  }

  /// The scene state that the window's frame is made for.
  private struct FrameState {

    let sceneBounds: CGRect
    let orientation: UIInterfaceOrientation
    let statusBarHeight: CGFloat
    let frame: CGRect
  }

  // MARK: - Constants

  private enum Constants {

    /// The corner radius on a device with round screen corners.
    static let roundedScreenCornerRadius: CGFloat = 12

    /// The corner radius on a device with square screen corners.
    static let squareScreenCornerRadius: CGFloat = 4

    /// The gap at the phone's bottom edge, as a part of the screen's corner radius.
    static let bottomEdgeGapRatio: CGFloat = 0.85
  }
}

@available(iOS 26.0, *)
private extension UIScrollView {

  /// Whether the top edge effect is hidden, as a property that `UIAppearance` can set.
  @objc dynamic var chouti_hidesTopEdgeEffect: Bool {
    get { topEdgeEffect.isHidden }
    set { topEdgeEffect.isHidden = newValue }
  }
}

#endif
