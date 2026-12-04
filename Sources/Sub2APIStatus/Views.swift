import SwiftUI

struct DashboardView: View {
    @ObservedObject var model: UsageModel
    @ObservedObject var availabilityMonitor: AvailabilityMonitor
    @EnvironmentObject private var theme: ThemeStore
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
                    height: 470,
                    onClose: { showingSettings = false }
                )
            } else {
                dashboard
            }
        }
        .frame(width: 410, height: 470, alignment: .top)
        .background(theme.surface(for: theme.colorScheme))
        .preferredColorScheme(theme.colorScheme)
    }

    private var dashboard: some View {
        let snapshot = model.snapshot
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("S2")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(theme.surface(for: theme.colorScheme))
                    .frame(width: 42, height: 42)
                    .background(.white, in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Sub2API").font(.system(size: 17, weight: .semibold))
                    Text(model.baseURL.isEmpty ? "未配置服务器" : hostName)
                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button(action: theme.cycleAppearance) {
                    HStack(spacing: 4) {
                        Image(systemName: theme.appearance.symbol)
                        Text(theme.appearance.title)
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(theme.preset.color)
                    .padding(.horizontal, 8)
                    .frame(height: 30)
                    .background(theme.secondarySurface(for: theme.colorScheme), in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .help("切换白天、黑夜和跟随系统")
                Button { showingSettings = true } label: {
                    Image(systemName: "gearshape").font(.system(size: 17)).frame(width: 32, height: 32)
                }
                .buttonStyle(.plain).help("设置")
            }
            .padding(.horizontal, 20)
            .frame(height: 76)

            Rectangle().fill(theme.separator(for: theme.colorScheme)).frame(height: 1)

            VStack(alignment: .leading, spacing: 0) {
                Text(snapshot.balance != nil ? "账户余额" : "剩余额度")
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline) {
                    Text(snapshot.formattedAmount ?? "--")
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .contentTransition(.numericText(countsDown: false))
                    Spacer()
                    Text("可用余额").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .padding(.top, 2)

                HStack {
                    Text("用量统计").font(.system(size: 14, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                    periodPicker
                }
                .padding(.top, 16)

                if let limit = snapshot.dailyLimit, limit > 0, let used = snapshot.used {
                    quotaProgress(used: used, limit: limit).padding(.top, 13)
                }

                HStack(spacing: 0) {
                    metricTile(
                        "请求数",
                        value: integer(selectedDailyValue(\.requests, fallback: snapshot.today.requests)),
                        detail: nil,
                        symbol: "doc.text"
                    )
                    Rectangle().fill(theme.separator(for: theme.colorScheme)).frame(width: 1)
                    metricTile(
                        "Token 用量",
                        value: compact(selectedDailyValue(\.tokens, fallback: snapshot.today.tokens)),
                        detail: tokenBreakdown,
                        symbol: "cube"
                    )
                }
                .frame(height: 78)
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(theme.separator(for: theme.colorScheme), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .padding(.top, 18)

                HStack(spacing: 14) {
                    cacheRing
                    VStack(alignment: .leading, spacing: 5) {
                        Text("缓存命中率").font(.system(size: 14, weight: .semibold))
                        Text("基于缓存读取 Token / 输入 Token")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(compact(selectedDailyValue(\.cacheReadTokens, fallback: snapshot.today.cacheReadTokens)) + " tokens")
                            .font(.system(size: 13, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                        Text("缓存读取").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 16)

                availabilityHistory
                    .padding(.top, 12)
                    .padding(.bottom, 4)

            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            if let error = model.errorMessage {
                Text(error).font(.system(size: 10)).foregroundStyle(.orange).lineLimit(2)
                    .padding(.horizontal, 20).padding(.bottom, 8)
            }
            Rectangle().fill(theme.separator(for: theme.colorScheme)).frame(height: 1)
            HStack {
                Circle().fill(model.errorMessage == nil ? theme.preset.color : Color.orange).frame(width: 7, height: 7)
                Text(snapshot.fetchedAt == nil ? "已连接" : "已连接 · 更新于 \(snapshot.fetchedAt?.formatted(date: .omitted, time: .standard) ?? "")")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                Button { Task { await model.refresh() } } label: {
                    Label("刷新", systemImage: "arrow.clockwise").font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .frame(height: 44)
        }
        .background(theme.surface(for: theme.colorScheme))
    }

    private var hostName: String {
        URL(string: model.baseURL.contains("://") ? model.baseURL : "https://\(model.baseURL)")?.host ?? model.baseURL
    }

    private var periodPicker: some View {
        HStack(spacing: 2) {
            ForEach(UsagePeriod.allCases) { period in
                Button { model.selectPeriod(period) } label: {
                    Text(period.rawValue)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(model.selectedPeriod == period ? Color.primary : Color.secondary)
                        .frame(width: 50, height: 28)
                        .background {
                            if model.selectedPeriod == period {
                                RoundedRectangle(cornerRadius: 6).fill(theme.preset.color.opacity(0.22))
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(theme.secondarySurface(for: theme.colorScheme), in: RoundedRectangle(cornerRadius: 8))
    }

    private func quotaProgress(used: Decimal, limit: Decimal) -> some View {
        let ratio = min(max(NSDecimalNumber(decimal: used / limit).doubleValue, 0), 1)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(money(used)).font(.system(size: 13, weight: .semibold))
                Text("/ " + money(limit) + " 限额").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.separator(for: theme.colorScheme))
                    Capsule().fill(theme.preset.color).frame(width: geometry.size.width * ratio)
                }
            }
            .frame(height: 6)
            HStack {
                Text("已使用 \((ratio * 100).formatted(.number.precision(.fractionLength(0))))%")
                Spacer()
                Text("剩余 " + money(limit - used))
            }
            .font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }

    private func metricTile(_ title: String, value: String, detail: String?, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(title, systemImage: symbol).font(.system(size: 11)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 19, weight: .semibold, design: .rounded)).monospacedDigit()
            if let detail {
                Text(detail).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 13)
        .background(theme.secondarySurface(for: theme.colorScheme))
    }

    private var cacheRing: some View {
        ZStack {
            Circle().stroke(theme.separator(for: theme.colorScheme), lineWidth: 5)
            Circle().trim(from: 0, to: cacheHitRate ?? 0)
                .stroke(theme.preset.color, style: StrokeStyle(lineWidth: 5, lineCap: .butt))
                .rotationEffect(.degrees(-90))
            Text(cacheHitRate.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "--")
                .font(.system(size: 10, weight: .semibold, design: .rounded)).monospacedDigit()
        }
        .frame(width: 44, height: 44)
    }

    private var tokenBreakdown: String {
        "输入 \(compact(selectedDailyValue(\.inputTokens, fallback: nil))) · 输出 \(compact(selectedDailyValue(\.outputTokens, fallback: nil)))"
    }

    private var availabilityHistory: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: "waveform.path")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(theme.preset.color)
                Text("模型可用性")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(availabilityMonitor.enabled
                     ? availabilityMonitor.modelName.isEmpty ? "未配置模型" : availabilityMonitor.modelName
                     : "监控未启用")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            GeometryReader { geometry in
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach(availabilityMonitor.samples.suffix(availabilityMonitor.displayCount)) { sample in
                                Capsule()
                                    .fill(sample.succeeded ? theme.preset.color : Color.red)
                                    .frame(width: 4, height: 18)
                                    .accessibilityLabel(
                                        "\(sample.succeeded ? "可用" : "不可用")，\(sample.checkedAt.formatted(date: .abbreviated, time: .shortened))"
                                    )
                                    .id(sample.id)
                            }
                        }
                        .frame(minWidth: geometry.size.width, alignment: .trailing)
                    }
                    .scrollIndicators(.hidden)
                    .onAppear {
                        if let latest = availabilityMonitor.samples.last {
                            proxy.scrollTo(latest.id, anchor: .trailing)
                        }
                    }
                    .onChange(of: availabilityMonitor.samples.count) { _ in
                        if let latest = availabilityMonitor.samples.last {
                            proxy.scrollTo(latest.id, anchor: .trailing)
                        }
                    }
                }
            }
            .frame(height: 18)
            HStack {
                Text("过去").frame(maxWidth: .infinity, alignment: .leading)
                Text(availabilityMonitor.isChecking ? "检测中" : (availabilityMonitor.enabled ? "现在" : "在设置中启用监控"))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 9))
            .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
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
    var height: CGFloat = 560
    @EnvironmentObject private var theme: ThemeStore
    var onClose: (() -> Void)? = nil
    @State private var apiKey: String
    @State private var serverURL: String
    @State private var statusMessage: String?
    @State private var launchAtLogin: Bool

    init(
        model: UsageModel,
        availabilityMonitor: AvailabilityMonitor,
        height: CGFloat = 560,
        onClose: (() -> Void)? = nil
    ) {
        self.model = model
        self.availabilityMonitor = availabilityMonitor
        self.height = height
        self.onClose = onClose
        _apiKey = SwiftUI.State<String>(wrappedValue: KeychainStore.read() ?? "")
        _serverURL = SwiftUI.State<String>(wrappedValue: model.baseURL)
        _statusMessage = SwiftUI.State<String?>(wrappedValue: nil)
        _launchAtLogin = SwiftUI.State<Bool>(wrappedValue: LoginItemManager.isEnabled)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                if let onClose {
                    Button(action: onClose) { Image(systemName: "chevron.left") }.buttonStyle(.plain)
                }
                Text("连接设置").font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sub2API 地址").font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                        TextField("https://api.example.com", text: $serverURL)
                            .textFieldStyle(.roundedBorder).font(.system(size: 11))
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("API Key").font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                        SecureField("粘贴 API Key", text: $apiKey)
                            .textFieldStyle(.roundedBorder).font(.system(size: 11))
                        Text("密钥保存在 macOS 钥匙串中").font(.system(size: 9)).foregroundStyle(.tertiary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("外观").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                        Picker("主题", selection: $theme.appearance) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        HStack(spacing: 12) {
                            ForEach(ColorPreset.allCases) { preset in
                                Button {
                                    theme.preset = preset
                                } label: {
                                    HStack(spacing: 5) {
                                        Circle().fill(preset.color).frame(width: 11, height: 11)
                                        Text(preset.title).font(.system(size: 10))
                                        if theme.preset == preset {
                                            Image(systemName: "checkmark").font(.system(size: 9, weight: .semibold))
                                        }
                                    }
                                    .foregroundStyle(theme.preset == preset ? Color.primary : Color.secondary)
                                    .padding(.vertical, 5)
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(theme.preset == preset ? .isSelected : [])
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("启用当前 API Key 可用性监控", isOn: $availabilityMonitor.enabled)
                            .font(.system(size: 11))
                            .onChange(of: availabilityMonitor.enabled) { _ in
                                availabilityMonitor.configurationChanged()
                            }
                        HStack(spacing: 10) {
                            TextField("监控模型，例如 gpt-4o-mini", text: $availabilityMonitor.modelName)
                                .textFieldStyle(.roundedBorder)
                                .disabled(!availabilityMonitor.enabled)
                                .onSubmit { availabilityMonitor.configurationChanged(resetHistory: true) }
                            Stepper(
                                "\(availabilityMonitor.intervalMinutes) 分钟",
                                value: $availabilityMonitor.intervalMinutes,
                                in: 1...1440
                            )
                            .frame(width: 110)
                            .disabled(!availabilityMonitor.enabled)
                        }
                        .onChange(of: availabilityMonitor.intervalMinutes) { _ in
                            availabilityMonitor.configurationChanged()
                        }
                        HStack(spacing: 10) {
                            Text("图表显示最近检测次数")
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                            Stepper("最近 \(availabilityMonitor.displayCount) 次", value: $availabilityMonitor.displayCount, in: 60...120, step: 10)
                                .frame(width: 105)
                                .disabled(!availabilityMonitor.enabled)
                        }
                        Text("每次发送 1 Token 测试请求，最多保存最近 120 次结果。")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 12) {
                            Button("立即检测") {
                                Task { await availabilityMonitor.checkNow() }
                            }
                            .disabled(!availabilityMonitor.enabled || availabilityMonitor.modelName.isEmpty || availabilityMonitor.isChecking)
                            if availabilityMonitor.isChecking {
                                ProgressView().controlSize(.small)
                            } else if let last = availabilityMonitor.samples.last {
                                Text(last.succeeded ? "最近检测可用" : "最近检测不可用")
                                    .font(.system(size: 9))
                                    .foregroundStyle(last.succeeded ? theme.preset.color : .red)
                            }
                        }
                    }

                    Toggle("登录时自动启动", isOn: $launchAtLogin)
                        .font(.system(size: 11))
                        .onChange(of: launchAtLogin) { enabled in
                            do {
                                try LoginItemManager.setEnabled(enabled)
                            } catch {
                                launchAtLogin = LoginItemManager.isEnabled
                                statusMessage = error.localizedDescription
                            }
                        }

                    if let statusMessage {
                        Text(statusMessage).font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                .padding(.bottom, 12)
            }

            Rectangle().fill(theme.separator(for: theme.colorScheme)).frame(height: 1)
                .padding(.top, 8)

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
                .buttonStyle(.plain)
                .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
                Button("保存设置") {
                    do {
                        try model.saveSettings(serverURL: serverURL, apiKey: apiKey)
                        statusMessage = "设置已保存"
                        onClose?()
                    } catch { statusMessage = error.localizedDescription }
                }
                .buttonStyle(.borderedProminent).tint(.primary)
                .disabled(apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 10)
        }
        .padding(.horizontal, 17)
        .padding(.top, 17)
        .padding(.bottom, 12)
        .frame(width: 390, height: height)
        .background(theme.surface(for: theme.colorScheme))
        .preferredColorScheme(theme.colorScheme)
    }
}
