import SwiftUI

struct DashboardView: View {
    @ObservedObject var model: UsageModel
    @State private var showingSettings = false

    var body: some View {
        Group {
            if showingSettings {
                SettingsView(model: model, onClose: { showingSettings = false })
            } else {
                dashboard
            }
        }
        .frame(width: 360, height: 430)
        .background(.ultraThinMaterial)
    }

    private var dashboard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Text("S2").font(.system(size: 11, weight: .bold)).foregroundStyle(.background)
                    .frame(width: 28, height: 28).background(.primary, in: RoundedRectangle(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Sub2API").font(.system(size: 13, weight: .semibold))
                    Text(model.baseURL.isEmpty ? "未配置服务器" : hostName)
                        .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                    .buttonStyle(.plain).help("设置")
            }
            .padding(.bottom, 16)

            Text("账户余额").font(.system(size: 11)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("¥").font(.system(size: 14, weight: .medium))
                Text(formatted(snapshot.remaining ?? snapshot.balance))
                    .font(.system(size: 30, weight: .semibold, design: .rounded)).contentTransition(.numericText())
                Spacer()
            }
            .padding(.top, 2)
            .padding(.bottom, 17)

            Divider()
            HStack {
                Text("实时数据").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                Spacer()
                if model.isLoading { ProgressView().controlSize(.small) }
                Button { Task { await model.refresh() } } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain).help("立即刷新")
            }
            .padding(.vertical, 11)

            metricRow("累计请求", value: integer(snapshot.totalRequests))
            metricRow("累计 Token", value: compact(snapshot.totalTokens))
            metricRow("缓存读取", value: compact(snapshot.cacheReadTokens))
            metricRow("缓存命中率", value: percent(snapshot.cacheHitRate))

            Spacer(minLength: 8)
            if let error = model.errorMessage {
                Text(error).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(2)
                    .padding(.bottom, 7)
            }
            HStack {
                Circle().fill(model.errorMessage == nil ? Color.primary : Color.secondary).frame(width: 5, height: 5)
                Text(model.errorMessage == nil ? "更新于 \(snapshot.fetchedAt.formatted(date: .omitted, time: .shortened))" : "显示最近一次成功数据")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.top, 9)
            .overlay(alignment: .top) { Divider() }
        }
        .padding(17)
    }

    private var hostName: String {
        URL(string: model.baseURL.contains("://") ? model.baseURL : "https://\(model.baseURL)")?.host ?? model.baseURL
    }

    private func metricRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.system(size: 12, weight: .medium, design: .rounded)).monospacedDigit()
        }
        .padding(.vertical, 9)
        .overlay(alignment: .bottom) { Divider().opacity(0.55) }
    }

    private func formatted(_ value: Decimal?) -> String {
        guard let value else { return "--" }
        return NSDecimalNumber(decimal: value).stringValue
    }

    private func integer(_ value: Int?) -> String { value.map { $0.formatted() } ?? "--" }
    private func compact(_ value: Int?) -> String {
        guard let value else { return "--" }
        return value.formatted(.number.notation(.compactName))
    }
    private func percent(_ value: Double?) -> String {
        value.map { "\(($0 * 100).formatted(.number.precision(.fractionLength(1))))%" } ?? "--"
    }
}

struct SettingsView: View {
    @ObservedObject var model: UsageModel
    var onClose: (() -> Void)? = nil
    @State private var apiKey = KeychainStore.read() ?? ""
    @State private var statusMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 8) {
                if let onClose {
                    Button(action: onClose) { Image(systemName: "chevron.left") }.buttonStyle(.plain)
                }
                Text("连接设置").font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Sub2API 地址").font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                TextField("https://api.example.com", text: $model.baseURL)
                    .textFieldStyle(.roundedBorder).font(.system(size: 11))
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("API Key").font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                SecureField("粘贴 API Key", text: $apiKey)
                    .textFieldStyle(.roundedBorder).font(.system(size: 11))
                Text("密钥保存在 macOS 钥匙串中").font(.system(size: 9)).foregroundStyle(.tertiary)
            }
            if let statusMessage {
                Text(statusMessage).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Spacer()
            HStack {
                Button("测试连接") {
                    Task {
                        do {
                            _ = try await UsageClient().fetch(baseURL: model.baseURL, apiKey: apiKey)
                            statusMessage = "连接正常"
                        } catch { statusMessage = error.localizedDescription }
                    }
                }
                .buttonStyle(.plain)
                Spacer()
                Button("保存设置") {
                    do {
                        try model.saveSettings(apiKey: apiKey)
                        statusMessage = "设置已保存"
                        onClose?()
                    } catch { statusMessage = error.localizedDescription }
                }
                .buttonStyle(.borderedProminent).tint(.primary)
            }
        }
        .padding(17)
        .frame(width: 360, height: 430)
        .background(.ultraThinMaterial)
    }
}
