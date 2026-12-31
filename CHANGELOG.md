# CHANGELOG

## Unreleased

- Add `AquaTrafficLightButtons` to draw Aqua-style traffic light buttons over a titled `NSWindow`'s system buttons (macOS).
- Add `Router` to present, dismiss, push and pop views.
- Add `PresentingView`, a presenting view for `Router` that slides pages up and down.
- Add `NavigationView`, a navigation view for `Router` that slides pages in from the right and out to the right, under an optional bar.
- Add `NoNotchWindow`, a window with rounded corners that stays clear of the notch (iOS).
- Add `TopHighlightLayer`, a layer that draws a thin bright line along a rounded rectangle's top edge.
- Add `KeyEquivalent`, a keyboard shortcut.
- Add `Toolbar`, a bar of buttons along the bottom of a page (iOS).
- Add `ListView`, a scrolling list of rows.
- Add `BarShadowLayer` and `BarShadowNode` to draw the shadow of a bar in a page.
- Add callbacks for the events of an `NSWindow`, such as `onWillClose(block:)` and `onKeyChanged(callImmediately:block:)` (macOS).
- Fix a memory leak when a callback of `CALayer.onBoundsChange(block:)` cancels itself.
- Add `WindowsManager` to show windows and keep them until they close (macOS).
- Add `AnimationTimeline` to play layer animations, delays and blocks in sequence, in parallel or on repeat.
- Add `CALayer.border`, a solid or gradient border that follows the layer's corners or shape.

## [0.0.1](https://github.com/honghaoz/ChouTiUI/releases/tag/0.0.1) (2025-04-17)

- Initial release 🎉
