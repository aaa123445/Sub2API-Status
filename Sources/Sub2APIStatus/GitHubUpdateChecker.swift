import Combine
import Foundation

struct GitHubRelease: Decodable {
    let tagName: String
    let htmlURL: URL
    let name: String?

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case name
    }
}

@MainActor
final class GitHubUpdateChecker: ObservableObject {
    enum State {
        case idle
        case checking
        case current(version: String)
        case aheadOfLatest(currentVersion: String, latestVersion: String)
        case updateAvailable(GitHubRelease)
        case failed(String)
    }

    static let currentVersion = "0.2.0"
    private static let latestReleaseURL = URL(
        string: "https://api.github.com/repos/aaa123445/Sub2API-Status/releases/latest"
    )!

    @Published private(set) var state: State = .idle

    func checkForUpdates() async {
        if case .checking = state { return }
        state = .checking
        do {
                var request = URLRequest(url: Self.latestReleaseURL)
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                request.setValue("Sub2API-Status/\(Self.currentVersion)", forHTTPHeaderField: "User-Agent")

                let (data, response) = try await URLSession.shared.data(for: request)
                guard let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode) else {
                    throw UpdateCheckError.invalidResponse
                }

                let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
                guard let latest = Self.numericVersion(release.tagName),
                      let current = Self.numericVersion(Self.currentVersion) else {
                    throw UpdateCheckError.invalidVersion
                }

                switch Self.compare(latest, current) {
                case .orderedAscending:
                    state = .aheadOfLatest(
                        currentVersion: Self.currentVersion,
                        latestVersion: release.tagName
                    )
                case .orderedSame:
                    state = .current(version: release.tagName)
                case .orderedDescending:
                    state = .updateAvailable(release)
                }
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    private static func numericVersion(_ value: String) -> [Int]? {
        let version = value.hasPrefix("v") ? String(value.dropFirst()) : value
        let components = version.split(separator: ".")
        guard !components.isEmpty else { return nil }
        let numbers = components.compactMap { Int($0) }
        return numbers.count == components.count ? numbers : nil
    }

    private static func compare(_ candidate: [Int], _ current: [Int]) -> ComparisonResult {
        for index in 0..<max(candidate.count, current.count) {
            let candidatePart = index < candidate.count ? candidate[index] : 0
            let currentPart = index < current.count ? current[index] : 0
            if candidatePart != currentPart {
                return candidatePart > currentPart ? .orderedDescending : .orderedAscending
            }
        }
        return .orderedSame
    }
}

private enum UpdateCheckError: LocalizedError {
    case invalidResponse
    case invalidVersion

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "GitHub 返回了无效响应。"
        case .invalidVersion:
            "GitHub Release 版本号格式无效。"
        }
    }
}
