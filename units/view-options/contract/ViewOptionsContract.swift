// clear-contract: view-options
import Foundation
import SwiftUI

// MARK: - Zoom

/// The app-wide text zoom for both panes, the guide and Version History. Stored state: release 1.7 keeps it
/// in user defaults under `key` as a Double (1.0 = 100%); a missing or non-positive value means 100%.
nonisolated public enum ViewZoomSettings {
    public static let key = "ViewZoom"
    public static let defaultZoom = 1.0
    /// The steps Zoom In and Zoom Out move between, smallest first.
    public static let levels: [Double] = [0.7, 0.8, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0]
    public static let minimumZoom = 0.7
    public static let maximumZoom = 3.0
    /// Font size, in points, of the source pane's text at 100%. The source pane's font is this times the zoom.
    public static let baseSourceFontSize = 13.0
    /// A pinch that ends within this distance of 100% (as a fraction: 0.04 is 4 points of percentage)
    /// settles on exactly 100%.
    public static let pinchSnapToActualSize = 0.04
}

/// The View menu's zoom items, in order, and their shortcuts (all with ⌘).
nonisolated public enum ZoomCommand: String, CaseIterable, Sendable {
    case zoomIn
    case zoomOut
    case actualSize

    public var title: String {
        switch self {
        case .zoomIn: "Zoom In"
        case .zoomOut: "Zoom Out"
        case .actualSize: "Actual Size"
        }
    }

    public var keyEquivalent: Character {
        switch self {
        case .zoomIn: "+"
        case .zoomOut: "-"
        case .actualSize: "0"
        }
    }

    /// A second key that performs the command with ⌘, with no menu item of its own: "=" for Zoom In (the "+" key
    /// without Shift, as the guide promises), nil for the others.
    public var alternateKeyEquivalent: Character? {
        switch self {
        case .zoomIn: "="
        case .zoomOut, .actualSize: nil
        }
    }
}

/// Reads and changes the stored zoom. Observable, so views showing `zoom` update when it changes.
public protocol ViewZoomControlling: AnyObject, Observable {
    /// The stored zoom, or 1.0 when none (or a non-positive value) is stored.
    var zoom: Double { get }
    var canZoomIn: Bool { get }
    var canZoomOut: Bool { get }
    /// To the next larger level; at or above the largest, stays at the largest.
    func zoomIn()
    /// To the next smaller level; at or below the smallest, stays at the smallest.
    func zoomOut()
    /// Back to 100%.
    func actualSize()
    /// Stores `zoom` as given, clamped to `minimumZoom`…`maximumZoom` (not rounded or moved to a level). A value
    /// that isn't a number leaves the zoom unchanged. Pinch to zoom stores the zoom it settles on through this.
    func setZoom(_ zoom: Double)
    /// The zoom as a whole percentage, such as "125%".
    func percentageText() -> String
}

/// The phase of one trackpad magnify event.
nonisolated public enum PinchPhase: Sendable {
    case began
    case changed
    case ended
    case cancelled
}

/// Pinch to zoom, for every window that shows text. While pinching, the window's panes are only magnified as
/// images; the zoom is stored once, when the pinch ends.
public protocol PinchToZooming: AnyObject {
    /// True from the first magnify event of a pinch until the panes have been laid out at the new zoom after it
    /// ends. Linked scrolling ignores scrolling reported meanwhile: wire it to the linked-scrolling factory's
    /// `isPinching`.
    var isPinching: Bool { get }
    /// Handles one magnify event (`magnification` as `NSEvent.magnification` reports it) and returns the factor
    /// the panes are magnified by now, relative to the zoom when the pinch began. On `.ended` or `.cancelled`
    /// it stores the settled zoom and returns the factor reached.
    @discardableResult
    func handleMagnify(phase: PinchPhase, magnification: Double) -> Double
    /// Starts handling the trackpad's magnify events in every window (called once, at launch).
    func start()
}

// MARK: - Dark Mode

/// The app's Dark Mode setting, applied to every window. Stored state: release 1.7 keeps the raw value in
/// user defaults under `key`; a missing or unknown value means `.system`.
nonisolated public enum AppAppearance: String, CaseIterable, Identifiable, Sendable {
    case dark
    case system
    case light

    public static let key = "AppAppearance"

    public var id: Self { self }

    /// The menu title.
    public var title: String {
        switch self {
        case .dark: "On"
        case .system: "System Default"
        case .light: "Off"
        }
    }

    /// The toolbar button's SF Symbol.
    public var symbol: String {
        switch self {
        case .dark: "moon.fill"
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        }
    }
}

/// Reads, stores and applies the Dark Mode setting. Observable, so menus show the current choice.
public protocol AppAppearanceControlling: AnyObject, Observable {
    var appearance: AppAppearance { get }
    /// Stores `appearance` and applies it to the whole app at once.
    func setAppearance(_ appearance: AppAppearance)
    /// Applies the stored appearance (at launch, before any window or the open panel appears).
    func applyStoredAppearance()
}

// MARK: - Entry point

/// Implemented by `public enum ViewOptionsUnit` in `src/`.
public protocol ViewOptionsEntryPoint {
    static func makeZoom(defaults: UserDefaults) -> any ViewZoomControlling
    /// One for the app. The settled zoom is stored through `zoom.setZoom(_:)`.
    static func makePinchToZoom(zoom: any ViewZoomControlling) -> any PinchToZooming
    /// `apply` sets the whole app's appearance; the app passes one that sets `NSApp.appearance` (nil for
    /// System Default), which also sets the web views' `prefers-color-scheme`.
    static func makeAppearance(defaults: UserDefaults, apply: @escaping (AppAppearance) -> Void) -> any AppAppearanceControlling

    /// The toolbar's Zoom Out / Zoom In control group.
    static func makeZoomButtons(zoom: any ViewZoomControlling) -> AnyView
    /// The toolbar's Dark Mode menu.
    static func makeDarkModeMenu(appearance: any AppAppearanceControlling) -> AnyView
    /// View menu: Zoom In, Zoom Out, Actual Size.
    static func makeZoomMenuItems(zoom: any ViewZoomControlling) -> AnyView
    /// View menu: the Dark Mode picker.
    static func makeDarkModeMenuItems(appearance: any AppAppearanceControlling) -> AnyView
}
