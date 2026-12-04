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
        case .graphite: "石墨"
        case .ocean: "海蓝"
        case .emerald: "翡翠"
        case .amber: "琥珀"
        }
    }

    var color: Color {
        switch self {
        case .graphite: Color(red: 0.72, green: 0.75, blue: 0.78)
        case .ocean: Color(red: 0.28, green: 0.65, blue: 0.92)
        case .emerald: Color(red: 0.25, green: 0.72, blue: 0.52)
        case .amber: Color(red: 0.95, green: 0.65, blue: 0.25)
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

    init() {
        appearance = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "appearanceMode") ?? "") ?? .system
        preset = ColorPreset(rawValue: UserDefaults.standard.string(forKey: "colorPreset") ?? "") ?? .graphite
        applyAppearance()
    }

    func cycleAppearance() {
        appearance = appearance.next
    }

    var colorScheme: ColorScheme {
        switch appearance {
        case .light: .light
        case .dark: .dark
        case .system:
            NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .dark : .light
        }
    }

    private func applyAppearance() {
        switch appearance {
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        case .system:
            NSApp.appearance = nil
        }
    }

    func surface(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.105, green: 0.105, blue: 0.105)
            : Color(red: 0.965, green: 0.97, blue: 0.98)
    }

    func secondarySurface(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.055) : Color.black.opacity(0.045)
    }

    func separator(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.12)
    }
}
