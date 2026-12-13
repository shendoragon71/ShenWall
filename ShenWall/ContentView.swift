import SwiftUI
import UniformTypeIdentifiers
import UIKit

private enum ShenWallAccent: String, CaseIterable, Identifiable {
    case ruby
    case ember
    case rose

    var id: String { rawValue }
    var titleKey: LocalizedStringKey {
        switch self {
        case .ruby: "accent_ruby"
        case .ember: "accent_ember"
        case .rose: "accent_rose"
        }
    }
    var color: Color {
        switch self {
        case .ruby: Color(red: 0.83, green: 0.12, blue: 0.22)
        case .ember: Color(red: 0.95, green: 0.28, blue: 0.16)
        case .rose: Color(red: 0.72, green: 0.16, blue: 0.35)
        }
    }
    var glow: Color {
        switch self {
        case .ruby: Color(red: 1.0, green: 0.25, blue: 0.31)
        case .ember: Color(red: 1.0, green: 0.45, blue: 0.22)
        case .rose: Color(red: 1.0, green: 0.32, blue: 0.53)
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var library: WallpaperLibrary
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("accentPalette") private var accentName = ShenWallAccent.ruby.rawValue
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("confirmDelete") private var confirmDelete = true
    @AppStorage("saveLogs") private var saveLogs = true

    @State private var showImporter = false
    @State private var selectedTab = 0
    @State private var fileToDelete: WallpaperFile?

    private var accent: ShenWallAccent { ShenWallAccent(rawValue: accentName) ?? .ruby }
    private var foreground: Color { colorScheme == .dark ? .white : Color(red: 0.12, green: 0.08, blue: 0.10) }

    var body: some View {
        ZStack {
            RedBackdrop(accent: accent.color, glow: accent.glow)

            VStack(spacing: 0) {
                brandHeader
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 6)

                TabView(selection: $selectedTab) {
                    homeScreen
                        .tabItem { Label("tab_home", systemImage: "sparkles") }
                        .tag(0)
                    libraryScreen
                        .tabItem { Label("tab_library", systemImage: "square.stack.3d.up") }
                        .tag(1)
                    diagnosticsScreen
                        .tabItem { Label("tab_tools", systemImage: "waveform.path.ecg") }
                        .tag(2)
                    logsScreen
                        .tabItem { Label("tab_logs", systemImage: "doc.text") }
                        .tag(3)
                    settingsScreen
                        .tabItem { Label("tab_settings", systemImage: "slider.horizontal.3") }
                        .tag(4)
                }
                .tint(accent.color)
            }
        }
        .foregroundStyle(foreground)
        .tint(accent.color)
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [UTType(filenameExtension: "tendies") ?? .zip, .zip],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    feedback()
                    library.add(url: url)
                }
            case .failure(let error):
                library.statusMessage = error.localizedDescription
                library.appendLog(String(format: String(localized: "log_picker_error"), error.localizedDescription))
            }
        }
        .confirmationDialog(
            "confirm_delete_title",
            isPresented: Binding(
                get: { fileToDelete != nil },
                set: { if !$0 { fileToDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("delete_button", role: .destructive) {
                if let fileToDelete { library.remove(fileToDelete) }
                fileToDelete = nil
                feedback()
            }
            Button("cancel_button", role: .cancel) { fileToDelete = nil }
        } message: {
            Text("confirm_delete_message")
        }
        .onChange(of: saveLogs) { _, enabled in library.setSaveLogs(enabled) }
    }

    private var brandHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(LinearGradient(colors: [accent.glow, accent.color], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "flame.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 43, height: 43)
            .shadow(color: accent.glow.opacity(0.38), radius: 12, y: 5)

            VStack(alignment: .leading, spacing: 2) {
                Text("ShenWall")
                    .font(.system(size: 23, weight: .black, design: .rounded))
                Text("brand_tagline")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.8)
                    .foregroundStyle(accent.glow)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(library.isBusy ? .orange : .green).frame(width: 7, height: 7)
                Group {
                    if library.isBusy { Text("status_working_short") }
                    else { Text("status_ready_short") }
                }
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(0.4)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .modifier(AdaptiveGlassSurface(accent: accent.color, cornerRadius: 30))
        .shadow(color: accent.color.opacity(colorScheme == .dark ? 0.14 : 0.08), radius: 18, y: 7)
    }

    private var homeScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                pageHeading("home_title", subtitle: "home_subtitle")

                GlassPanel(accent: accent.color) {
                    HStack(alignment: .top, spacing: 13) {
                        Image(systemName: library.isBusy ? "arrow.triangle.2.circlepath" : "checkmark.shield.fill")
                            .font(.system(size: 23, weight: .semibold))
                            .foregroundStyle(library.isBusy ? .orange : accent.glow)
                            .frame(width: 42, height: 42)
                            .background(accent.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 13))
                        VStack(alignment: .leading, spacing: 5) {
                            Group {
                                if library.isBusy { Text("status_validating") }
                                else { Text("home_ready_title") }
                            }
                            .font(.headline)
                            Text(library.statusMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                }

                Button {
                    feedback()
                    showImporter = true
                } label: {
                    Label("import_button", systemImage: "plus.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(.white)
                        .modifier(AdaptivePrimaryActionSurface(accent: accent.color, glow: accent.glow))
                }
                .buttonStyle(.plain)
                .disabled(library.isBusy)
                .opacity(library.isBusy ? 0.65 : 1)

                if let report = library.latestReport {
                    GlassPanel(accent: accent.color) {
                        VStack(alignment: .leading, spacing: 9) {
                            Label("archive_checked_title", systemImage: "checkmark.seal.fill")
                                .font(.headline)
                                .foregroundStyle(accent.glow)
                            Text(String(format: String(localized: "archive_summary"), report.entryCount, ByteCountFormatter.string(fromByteCount: report.uncompressedBytes, countStyle: .file)))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Text("archive_safe_note")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                sectionHeading("recent_title", trailing: library.files.count)
                if library.files.isEmpty {
                    emptyState(title: "empty_title", message: "empty_description", symbol: "archivebox")
                } else {
                    ForEach(library.files.prefix(3)) { file in archiveRow(file) }
                    if library.files.count > 3 {
                        Button("view_library_button") { selectedTab = 1 }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(accent.glow)
                    }
                }

                installationNotice
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var libraryScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeading("library_title", subtitle: "library_subtitle")
                Button { showImporter = true } label: {
                    Label("import_button", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(accent.glow)
                }
                .disabled(library.isBusy)

                if library.files.isEmpty {
                    emptyState(title: "empty_title", message: "empty_description", symbol: "square.stack.3d.up")
                } else {
                    ForEach(library.files) { file in archiveRow(file, deletable: true) }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var diagnosticsScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                pageHeading("tools_title", subtitle: "tools_subtitle")

                GlassPanel(accent: accent.color) {
                    VStack(alignment: .leading, spacing: 13) {
                        Label("system_access_title", systemImage: "lock.shield")
                            .font(.headline)
                        HStack(spacing: 8) {
                            Circle().fill(.orange).frame(width: 8, height: 8)
                            Text("system_access_unavailable")
                                .font(.subheadline.weight(.semibold))
                        }
                        Text("system_access_explanation")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                GlassPanel(accent: accent.color) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("diagnostics_title", systemImage: "waveform.path.ecg")
                            .font(.headline)
                        diagnosticRow("diagnostics_os", value: UIDevice.current.systemVersion)
                        diagnosticRow("diagnostics_files", value: "\(library.files.count)")
                        diagnosticRow("diagnostics_version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0")
                        if let report = library.latestReport {
                            diagnosticRow("diagnostics_entries", value: "\(report.entryCount)")
                            diagnosticRow("diagnostics_archive_type", value: report.containsWallpaperDescriptors ? String(localized: "archive_type_tendies") : String(localized: "archive_type_unknown"))
                        }
                    }
                }

                installationNotice
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var logsScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    pageHeading("logs_title", subtitle: "logs_subtitle")
                    Spacer()
                    Button {
                        library.clearLogs()
                        feedback()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(accent.glow)
                            .padding(11)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .accessibilityLabel("clear_logs_button")
                }

                if library.logLines.isEmpty {
                    emptyState(title: "logs_empty_title", message: "logs_empty_message", symbol: "doc.text")
                } else {
                    GlassPanel(accent: accent.color) {
                        VStack(alignment: .leading, spacing: 9) {
                            ForEach(Array(library.logLines.enumerated()), id: \.offset) { _, line in
                                Text(line)
                                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var settingsScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                pageHeading("settings_title", subtitle: "settings_subtitle")

                GlassPanel(accent: accent.color) {
                    VStack(alignment: .leading, spacing: 13) {
                        Label("accent_title", systemImage: "paintpalette")
                            .font(.headline)
                        ForEach(ShenWallAccent.allCases) { option in
                            Button {
                                accentName = option.rawValue
                                feedback()
                            } label: {
                                HStack(spacing: 11) {
                                    Circle().fill(option.color.gradient).frame(width: 20, height: 20)
                                    Text(option.titleKey).foregroundStyle(.primary)
                                    Spacer()
                                    if option.rawValue == accentName {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(option.color)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                GlassPanel(accent: accent.color) {
                    VStack(spacing: 15) {
                        settingToggle("setting_haptics", subtitle: "setting_haptics_detail", icon: "hand.tap", isOn: $hapticsEnabled)
                        Divider().overlay(.white.opacity(0.12))
                        settingToggle("setting_confirm_delete", subtitle: "setting_confirm_delete_detail", icon: "trash", isOn: $confirmDelete)
                        Divider().overlay(.white.opacity(0.12))
                        settingToggle("setting_save_logs", subtitle: "setting_save_logs_detail", icon: "doc.text", isOn: $saveLogs)
                    }
                }

                GlassPanel(accent: accent.color) {
                    VStack(alignment: .leading, spacing: 7) {
                        Label("about_title", systemImage: "info.circle")
                            .font(.headline)
                        Text("about_description")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("ShenWall · \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0")")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(accent.glow)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var installationNotice: some View {
        GlassPanel(accent: accent.color) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "info.circle.fill")
                    .font(.title3)
                    .foregroundStyle(accent.glow)
                VStack(alignment: .leading, spacing: 5) {
                    Text("installation_unavailable_title")
                        .font(.subheadline.weight(.semibold))
                    Text("installation_unavailable_message")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func archiveRow(_ file: WallpaperFile, deletable: Bool = false) -> some View {
        GlassPanel(accent: accent.color) {
            HStack(spacing: 12) {
                Image(systemName: "archivebox.fill")
                    .font(.title3)
                    .foregroundStyle(accent.glow)
                    .frame(width: 42, height: 42)
                    .background(accent.color.opacity(0.13), in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 4) {
                    Text(file.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text("\(ByteCountFormatter.string(fromByteCount: file.byteCount, countStyle: .file)) · .\(file.url.pathExtension.lowercased())")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 3)
                if deletable {
                    Button {
                        if confirmDelete {
                            fileToDelete = file
                        } else {
                            library.remove(file)
                            feedback()
                        }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.red)
                            .padding(9)
                            .background(Color.red.opacity(0.10), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("delete_button")
                } else {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(accent.color)
                }
            }
        }
    }

    private func pageHeading(_ title: LocalizedStringKey, subtitle: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 6)
    }

    private func sectionHeading(_ key: LocalizedStringKey, trailing count: Int) -> some View {
        HStack {
            Text(key).font(.title3.bold())
            Spacer()
            Text("\(count)")
                .font(.caption.weight(.bold))
                .foregroundStyle(accent.glow)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(accent.color.opacity(0.13), in: Capsule())
        }
    }

    private func emptyState(title: LocalizedStringKey, message: LocalizedStringKey, symbol: String) -> some View {
        GlassPanel(accent: accent.color) {
            VStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(accent.glow)
                Text(title).font(.headline)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
    }

    private func diagnosticRow(_ key: LocalizedStringKey, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.caption.weight(.semibold)).multilineTextAlignment(.trailing)
        }
    }

    private func settingToggle(_ title: LocalizedStringKey, subtitle: LocalizedStringKey, icon: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 11) {
            Image(systemName: icon).foregroundStyle(accent.glow).frame(width: 23)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.medium))
                Text(subtitle).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle(title, isOn: isOn).labelsHidden().tint(accent.color)
        }
    }

    private func feedback() {
        guard hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

private struct GlassPanel<Content: View>: View {
    let accent: Color
    @ViewBuilder let content: Content

    init(accent: Color, @ViewBuilder content: () -> Content) {
        self.accent = accent
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(AdaptiveGlassSurface(accent: accent, cornerRadius: 22))
    }
}

private struct AdaptiveGlassSurface: ViewModifier {
    let accent: Color
    let cornerRadius: CGFloat

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .background(accent.opacity(0.035), in: shape)
                .glassEffect(.regular.tint(accent.opacity(0.12)), in: shape)
                .overlay {
                    shape.strokeBorder(.white.opacity(0.22), lineWidth: 0.8)
                        .allowsHitTesting(false)
                }
        } else {
            content
                .background(.regularMaterial, in: shape)
                .overlay {
                    shape.strokeBorder(accent.opacity(0.20), lineWidth: 0.8)
                        .allowsHitTesting(false)
                }
        }
        #else
        content
            .background(.regularMaterial, in: shape)
            .overlay {
                shape.strokeBorder(accent.opacity(0.20), lineWidth: 0.8)
                    .allowsHitTesting(false)
            }
        #endif
    }
}

private struct AdaptivePrimaryActionSurface: ViewModifier {
    let accent: Color
    let glow: Color
    private let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .background(accent.opacity(0.12), in: shape)
                .glassEffect(.regular.tint(accent.opacity(0.38)).interactive(), in: shape)
                .overlay {
                    shape.strokeBorder(.white.opacity(0.38), lineWidth: 0.8)
                        .allowsHitTesting(false)
                }
                .shadow(color: glow.opacity(0.25), radius: 16, y: 7)
        } else {
            content
                .background(LinearGradient(colors: [glow, accent], startPoint: .leading, endPoint: .trailing), in: shape)
                .shadow(color: accent.opacity(0.30), radius: 15, y: 7)
        }
        #else
        content
            .background(LinearGradient(colors: [glow, accent], startPoint: .leading, endPoint: .trailing), in: shape)
            .shadow(color: accent.opacity(0.30), radius: 15, y: 7)
        #endif
    }
}

private struct RedBackdrop: View {
    let accent: Color
    let glow: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color(red: 0.09, green: 0.025, blue: 0.045), Color(red: 0.035, green: 0.025, blue: 0.045), .black]
                        : [Color(red: 1.0, green: 0.94, blue: 0.95), Color(red: 1.0, green: 0.97, blue: 0.94), Color(red: 0.97, green: 0.94, blue: 0.97)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(RadialGradient(colors: [glow.opacity(colorScheme == .dark ? 0.30 : 0.20), .clear], center: .center, startRadius: 5, endRadius: proxy.size.width * 0.72))
                    .frame(width: proxy.size.width * 1.2, height: proxy.size.width * 1.2)
                    .blur(radius: 30)
                    .offset(x: proxy.size.width * 0.40, y: -proxy.size.height * 0.35)
                Circle()
                    .fill(RadialGradient(colors: [accent.opacity(colorScheme == .dark ? 0.20 : 0.12), .clear], center: .center, startRadius: 5, endRadius: proxy.size.width * 0.64))
                    .frame(width: proxy.size.width, height: proxy.size.width)
                    .blur(radius: 34)
                    .offset(x: -proxy.size.width * 0.42, y: proxy.size.height * 0.28)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
