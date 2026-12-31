//
//  FullSizeLayerTracker.swift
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

/// Keeps a host layer's full size sublayers and mask at its bounds, including while the bounds animate.
///
/// A tracked layer has a copy of each of the host layer's bounds animations. The copies are updated whenever the host
/// layer's animations change, so the tracked layer moves with the host layer however its animations are made: stacked,
/// interrupted, paused or removed. A layer can follow the host layer's corners in the same way.
///
/// A layer is no longer tracked as soon as it leaves the host layer.
final class FullSizeLayerTracker {

  /// How a tracked layer gets its corners.
  enum Corners {

    /// The layer keeps its own corners.
    case own

    /// The layer has the host layer's corners, but none while the host layer clips. The host layer already cuts them then,
    /// and cutting them twice makes their edges too light.
    case hostUnlessClipped

    /// The layer has the host layer's corners.
    case host
  }

  /// A layer that follows the host layer.
  private final class TrackedLayer {

    /// The copies of one of the host layer's animations.
    ///
    /// The animations are weak, since nothing tells when they finish. An animation retains its delegate, which can retain
    /// the host layer.
    struct Copies {
      let source: WeakBox<CAAnimation>
      let animations: [(key: String, animation: WeakBox<CAAnimation>)]
    }

    let layer: CALayer

    /// How far the layer extends past each edge of the host layer's bounds.
    var expansion: CGFloat

    let corners: Corners

    /// The copies of the host layer's animations, by the animations' keys on the host layer.
    private var copies: [String: Copies] = [:]

    init(layer: CALayer, expansion: CGFloat, corners: Corners) {
      self.layer = layer
      self.expansion = expansion
      self.corners = corners
    }

    func updateFrame(from hostBounds: CGRect) {
      layer.disableActions(for: "position", "bounds") {
        // the host layer can be too small for a negative expansion
        let size = CGSize(width: max(0, hostBounds.width + 2 * expansion), height: max(0, hostBounds.height + 2 * expansion))
        layer.frame = CGRect(x: hostBounds.midX - size.width / 2, y: hostBounds.midY - size.height / 2, width: size.width, height: size.height)
      }
    }

    func updateCorners(from hostLayer: CALayer) {
      guard corners != .own else {
        return
      }
      layer.disableActions(for: "cornerRadius", "cornerCurve", "maskedCorners") {
        layer.cornerRadius = hasCorners(of: hostLayer) ? max(0, hostLayer.cornerRadius + expansion) : 0
        layer.cornerCurve = hostLayer.cornerCurve
        layer.maskedCorners = hostLayer.maskedCorners
      }
    }

    private func hasCorners(of hostLayer: CALayer) -> Bool {
      switch corners {
      case .own:
        return false
      case .hostUnlessClipped:
        return !hostLayer.masksToBounds
      case .host:
        return true
      }
    }

    /// Brings the copies in line with the host layer's animations.
    ///
    /// - Parameter hostLayer: The host layer.
    func updateCopies(from hostLayer: CALayer) {
      for (key, copies) in copies where copies.source.object == nil || hostLayer.animation(forKey: key) !== copies.source.object {
        removeCopies(copies)
        self.copies.removeValue(forKey: key)
      }

      for key in hostLayer.animationKeys() ?? [] where copies[key] == nil {
        guard let animation = hostLayer.animation(forKey: key) else {
          continue
        }
        var newCopies = animation.fullSizeCopies(bounds: hostLayer.bounds, anchorPoint: layer.anchorPoint, expansion: expansion)
        if hasCorners(of: hostLayer) {
          newCopies += animation.cornerCopies(expansion: expansion)
        }
        guard !newCopies.isEmpty else {
          continue
        }
        copies[key] = Copies(
          source: WeakBox(animation),
          animations: newCopies.map { copy in
            let copyKey = layer.uniqueAnimationKey(key: (copy as? CAPropertyAnimation)?.keyPath ?? key)
            layer.addWithOwnTiming(copy, forKey: copyKey)
            return (copyKey, WeakBox(layer.animation(forKey: copyKey)))
          }
        )
      }
    }

    func removeAllCopies() {
      copies.values.forEach(removeCopies)
      copies.removeAll()
    }

    private func removeCopies(_ copies: Copies) {
      // the key can belong to another animation by now, if the copy has finished
      for (key, animation) in copies.animations {
        if let animation = animation.object, layer.animation(forKey: key) === animation {
          layer.removeAnimation(forKey: key)
        }
      }
    }
  }

  /// Called when the host layer's corners change, or whether it clips, after the tracked layers have them. While it's set,
  /// the tracker stays on the host layer without any tracked layers.
  var onCornersChange: ((_ hostLayer: CALayer) -> Void)? {
    didSet {
      if onCornersChange != nil, let hostLayer {
        observeCorners(of: hostLayer)
      } else {
        removeIfUnused()
      }
    }
  }

  private weak var hostLayer: CALayer?
  private var trackedLayers: [TrackedLayer] = []
  private var animationsToken: CancellableToken?
  private var boundsToken: CancellableToken?
  private var layersObservations: [NSKeyValueObservation] = []
  private var cornersObservations: [NSKeyValueObservation] = []

  init(hostLayer: CALayer) {
    self.hostLayer = hostLayer

    // order matters here, the animations are intercepted before the properties are observed, so that the interceptor only
    // changes the host layer's class instead of `CALayer`'s methods, see `InstanceMethodInterceptor`
    animationsToken = hostLayer.onAnimationsChange { [weak self] hostLayer in
      self?.trackedLayers.forEach { $0.updateCopies(from: hostLayer) }
    }
    boundsToken = hostLayer.onBoundsChange { [weak self] _, _, newBounds in
      self?.trackedLayers.forEach { $0.updateFrame(from: newBounds) }
    }
    layersObservations = [
      hostLayer.observe(\.sublayers) { [weak self] _, _ in self?.untrackDepartedLayers() },
      hostLayer.observe(\.mask) { [weak self] _, _ in self?.untrackDepartedLayers() },
    ]
  }

  deinit {
    boundsToken?.cancel()
    animationsToken?.cancel()
  }

  /// Starts to keep a layer at the host layer's bounds.
  ///
  /// - Parameters:
  ///   - layer: The layer to track, a sublayer or the mask of the host layer.
  ///   - expansion: How far the layer extends past each edge of the bounds.
  ///   - corners: How the layer gets its corners. It's only used when the layer isn't tracked yet.
  func track(_ layer: CALayer, expandedBy expansion: CGFloat = 0, corners: Corners = .own) {
    guard let hostLayer else {
      return
    }

    let trackedLayer: TrackedLayer
    if let existingTrackedLayer = trackedLayers.first(where: { $0.layer === layer }) {
      guard existingTrackedLayer.expansion != expansion else {
        return
      }
      trackedLayer = existingTrackedLayer
      trackedLayer.expansion = expansion
      trackedLayer.removeAllCopies()
    } else {
      trackedLayer = TrackedLayer(layer: layer, expansion: expansion, corners: corners)
      trackedLayers.append(trackedLayer)
    }
    if corners != .own {
      observeCorners(of: hostLayer)
    }
    trackedLayer.updateFrame(from: hostLayer.bounds)
    trackedLayer.updateCorners(from: hostLayer)
    trackedLayer.updateCopies(from: hostLayer)
  }

  private func observeCorners(of hostLayer: CALayer) {
    guard cornersObservations.isEmpty else {
      return
    }
    cornersObservations = [
      hostLayer.observe(\.cornerRadius) { [weak self] hostLayer, _ in self?.updateCorners(from: hostLayer) },
      hostLayer.observe(\.cornerCurve) { [weak self] hostLayer, _ in self?.updateCorners(from: hostLayer) },
      hostLayer.observe(\.maskedCorners) { [weak self] hostLayer, _ in self?.updateCorners(from: hostLayer) },
      hostLayer.observe(\.masksToBounds) { [weak self] hostLayer, _ in
        // some corner animations are only copied while the host layer doesn't clip
        for trackedLayer in self?.trackedLayers ?? [] where trackedLayer.corners == .hostUnlessClipped {
          trackedLayer.removeAllCopies()
          trackedLayer.updateCopies(from: hostLayer)
        }
        self?.updateCorners(from: hostLayer)
      },
    ]
  }

  private func updateCorners(from hostLayer: CALayer) {
    trackedLayers.forEach { $0.updateCorners(from: hostLayer) }
    onCornersChange?(hostLayer)
  }

  /// Stops tracking the layers that left the host layer. They stay at their size, without the copies.
  private func untrackDepartedLayers() {
    // a mask's superlayer is the layer that it masks
    let departedLayers = trackedLayers.filter { $0.layer.superlayer !== hostLayer }
    trackedLayers.removeAll { $0.layer.superlayer !== hostLayer }
    departedLayers.forEach { $0.removeAllCopies() }
    removeIfUnused()
  }

  private func removeIfUnused() {
    if trackedLayers.isEmpty, onCornersChange == nil {
      hostLayer?.fullSizeLayerTracker = nil
    }
  }
}

extension CALayer {

  private enum AssociateKey {
    static let fullSizeLayerTracker = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
  }

  /// The tracker of the layer's full size sublayers and mask, `nil` when there are none.
  fileprivate(set) var fullSizeLayerTracker: FullSizeLayerTracker? {
    get { getAssociatedObject(for: AssociateKey.fullSizeLayerTracker) as? FullSizeLayerTracker }
    set { setAssociatedObject(newValue, for: AssociateKey.fullSizeLayerTracker) }
  }

  func makeFullSizeLayerTrackerIfNeeded() -> FullSizeLayerTracker {
    if let fullSizeLayerTracker {
      return fullSizeLayerTracker
    }
    let tracker = FullSizeLayerTracker(hostLayer: self)
    fullSizeLayerTracker = tracker
    return tracker
  }
}
