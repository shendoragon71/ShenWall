import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var library: WallpaperLibrary
    @State private var showImporter = false
    @State private var selectedTab = 0

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.025, green: 0.035, blue: 0.09),
                                    Color(red: 0.08, green: 0.035, blue: 0.15),
                                    .black],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            TabView(selection: $selectedTab) {
                home.tag(0).tabItem { Label("tab_home", systemImage: "sparkles") }
                libraryView.tag(1).tabItem { Label("tab_library", systemImage: "square.stack.3d.up") }
                settings.tag(2).tabItem { Label("tab_settings", systemImage: "slider.horizontal.3") }
            }
            .tint(Color.cyan)
        }
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [UTType(filenameExtension: "tendies") ?? .data],
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): urls.forEach { library.add(url: $0) }
            case .failure(let error): library.statusMessage = error.localizedDescription
            }
        }
    }

    private var home: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("home_eyebrow").font(.caption.weight(.bold)).tracking(2).foregroundStyle(.cyan)
                        Text("home_title").font(.system(size: 34, weight: .bold, design: .rounded))
                        Text("home_subtitle").foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(22).frame(maxWidth: .infinity, alignment: .leading)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
                    .overlay(RoundedRectangle(cornerRadius: 28).stroke(.cyan.opacity(0.35), lineWidth: 1))
                    Button { showImporter = true } label: {
                        Label("import_button", systemImage: "plus.circle.fill")
                            .font(.headline).frame(maxWidth: .infinity).padding()
                            .background(LinearGradient(colors: [.cyan, .purple], startPoint: .leading, endPoint: .trailing),
                                        in: RoundedRectangle(cornerRadius: 18))
                    }.buttonStyle(.plain)
                    if !library.statusMessage.isEmpty {
                        Text(library.statusMessage).font(.footnote).foregroundStyle(.secondary)
                    }
                    sectionTitle("recent_title")
                    if library.files.isEmpty {
                        ContentUnavailableView("empty_title", systemImage: "photo.on.rectangle.angled",
                                               description: Text("empty_description"))
                    } else {
                        ForEach(library.files.prefix(4)) { file in fileRow(file) }
                    }
                }.padding()
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("ShenWal").font(.system(size: 29, weight: .black, design: .rounded))
                Text("brand_tagline").font(.system(size: 9, weight: .bold)).tracking(2).foregroundStyle(.cyan)
            }
            Spacer()
            Image(systemName: "circle.hexagongrid.fill").font(.title).foregroundStyle(.purple)
                .shadow(color: .purple, radius: 12)
        }.padding(.top, 12)
    }

    private var libraryView: some View {
        NavigationStack {
            List {
                ForEach(library.files) { file in
                    fileRow(file).listRowBackground(Color.white.opacity(0.05))
                }.onDelete { offsets in
                    offsets.map { library.files[$0] }.forEach(library.remove)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .navigationTitle("tab_library")
            .toolbar { ToolbarItem(placement: .topBarTrailing) {
                Button { showImporter = true } label: { Image(systemName: "plus") }
            }}
        }
    }

    private var settings: some View {
        NavigationStack {
            List {
                Section("settings_language") {
                    Text("language_auto")
                    Text("languages_list")
                }
                Section("settings_about") {
                    LabeledContent("settings_version", value: "0.1.0")
                    Text("settings_install_note")
                }
            }.scrollContentBackground(.hidden).background(Color.black)
                .navigationTitle("tab_settings")
        }
    }

    private func sectionTitle(_ key: LocalizedStringKey) -> some View {
        Text(key).font(.title3.bold())
    }

    private func fileRow(_ file: WallpaperFile) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform.path").font(.title2).foregroundStyle(.cyan)
                .frame(width: 48, height: 48).background(.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading) {
                Text(file.name).font(.headline).lineLimit(1)
                Text(".tendies").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "checkmark.seal.fill").foregroundStyle(.purple)
        }.padding(.vertical, 4)
    }
}
