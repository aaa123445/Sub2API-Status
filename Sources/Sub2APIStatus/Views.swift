import AppKit
import SwiftUI

struct DashboardView: View {
    @ObservedObject var model: UsageModel
    @ObservedObject var availabilityMonitor: AvailabilityMonitor
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var glassNamespace
    @State private var showingSettings: Bool

    init(model: UsageModel, availabilityMonitor: AvailabilityMonitor) {
        self.model = model
        self.availabilityMonitor = availabilityMonitor
        _showingSettings = SwiftUI.State<Bool>(wrappedValue: false)
    }

    var body: some View {
        Group {
            if showingSettings {
                SettingsView(
                    model: model,
                    availabilityMonitor: availabilityMonitor,
                    width: 380,
                    height: 520,
                    onClose: { showingSettings = false }
                )
            } else {
                dashboard
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background { GlassBackdrop(theme: theme) }
            }
        }
        .frame(width: 380, height: 520, alignment: .top)
        .preferredColorScheme(theme.appearance.colorScheme)
    }

    private var dashboard: some View {
        let snapshot = model.snapshot
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text("S2")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(theme.accent(for: scheme))
                    .frame(width: 34, height: 34)
                    .background(
                        LinearGradient(
                            colors: [theme.surface(for: scheme), theme.secondarySurface(for: scheme)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(theme.separator(for: scheme), lineWidth: 1)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sub2API").font(.system(size: 15, weight: .semibold)).foregroundStyle(theme.primaryText(for: scheme))
                    Text(model.baseURL.isEmpty ? "未配置服务器" : hostName)
                        .font(.system(size: 12)).foregroundStyle(theme.secondaryText(for: scheme)).lineLimit(1)
                }
                Spacer()
                HStack(spacing: 6) {
                    Button(action: theme.cycleAppearance) {
                        Image(systemName: theme.appearance.symbol)
                            .frame(width: 32, height: 32)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("切换主题")
                    .accessibilityValue(theme.appearance.title)
                    .help("当前主题：\(theme.appearance.title)，点击切换至\(theme.appearance.next.title)")

                    Button { showingSettings = true } label: {
                        Image(systemName: "gearshape")
                            .frame(width: 32, height: 32)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("设置")
                    .help("设置")
                }
                .buttonStyle(.plain)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(theme.primaryText(for: scheme))
            }
            .padding(.horizontal, 4)
            .frame(height: 40)

            GlassPanel(theme: theme, reduceMotion: reduceMotion) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(snapshot.balance != nil ? "账户余额" : "剩余额度")
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(theme.secondaryText(for: scheme))
                        Spacer()
                        Text("可用余额").font(.system(size: 12)).foregroundStyle(theme.secondaryText(for: scheme))
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(snapshot.formattedAmount ?? "--")
                            .font(.system(size: 34, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(theme.accent(for: scheme))
                            .contentTransition(.numericText(countsDown: false))
                            .lineLimit(1).minimumScaleFactor(0.72)
                        Spacer(minLength: 0)
                        Text(money(snapshot.remaining))
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(theme.secondaryText(for: scheme))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    if let limit = snapshot.dailyLimit, limit > 0, let used = snapshot.used {
                        quotaProgress(used: used, limit: limit)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GlassPanel(theme: theme, reduceMotion: reduceMotion) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("用量与缓存")
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.secondaryText(for: scheme))
                        Spacer()
                        periodPicker
                    }
                    HStack(spacing: 8) {
                        metricTile(
                            "请求数",
                            value: integer(selectedDailyValue(\.requests, fallback: snapshot.today.requests)),
                            detail: nil,
                            symbol: "doc.text"
                        )
                        metricTile(
                            "Token 用量",
                            value: compact(selectedDailyValue(\.tokens, fallback: snapshot.today.tokens)),
                            detail: tokenBreakdown,
                            symbol: "cube"
                        )
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 9) {
                        cacheRing
                        VStack(alignment: .leading, spacing: 2) {
                            Text("缓存命中率").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.primaryText(for: scheme))
                            Text("缓存读取 / 输入 Token").font(.system(size: 11)).foregroundStyle(theme.secondaryText(for: scheme))
                        }
                        Spacer(minLength: 3)
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(compact(selectedDailyValue(\.cacheReadTokens, fallback: snapshot.today.cacheReadTokens)) + " tokens")
                                .font(.system(size: 12, weight: .semibold))
                                .monospacedDigit().foregroundStyle(theme.primaryText(for: scheme))
                                .lineLimit(1).minimumScaleFactor(0.68)
                            Text("缓存读取").font(.system(size: 11)).foregroundStyle(theme.secondaryText(for: scheme))
                        }
                    }
                }
            }

            GlassPanel(theme: theme, reduceMotion: reduceMotion) {
                availabilityHistory
            }

            HStack {
                Circle().fill(model.errorMessage == nil ? theme.success(for: scheme) : theme.failure(for: scheme)).frame(width: 7, height: 7)
                    .shadow(color: (model.errorMessage == nil ? theme.success(for: scheme) : theme.failure(for: scheme)).opacity(0.55), radius: 5)
                Text(model.errorMessage ?? (snapshot.fetchedAt == nil
                    ? "已连接"
                    : "已连接 · 更新于 \(snapshot.fetchedAt?.formatted(date: .omitted, time: .standard) ?? "")"))
                    .font(.system(size: 11))
                    .foregroundStyle(model.errorMessage == nil ? theme.secondaryText(for: scheme) : theme.failure(for: scheme))
                    .lineLimit(1).minimumScaleFactor(0.7).monospacedDigit()
                Spacer()
                Button { Task { await model.refresh() } } label: {
                    Label("刷新", systemImage: "arrow.clockwise").font(.system(size: 12, weight: .medium))
                }
                .modifier(AdaptiveGlassButton(theme: theme, reduceMotion: reduceMotion))
            }
            .padding(.horizontal, 4)
            .frame(height: 30)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.clear)
    }

    private var hostName: String {
        URL(string: model.baseURL.contains("://") ? model.baseURL : "https://\(model.baseURL)")?.host ?? model.baseURL
    }

    private var periodPicker: some View {
        AdaptiveGlassContainer(spacing: 2) {
            HStack(spacing: 2) {
                ForEach(UsagePeriod.allCases) { period in
                    let isSelected = model.selectedPeriod == period
                    Button { model.selectPeriod(period) } label: {
                        Text(period.rawValue)
                            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? theme.accent(for: scheme) : theme.secondaryText(for: scheme))
                            .frame(width: 46, height: 26)
                            .contentShape(Capsule())
                            .background {
                                if isSelected {
                                    Color.clear.modifier(PeriodSelectionGlass(
                                        accent: theme.accent(for: scheme),
                                        intensity: theme.glassStrength,
                                        namespace: glassNamespace
                                    ))
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(3)
            .background(theme.secondarySurface(for: scheme), in: Capsule())
            .overlay { Capsule().strokeBorder(theme.separator(for: scheme), lineWidth: 1) }
        }
        .animation(
            reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.5),
            value: model.selectedPeriod
        )
    }

    private func quotaProgress(used: Decimal, limit: Decimal) -> some View {
        let ratio = min(max(NSDecimalNumber(decimal: used / limit).doubleValue, 0), 1)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(money(used)).font(.system(size: 13, weight: .semibold)).monospacedDigit()
                Text("/ " + money(limit) + " 限额").font(.system(size: 12)).foregroundStyle(theme.secondaryText(for: scheme))
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.separator(for: scheme))
                    Capsule().fill(theme.primaryText(for: scheme).opacity(0.8)).frame(width: geometry.size.width * ratio)
                }
            }
            .frame(height: 6)
            HStack {
                Text("已使用 \((ratio * 100).formatted(.number.precision(.fractionLength(0))))%")
                Spacer()
                Text("剩余 " + money(limit - used))
            }
            .font(.system(size: 11)).foregroundStyle(theme.secondaryText(for: scheme)).monospacedDigit()
        }
    }

    private func metricTile(_ title: String, value: String, detail: String?, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol).font(.system(size: 12)).foregroundStyle(theme.secondaryText(for: scheme))
            Text(value).font(.system(size: 22, weight: .semibold)).monospacedDigit().foregroundStyle(theme.primaryText(for: scheme))
            if let detail {
                Text(detail).font(.system(size: 11)).foregroundStyle(theme.secondaryText(for: scheme)).lineLimit(1).minimumScaleFactor(0.65)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            theme.secondarySurface(for: scheme),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(theme.separator(for: scheme), lineWidth: 1)
        }
    }

    private var cacheRing: some View {
        ZStack {
            Circle().stroke(theme.separator(for: scheme), lineWidth: 4)
            Circle().trim(from: 0, to: cacheHitRate ?? 0)
                .stroke(theme.primaryText(for: scheme).opacity(0.88), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(cacheHitRate.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "--")
                .font(.system(size: 11, weight: .semibold)).monospacedDigit().foregroundStyle(theme.primaryText(for: scheme))
        }
        .frame(width: 36, height: 36)
    }

    private var tokenBreakdown: String {
        "输入 \(compact(selectedDailyValue(\.inputTokens, fallback: nil))) · 输出 \(compact(selectedDailyValue(\.outputTokens, fallback: nil)))"
    }

    private var availabilityHistory: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: "waveform.path")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.secondaryText(for: scheme))
                Text("模型可用性")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(theme.secondaryText(for: scheme))
                Spacer()
                Text(availabilityMonitor.enabled
                     ? availabilityMonitor.modelName.isEmpty ? "未配置模型" : availabilityMonitor.modelName
                     : "监控未启用")
                    .font(.system(size: 12))
                    .foregroundStyle(theme.secondaryText(for: scheme))
                    .lineLimit(1)
            }
            GeometryReader { geometry in
                let visibleSamples = Array(availabilityMonitor.samples.suffix(availabilityMonitor.displayCount))
                let slotCount = max(availabilityMonitor.displayCount, 1)
                let leadingEmptySlots = max(slotCount - visibleSamples.count, 0)
                let slotWidth = max((geometry.size.width - CGFloat(slotCount - 1)) / CGFloat(slotCount), 1)

                HStack(spacing: 1) {
                    ForEach(0..<slotCount, id: \.self) { slot in
                        let sampleIndex = slot - leadingEmptySlots
                        let sample = visibleSamples.indices.contains(sampleIndex) ? visibleSamples[sampleIndex] : nil
                        Capsule()
                            .fill(theme.separator(for: scheme))
                            .overlay {
                                if let sample {
                                    Capsule()
                                        .fill(sample.succeeded ? theme.success(for: scheme) : theme.failure(for: scheme))
                                        .accessibilityLabel(
                                            "\(sample.succeeded ? "可用" : "不可用")，\(sample.checkedAt.formatted(date: .abbreviated, time: .shortened))"
                                        )
                                }
                            }
                            .frame(width: slotWidth, height: 20)
                    }
                }
            }
            .frame(height: 20)
            HStack {
                Text("过去").frame(maxWidth: .infinity, alignment: .leading)
                Text(availabilityMonitor.isChecking ? "检测中" : (availabilityMonitor.enabled ? "现在" : "在设置中启用监控"))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 11))
            .foregroundStyle(theme.secondaryText(for: scheme))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("模型可用性历史")
    }

    private func selectedDailyValue<Value>(_ keyPath: KeyPath<DailyUsage, Value?>, fallback: Value?) -> Value? {
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.timeZone = .current
        dateFormatter.dateFormat = "yyyy-MM-dd"
        if model.selectedPeriod == .today, model.snapshot.daily.isEmpty {
            return fallback
        }
        let values = model.snapshot.daily.compactMap { $0[keyPath: keyPath] }
        if let first = values.first as? Decimal {
            return values.dropFirst().compactMap { $0 as? Decimal }.reduce(first, +) as? Value
        }
        if let first = values.first as? Int {
            return values.dropFirst().compactMap { $0 as? Int }.reduce(first, +) as? Value
        }
        if let first = values.first as? Double {
            return values.dropFirst().compactMap { $0 as? Double }.reduce(first, +) as? Value
        }
        return model.selectedPeriod == .today ? fallback : nil
    }

    private var cacheHitRate: Double? {
        CacheHitRate.calculate(
            cacheReadTokens: selectedDailyValue(\.cacheReadTokens, fallback: model.snapshot.today.cacheReadTokens),
            inputTokens: selectedDailyValue(\.inputTokens, fallback: nil)
        )
    }

    private func compact(_ value: Int?) -> String {
        TokenCountFormat.millions(value)
    }

    private func money(_ value: Decimal?) -> String {
        guard let value else { return "--" }
        return "$" + value.formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: "en_US")))
    }

    private func duration(_ value: Double?) -> String {
        value.map { ($0 / 1000).formatted(.number.precision(.fractionLength(2))) + "s" } ?? "--"
    }

    private func integer(_ value: Int?) -> String { value.map { $0.formatted() } ?? "--" }
}

struct SettingsView: View {
    @ObservedObject var model: UsageModel
    @ObservedObject var availabilityMonitor: AvailabilityMonitor
    var width: CGFloat = 396
    var height: CGFloat = 580
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var updateChecker = GitHubUpdateChecker()
    var onClose: (() -> Void)? = nil
    @State private var apiKey: String
    @State private var serverURL: String
    @State private var statusMessage: String?
    @State private var launchAtLogin: Bool
    @FocusState private var focusedField: SettingsField?

    init(
        model: UsageModel,
        availabilityMonitor: AvailabilityMonitor,
        width: CGFloat = 396,
        height: CGFloat = 580,
        onClose: (() -> Void)? = nil
    ) {
        self.model = model
        self.availabilityMonitor = availabilityMonitor
        self.width = width
        self.height = height
        self.onClose = onClose
        _apiKey = SwiftUI.State<String>(wrappedValue: KeychainStore.read() ?? "")
        _serverURL = SwiftUI.State<String>(wrappedValue: model.baseURL)
        _statusMessage = SwiftUI.State<String?>(wrappedValue: nil)
        _launchAtLogin = SwiftUI.State<Bool>(wrappedValue: LoginItemManager.isEnabled)
    }

    private var isFormValid: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                    }
                    .modifier(AdaptiveGlassButton(theme: theme, reduceMotion: reduceMotion))
                    .help("返回")
                }
                Text("连接设置")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.primaryText(for: scheme))
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, onClose == nil ? 32 : 12)
            .padding(.bottom, 10)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    glassSection {
                        VStack(alignment: .leading, spacing: 10) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Sub2API 地址")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(theme.secondaryText(for: scheme))
                                TextField("https://api.example.com", text: $serverURL)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 13))
                                    .foregroundStyle(theme.primaryText(for: scheme))
                                    .focused($focusedField, equals: .serverURL)
                                    .modifier(GlassInputModifier(theme: theme, isFocused: focusedField == .serverURL))
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text("API Key")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(theme.secondaryText(for: scheme))
                                SecureField("粘贴 API Key", text: $apiKey)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 13))
                                    .foregroundStyle(theme.primaryText(for: scheme))
                                    .focused($focusedField, equals: .apiKey)
                                    .modifier(GlassInputModifier(theme: theme, isFocused: focusedField == .apiKey))
                                Text("密钥保存在 macOS 钥匙串中")
                                    .font(.system(size: 11))
                                    .foregroundStyle(theme.secondaryText(for: scheme))
                            }
                        }
                    }

                    appearanceSection
                    updateSection

                    glassSection {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("启用当前 API Key 可用性监控", isOn: $availabilityMonitor.enabled)
                                .font(.system(size: 13, weight: .medium))
                                .toggleStyle(GlassCheckboxStyle(theme: theme))
                                .onChange(of: availabilityMonitor.enabled) { _ in
                                    availabilityMonitor.configurationChanged()
                                }

                            HStack(spacing: 8) {
                                TextField("监控模型，例如 gpt-4o-mini", text: $availabilityMonitor.modelName)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 13))
                                    .foregroundStyle(theme.primaryText(for: scheme))
                                    .focused($focusedField, equals: .model)
                                    .modifier(GlassInputModifier(theme: theme, isFocused: focusedField == .model))
                                    .disabled(!availabilityMonitor.enabled)
                                    .onSubmit { availabilityMonitor.configurationChanged(resetHistory: true) }

                                HStack(spacing: 4) {
                                    Text("\(availabilityMonitor.intervalMinutes) 分钟")
                                        .font(.system(size: 12, weight: .medium))
                                        .monospacedDigit()
                                        .foregroundStyle(theme.primaryText(for: scheme).opacity(availabilityMonitor.enabled ? 1 : 0.45))
                                    Stepper(
                                        "",
                                        value: $availabilityMonitor.intervalMinutes,
                                        in: 1...1440
                                    )
                                    .labelsHidden()
                                    .controlSize(.small)
                                }
                                .padding(.horizontal, 10)
                                .frame(height: 36)
                                .modifier(GlassControlSurface(theme: theme))
                                .disabled(!availabilityMonitor.enabled)
                            }
                            .onChange(of: availabilityMonitor.intervalMinutes) { _ in
                                availabilityMonitor.configurationChanged()
                            }

                            HStack(spacing: 10) {
                                Text("图表显示最近检测次数")
                                    .font(.system(size: 12))
                                    .foregroundStyle(theme.secondaryText(for: scheme))
                                Spacer(minLength: 4)
                                Menu {
                                    ForEach(Array(stride(from: 60, through: 120, by: 10)), id: \.self) { count in
                                        Button("最近 \(count) 次") {
                                            availabilityMonitor.displayCount = count
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Text("最近 \(availabilityMonitor.displayCount) 次")
                                            .font(.system(size: 12, weight: .medium))
                                            .monospacedDigit()
                                        Image(systemName: "chevron.down")
                                            .font(.system(size: 10, weight: .semibold))
                                    }
                                    .foregroundStyle(theme.primaryText(for: scheme).opacity(availabilityMonitor.enabled ? 1 : 0.45))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(theme.secondarySurface(for: scheme), in: Capsule())
                                    .overlay(Capsule().strokeBorder(theme.separator(for: scheme), lineWidth: 1))
                                }
                                .menuStyle(.borderlessButton)
                                .menuIndicator(.hidden)
                                .fixedSize()
                                .disabled(!availabilityMonitor.enabled)
                            }

                            Text("每次发送 1 Token 测试请求，最多保存最近 120 次结果。")
                                .font(.system(size: 11))
                                .foregroundStyle(theme.secondaryText(for: scheme))

                            HStack(spacing: 10) {
                                Button("立即检测") {
                                    Task { await availabilityMonitor.checkNow() }
                                }
                                .modifier(AdaptiveGlassButton(theme: theme, reduceMotion: reduceMotion))
                                .disabled(!availabilityMonitor.enabled || availabilityMonitor.modelName.isEmpty || availabilityMonitor.isChecking)

                                if availabilityMonitor.isChecking {
                                    ProgressView().controlSize(.small)
                                } else if let last = availabilityMonitor.samples.last {
                                    Text(last.succeeded ? "最近检测可用" : "最近检测不可用")
                                        .font(.system(size: 12))
                                        .foregroundStyle(last.succeeded ? theme.success(for: scheme) : theme.failure(for: scheme))
                                }
                            }
                        }
                    }

                    glassSection {
                        Toggle("登录时自动启动", isOn: $launchAtLogin)
                            .font(.system(size: 13, weight: .medium))
                            .toggleStyle(GlassCheckboxStyle(theme: theme))
                            .onChange(of: launchAtLogin) { enabled in
                                do {
                                    try LoginItemManager.setEnabled(enabled)
                                } catch {
                                    launchAtLogin = LoginItemManager.isEnabled
                                    statusMessage = error.localizedDescription
                                }
                            }
                    }

                    if let statusMessage {
                        Text(statusMessage)
                            .font(.system(size: 12))
                            .foregroundStyle(theme.secondaryText(for: scheme))
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            .frame(maxHeight: .infinity)

            Rectangle()
                .fill(theme.separator(for: scheme))
                .frame(height: 1)

            AdaptiveGlassContainer(spacing: 10) {
                HStack {
                    Button("测试连接") {
                        statusMessage = "正在连接…"
                        Task {
                            do {
                                _ = try await UsageClient().fetch(baseURL: serverURL, apiKey: apiKey)
                                statusMessage = "连接正常"
                            } catch { statusMessage = error.localizedDescription }
                        }
                    }
                    .modifier(AdaptiveGlassButton(theme: theme, reduceMotion: reduceMotion))
                    .disabled(!isFormValid)

                    Spacer()

                    Button("保存设置") {
                        do {
                            try model.saveSettings(serverURL: serverURL, apiKey: apiKey)
                            statusMessage = "设置已保存"
                            onClose?()
                        } catch { statusMessage = error.localizedDescription }
                    }
                    .buttonStyle(AccentCTAButtonStyle(theme: theme, reduceMotion: reduceMotion))
                    .disabled(!isFormValid)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(theme.surface(for: scheme).opacity(0.45))
            }
        }
        .frame(width: width, height: height)
        .background {
            GlassBackdrop(theme: theme)
        }
        .preferredColorScheme(theme.appearance.colorScheme)
    }

    private var appearanceSection: some View {
        glassSection {
            VStack(alignment: .leading, spacing: 10) {
                Text("外观")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(theme.primaryText(for: scheme))

                Picker("主题", selection: $theme.appearance) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.symbol).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                Text("强调色")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.secondaryText(for: scheme))

                HStack(spacing: 6) {
                    ForEach(ColorPreset.allCases) { preset in
                        let selected = theme.preset == preset
                        let swatch = theme.accent(for: scheme, preset: preset)
                        Button {
                            theme.preset = preset
                        } label: {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(swatch)
                                    .frame(width: 12, height: 12)
                                    .overlay {
                                        if selected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 7, weight: .bold))
                                                .foregroundStyle(theme.ctaForeground(for: scheme))
                                        }
                                    }
                                Text(preset.title)
                                    .font(.system(size: 12, weight: selected ? .semibold : .medium))
                            }
                            .foregroundStyle(theme.primaryText(for: scheme))
                            .frame(maxWidth: .infinity, minHeight: 28)
                            .background(selected ? swatch.opacity(0.12) : theme.secondarySurface(for: scheme), in: Capsule())
                            .overlay {
                                Capsule().strokeBorder(selected ? swatch.opacity(0.60) : theme.separator(for: scheme))
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }

                HStack {
                    Text("液态玻璃强度")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.secondaryText(for: scheme))
                    Spacer()
                    Text("\(Int(theme.glassIntensity.rounded()))%")
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryText(for: scheme))
                        .contentTransition(.numericText())
                }

                Slider(value: $theme.glassIntensity, in: 0...100, step: 1)
                    .tint(theme.accent(for: scheme))
                    .accessibilityLabel("液态玻璃强度")
                    .accessibilityValue("\(Int(theme.glassIntensity.rounded()))%")

                HStack {
                    Text("弱").frame(maxWidth: .infinity, alignment: .leading)
                    Text("实时影响面板和控件")
                        .frame(maxWidth: .infinity)
                    Text("强").frame(maxWidth: .infinity, alignment: .trailing)
                }
                .font(.system(size: 11))
                .foregroundStyle(theme.secondaryText(for: scheme))
            }
        }
    }

    private var updateSection: some View {
        glassSection {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("软件更新")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.primaryText(for: scheme))
                        Text("当前版本 v\(GitHubUpdateChecker.currentVersion)")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.secondaryText(for: scheme))
                    }
                    Spacer()
                    Button("检查更新") {
                        Task { await updateChecker.checkForUpdates() }
                    }
                    .modifier(AdaptiveGlassButton(theme: theme, reduceMotion: reduceMotion))
                    .disabled(isCheckingForUpdates)
                }

                updateStatus

                if case let .updateAvailable(release) = updateChecker.state {
                    Button("查看 GitHub Release · \(release.tagName)") {
                        NSWorkspace.shared.open(release.htmlURL)
                    }
                    .modifier(AdaptiveGlassButton(theme: theme, reduceMotion: reduceMotion))
                }
            }
        }
    }

    private var isCheckingForUpdates: Bool {
        if case .checking = updateChecker.state { return true }
        return false
    }

    @ViewBuilder
    private var updateStatus: some View {
        switch updateChecker.state {
        case .idle:
            EmptyView()
        case .checking:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("正在检查 GitHub Release…")
            }
            .font(.system(size: 12))
            .foregroundStyle(theme.secondaryText(for: scheme))
        case let .current(version):
            Label("已是最新版本（\(version)）", systemImage: "checkmark.circle")
                .font(.system(size: 12))
                .foregroundStyle(theme.secondaryText(for: scheme))
        case let .aheadOfLatest(currentVersion, latestVersion):
            Text("当前 v\(currentVersion) · GitHub 最新正式版 \(latestVersion)")
                .font(.system(size: 12))
                .foregroundStyle(theme.secondaryText(for: scheme))
        case let .updateAvailable(release):
            Label("发现新版本 \(release.tagName)", systemImage: "arrow.down.circle")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.primaryText(for: scheme))
        case let .failed(message):
            Text("检查更新失败：\(message)")
                .font(.system(size: 12))
                .foregroundStyle(theme.failure(for: scheme))
                .textSelection(.enabled)
        }
    }

    private func glassSection<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        GlassPanel(theme: theme, reduceMotion: reduceMotion) {
            content()
        }
    }
}

private struct GlassBackdrop: View {
    @ObservedObject var theme: ThemeStore
    @Environment(\.colorScheme) private var scheme

    private var ambientLight: Color {
        scheme == .dark
            ? Color(red: 0.20, green: 0.318, blue: 0.478)
            : Color(red: 0.56, green: 0.69, blue: 0.84)
    }

    var body: some View {
        let isDark = scheme == .dark
        let accent = theme.accent(for: scheme)
        GeometryReader { geometry in
            ZStack {
                LinearGradient(
                    colors: [isDark ? theme.nightDeep : .white, theme.surface(for: scheme)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                RadialGradient(
                    colors: [
                        ambientLight.opacity(isDark ? 0.55 : 0.40),
                        ambientLight.opacity(0.18),
                        .clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: geometry.size.width * 0.65
                )
                .frame(width: geometry.size.width * 1.4, height: geometry.size.height * 0.9)
                .blur(radius: 44)
                .position(x: geometry.size.width * 0.16, y: geometry.size.height * 0.12)

                RadialGradient(
                    colors: [
                        accent.opacity(isDark ? 0.24 : 0.13),
                        accent.opacity(isDark ? 0.07 : 0.045),
                        .clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: geometry.size.width * 0.58
                )
                .frame(width: geometry.size.width * 1.25, height: geometry.size.height * 0.85)
                .blur(radius: 52)
                .position(x: geometry.size.width * 0.88, y: geometry.size.height * 0.42)

                RadialGradient(
                    colors: [
                        ambientLight.opacity(isDark ? 0.32 : 0.22),
                        .clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: geometry.size.width * 0.55
                )
                .frame(width: geometry.size.width * 1.2, height: geometry.size.height * 0.7)
                .blur(radius: 48)
                .position(x: geometry.size.width * 0.25, y: geometry.size.height * 0.92)
            }
            .ignoresSafeArea()
        }
        .accessibilityHidden(true)
    }
}

private struct GlassPanel<Content: View>: View {
    @ObservedObject var theme: ThemeStore
    let reduceMotion: Bool
    let content: Content
    @State private var isHovered = false

    init(theme: ThemeStore, reduceMotion: Bool, @ViewBuilder content: () -> Content) {
        self.theme = theme
        self.reduceMotion = reduceMotion
        self.content = content()
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
    }

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(GlassPanelSurface(theme: theme, shape: shape, hovered: isHovered))
            .offset(y: isHovered && !reduceMotion ? -2 : 0)
            .onHover { isHovered = $0 }
            .animation(
                reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.5),
                value: isHovered
            )
    }
}

private struct GlassPanelSurface: ViewModifier {
    @ObservedObject var theme: ThemeStore
    @Environment(\.colorScheme) private var scheme
    let shape: RoundedRectangle
    let hovered: Bool

    func body(content: Content) -> some View {
        let isDark = scheme == .dark
        let strength = theme.glassStrength
        let materialOpacity = 0.08 + 0.44 * strength
        let surfaceOpacity = 0.025 + 0.092 * strength
        return content
            .background {
                ZStack {
                    shape
                        .fill(.ultraThinMaterial)
                            .opacity(materialOpacity)
                        .saturation(1.8)
                    shape
                            .fill(Color.white.opacity(
                                isDark
                                    ? min(surfaceOpacity + (hovered ? 0.04 * strength : 0), 0.20)
                                    : min(0.30 + surfaceOpacity + (hovered ? 0.12 * strength : 0), 0.75)
                            ))
                }
            }
            // 三层光学描边与内高光/内暗缘（贴合 20px 连续圆角曲线）
            .overlay {
                shape
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                    .init(color: .white.opacity(isDark ? 0.06 + (hovered ? 0.10 : 0) * strength + 0.18 * strength : 0.78 + 0.12 * strength), location: 0.0),
                                    .init(color: .white.opacity(isDark ? 0.04 + 0.16 * strength : 0.38 + 0.14 * strength), location: 0.35),
                                .init(color: isDark ? .white.opacity(0.08) : .black.opacity(0.10), location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
            // 顶边 inset 0 1px 0 白色高光 + 底边 inset 0 -1px 0 深色暗缘
            .overlay {
                ZStack {
                    shape
                            .stroke(Color.white.opacity((0.06 + 0.24 * strength) * (hovered ? 1.15 : 1)), lineWidth: 1)
                        .offset(y: 1)
                    shape
                        .stroke(Color.black.opacity(isDark ? 0.45 : 0.10), lineWidth: 1)
                        .offset(y: -1)
                }
                .clipShape(shape)
                .allowsHitTesting(false)
            }
            // 外层深阴影
            .shadow(
                color: Color(red: 0.012, green: 0.027, blue: 0.071)
                        .opacity(isDark ? 0.16 + 0.40 * strength : 0.04 + 0.12 * strength),
                radius: hovered ? 22 : 16,
                x: 0,
                y: hovered ? 12 : 8
            )
    }
}

private struct AdaptiveGlassContainer<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    init(spacing: CGFloat, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    @ViewBuilder
    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

private struct AdaptiveGlassButton: ViewModifier {
    @ObservedObject var theme: ThemeStore
    let reduceMotion: Bool
    @Environment(\.colorScheme) private var scheme

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .tint(theme.primaryText(for: scheme).opacity(0.04 + theme.glassStrength * 0.22))
        } else {
            content.buttonStyle(GlassGhostButtonStyle(theme: theme, reduceMotion: reduceMotion))
        }
    }
}

private struct PeriodSelectionGlass: ViewModifier {
    let accent: Color
    let intensity: Double
    let namespace: Namespace.ID

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .glassEffect(.regular.tint(accent.opacity(0.04 + intensity * 0.24)), in: Capsule())
                .glassEffectID("selectedPeriod", in: namespace)
        } else {
            Capsule()
                .fill(accent.opacity(0.025 + intensity * 0.17))
                .overlay(Capsule().strokeBorder(accent.opacity(0.04 + intensity * 0.24), lineWidth: 1))
        }
    }
}

private struct GlassControlSurface: ViewModifier {
    @ObservedObject var theme: ThemeStore
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let strength = theme.glassStrength
        content
            .background(
                theme.secondarySurface(for: scheme).opacity(0.25 + strength * 0.75),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(theme.separator(for: scheme).opacity(0.35 + strength * 0.65), lineWidth: 1)
            )
    }
}

private struct AccentCTAButtonStyle: ButtonStyle {
    @ObservedObject var theme: ThemeStore
    let reduceMotion: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let accent = theme.accent(for: scheme)
        return configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(theme.ctaForeground(for: scheme))
            .padding(.horizontal, 20)
            .frame(height: 36)
            .background(
                Capsule()
                    .fill(accent.opacity(isHovered ? 0.92 : 1.0))
            )
            .shadow(
                color: accent.opacity(isHovered && isEnabled ? 0.28 : 0),
                radius: 16,
                x: 0,
                y: 6
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1.0)
            .offset(y: isHovered && isEnabled && !reduceMotion ? -1 : 0)
            .opacity(isEnabled ? 1.0 : 0.45)
            .contentShape(Capsule())
            .onHover { isHovered = $0 }
            .animation(
                reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.5),
                value: isHovered
            )
    }
}

private struct GlassGhostButtonStyle: ButtonStyle {
    @ObservedObject var theme: ThemeStore
    let reduceMotion: Bool
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let strength = theme.glassStrength
        configuration.label
            .foregroundStyle(theme.primaryText(for: scheme).opacity(isEnabled ? (configuration.isPressed ? 0.65 : 1) : 0.42))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                configuration.isPressed
                    ? theme.separator(for: scheme).opacity(0.25 + strength * 0.75)
                    : theme.secondarySurface(for: scheme).opacity(0.2 + strength * 0.8),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(theme.separator(for: scheme).opacity(0.3 + strength * 0.7), lineWidth: 1))
            .animation(
                reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.5),
                value: configuration.isPressed
            )
            .modifier(GlassHoverEffect(reduceMotion: reduceMotion, scale: 1.02))
    }
}

private struct GlassHoverEffect: ViewModifier {
    let reduceMotion: Bool
    let scale: CGFloat
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isHovered && !reduceMotion ? scale : 1)
            .onHover { isHovered = $0 }
            .animation(
                reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.5),
                value: isHovered
            )
    }
}

private struct GlassCheckboxStyle: ToggleStyle {
    @ObservedObject var theme: ThemeStore
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let accent = theme.accent(for: scheme)
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(configuration.isOn ? accent : theme.secondarySurface(for: scheme))
                    .frame(width: 17, height: 17)
                    .overlay {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(theme.separator(for: scheme), lineWidth: 1)
                    }
                    .overlay {
                        if configuration.isOn {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(theme.ctaForeground(for: scheme))
                        }
                    }
                configuration.label.foregroundStyle(theme.primaryText(for: scheme))
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? "已勾选" : "未勾选")
    }
}

private struct GlassInputModifier: ViewModifier {
    @ObservedObject var theme: ThemeStore
    @Environment(\.colorScheme) private var scheme
    let isFocused: Bool

    func body(content: Content) -> some View {
        let strength = theme.glassStrength
        content
            .padding(.horizontal, 12)
            .frame(height: 36)
            .tint(theme.accent(for: scheme))
            .background(
                theme.secondarySurface(for: scheme).opacity(0.18 + strength * 0.82),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        isFocused ? theme.accent(for: scheme).opacity(0.75) : theme.separator(for: scheme).opacity(0.3 + strength * 0.7),
                        lineWidth: 1
                    )
            }
            .overlay {
                if isFocused {
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(theme.accent(for: scheme).opacity(0.14), lineWidth: 3)
                        .padding(-3)
                        .allowsHitTesting(false)
                }
            }
    }
}

private enum SettingsField: Hashable {
    case serverURL
    case apiKey
    case model
}
