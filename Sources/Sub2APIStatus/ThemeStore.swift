import AppKit
import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case light
    case dark
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: "白天"
        case .dark: "黑夜"
        case .system: "跟随系统"
        }
    }

    var symbol: String {
        switch self {
        case .light: "sun.max"
        case .dark: "moon"
        case .system: "circle.lefthalf.filled"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .system: nil
        }
    }

    var next: AppearanceMode {
        switch self {
        case .light: .dark
        case .dark: .system
        case .system: .light
        }
    }
}

enum ColorPreset: String, CaseIterable, Identifiable {
    case graphite
    case ocean
    case emerald
    case amber

    var id: String { rawValue }

    var title: String {
        switch self {
        case .graphite: "黑白"
        case .ocean: "海蓝"
        case .emerald: "翡翠"
        case .amber: "琥珀"
        }
    }
}

@MainActor
final class ThemeStore: ObservableObject {
    @Published var appearance: AppearanceMode {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: "appearanceMode")
            applyAppearance()
        }
    }

    @Published var preset: ColorPreset {
        didSet { UserDefaults.standard.set(preset.rawValue, forKey: "colorPreset") }
    }

    @Published var glassIntensity: Double {
        didSet { UserDefaults.standard.set(glassIntensity, forKey: "glassIntensity") }
    }

    init() {
        appearance = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "appearanceMode") ?? "") ?? .system
        preset = ColorPreset(rawValue: UserDefaults.standard.string(forKey: "colorPreset") ?? "") ?? .graphite
        glassIntensity = min(max(UserDefaults.standard.object(forKey: "glassIntensity") as? Double ?? 55, 0), 100)
        applyAppearance()
    }

    var glassStrength: Double {
        min(max(glassIntensity / 100, 0), 1)
    }

    func cycleAppearance() {
        appearance = appearance.next
    }

    var nsAppearance: NSAppearance? {
        switch appearance {
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        case .system: nil
        }
    }

    private func applyAppearance() {
        NSApp.appearance = nsAppearance
    }

    // MARK: - Optical Palette Tokens
    let night = Color(red: 0.04314, green: 0.07451, blue: 0.13333)
    let nightDeep = Color(red: 0.02353, green: 0.03922, blue: 0.07451)

    // MARK: - Adaptive Light / Dark Helpers
    func primaryText(for scheme: ColorScheme) -> Color {
        scheme == .dark ? .white : Color(red: 0.06, green: 0.09, blue: 0.16)
    }

    func secondaryText(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.56, green: 0.68, blue: 0.81)
            : Color(red: 0.27, green: 0.34, blue: 0.44)
    }

    func surface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? night : Color(red: 0.935, green: 0.952, blue: 0.976)
    }

    func secondarySurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.05) : Color.white.opacity(0.44)
    }

    func separator(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.14)
    }

    func accent(for scheme: ColorScheme, preset preview: ColorPreset? = nil) -> Color {
        switch preview ?? preset {
        case .graphite:
            return Color(white: scheme == .dark ? 0.94 : 0.12)
        case .ocean:
            return scheme == .dark
                ? Color(red: 0.28, green: 0.65, blue: 0.92)
                : Color(red: 0.04, green: 0.33, blue: 0.62)
        case .emerald:
            return scheme == .dark
                ? Color(red: 0.25, green: 0.72, blue: 0.52)
                : Color(red: 0.05, green: 0.36, blue: 0.25)
        case .amber:
            return scheme == .dark
                ? Color(red: 0.95, green: 0.65, blue: 0.25)
                : Color(red: 0.49, green: 0.25, blue: 0.03)
        }
    }

    func ctaForeground(for scheme: ColorScheme) -> Color {
        guard scheme == .dark else { return .white }
        return preset == .graphite ? .black : nightDeep
    }

    func success(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.28, green: 0.86, blue: 0.62)
            : Color(red: 0.04, green: 0.41, blue: 0.27)
    }

    func failure(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 1, green: 0.46, blue: 0.51)
            : Color(red: 0.63, green: 0.12, blue: 0.23)
    }
}
