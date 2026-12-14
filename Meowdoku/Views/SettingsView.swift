import SwiftUI
import AppShellKit

/// Cat piece style, feedback toggles, and lifetime stats.
struct SettingsView: View {
    private var profile = PlayerProfile.shared
    @State private var showGameCenter = false
    @State private var releaseStore = MeowSupabase.releaseStore()
    @State private var players: [MeowPlayer] = []
    @State private var playersState: LoadState = .loading
    @AppStorage("meow_player_id") private var selectedID: String = ""
    // Adaptive: 5 columns on an iPhone (up to ~410pt of content), more on wide canvases.
    private let styleColumns = [GridItem(.adaptive(minimum: 60), spacing: 10)]

    private enum LoadState { case loading, loaded, failed }

    var body: some View {
        ZStack {
            MeowTheme.backdrop.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    section("You are") {
                        playersStatus
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(players) { p in
                                    Button {
                                        profile.setIdentity(id: p.id, name: p.name.split(separator: " ").first.map(String.init) ?? p.name)
                                        selectedID = p.id
                                        Haptics.light()
                                    } label: {
                                        VStack(spacing: 4) {
                                            CachedAvatar(urlString: p.avatarUrl, name: p.name, size: 52)
                                                .overlay(Circle().stroke(.pink, lineWidth: selectedID == p.id ? 3 : 0))
                                            Text(p.name.split(separator: " ").first.map(String.init) ?? p.name)
                                                .font(.caption).foregroundStyle(MeowTheme.ink.opacity(0.85))
                                        }
                                    }
                                }
                            }
                        }
                    }

                    section("Appearance") {
                        Picker("Appearance", selection: Binding(
                            get: { profile.appearance }, set: { profile.appearance = $0 })) {
                            ForEach(Appearance.allCases) { a in Text(a.title).tag(a) }
                        }
                        .pickerStyle(.segmented)
                    }

                    section("Cat piece") {
                        LazyVGrid(columns: styleColumns, spacing: 10) {
                            ForEach(CatStyles.all) { style in
                                Button {
                                    profile.catStyleID = style.id
                                    Haptics.light()
                                } label: {
                                    CatFace(style: style)
                                        .frame(width: 40, height: 40)
                                        .frame(width: 54, height: 54)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12)
                                                .fill(profile.catStyleID == style.id ? Color.pink.opacity(0.5) : MeowTheme.ink.opacity(0.12))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(profile.catStyleID == style.id ? Color.pink : .clear, lineWidth: 2)
                                        )
                                }
                            }
                        }
                    }

                    section("Square colors") {
                        VStack(spacing: 10) {
                            ForEach(MeowPalettes.all) { p in
                                Button {
                                    profile.paletteID = p.id
                                    Haptics.light()
                                } label: {
                                    HStack(spacing: 10) {
                                        HStack(spacing: 3) {
                                            ForEach(0..<p.colors.count, id: \.self) { i in
                                                RoundedRectangle(cornerRadius: 4)
                                                    .fill(p.colors[i])
                                                    .frame(width: 18, height: 24)
                                            }
                                        }
                                        Text(p.name).font(.subheadline.bold()).foregroundStyle(MeowTheme.ink)
                                        Spacer()
                                        if profile.paletteID == p.id {
                                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.pink)
                                        }
                                    }
                                    .padding(8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(profile.paletteID == p.id ? Color.pink.opacity(0.18) : .clear))
                                }
                            }
                        }
                    }

                    section("Assist") {
                        toggle("Auto-mark X's", systemImage: "xmark.square.fill", isOn: Binding(
                            get: { profile.autoMarkOn }, set: { profile.autoMarkOn = $0 }))
                        Text("When you place a cat, automatically X out the cells it rules out. Solo modes only.")
                            .font(.caption).foregroundStyle(MeowTheme.ink.opacity(0.55))
                    }

                    section("Feedback") {
                        toggle("Haptics", systemImage: "hand.tap.fill", isOn: Binding(
                            get: { profile.hapticsOn }, set: { profile.hapticsOn = $0 }))
                        toggle("Sound", systemImage: "speaker.wave.2.fill", isOn: Binding(
                            get: { profile.soundOn }, set: { profile.soundOn = $0 }))
                    }

                    section("Notifications") {
                        toggle("Daily reminder", systemImage: "bell.fill", isOn: Binding(
                            get: { profile.remindersOn },
                            set: { on in
                                if on { Task { await Reminders.enable() } }
                                else { Reminders.disable() }
                            }))
                        Text("A gentle nudge at 7pm when today's puzzle is still unsolved — never when you've already played.")
                            .font(.caption).foregroundStyle(MeowTheme.ink.opacity(0.55))
                    }

                    section("Stats") {
                        statRow("Games played", "\(profile.totalGames)")
                        statRow("Wins", "\(profile.totalWins)")
                        statRow("Levels completed", "\(profile.levelsCompleted)/\(LevelCatalog.totalLevels)")
                        statRow("Total stars", "\(profile.totalStars)")
                        statRow("Daily streak", "🔥 \(profile.dailyStreak) (best \(profile.dailyBestStreak))")
                        Button { showGameCenter = true } label: {
                            Label("Game Center", systemImage: "trophy.fill")
                                .foregroundStyle(MeowTheme.ink).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.top, 4)
                    }

                    section("About") {
                        AboutReleasesRow(store: releaseStore, tint: .pink)
                            .buttonStyle(CardLinkStyle())
                    }

                    section("Credits") {
                        Text(MeowCredits.assets)
                            .font(.caption).foregroundStyle(MeowTheme.ink.opacity(0.7))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding()
                .centeredColumn()
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadPlayers() }
        .sheet(isPresented: $showGameCenter) { GameCenterDashboard().ignoresSafeArea() }
    }

    private func loadPlayers() async {
        guard players.isEmpty else { return }
        playersState = .loading
        do {
            players = try await MeowAPI.fetchPlayers()
            playersState = .loaded
        } catch {
            playersState = .failed
        }
    }

    /// Never leave the picker blank without saying why it's blank.
    @ViewBuilder private var playersStatus: some View {
        let caption = MeowTheme.ink.opacity(0.6)
        switch playersState {
        case .loading where players.isEmpty:
            HStack(spacing: 8) {
                ProgressView().tint(MeowTheme.ink)
                Text("Loading players…").font(.caption).foregroundStyle(caption)
            }
        case .failed:
            Text("Couldn't reach the server, so there's nobody to pick yet. Check your connection — you can still play offline.")
                .font(.caption).foregroundStyle(caption)
            Button("Try again") { Task { await loadPlayers() } }
                .font(.caption.bold()).tint(.pink)
        case .loaded where players.isEmpty:
            Text("No players have been set up for this game yet, so there's nobody to pick.")
                .font(.caption).foregroundStyle(caption)
        default:
            Text("Pick who you are so your progress syncs to the cloud and survives reinstalls.")
                .font(.caption).foregroundStyle(caption)
        }
    }

    @ViewBuilder private func section(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased()).font(.caption.bold()).foregroundStyle(MeowTheme.ink.opacity(0.6))
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MeowTheme.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
    }

    private func toggle(_ title: String, systemImage: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label(title, systemImage: systemImage).foregroundStyle(MeowTheme.ink)
        }
        .tint(.pink)
    }

    private func statRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(MeowTheme.ink.opacity(0.8))
            Spacer()
            Text(value).foregroundStyle(MeowTheme.ink).bold()
        }
        .font(.subheadline)
    }
}

/// Gives a `NavigationLink` inside a card what a `List` row would: full-width tap
/// target and a trailing chevron, in the theme's ink rather than the link tint.
private struct CardLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(MeowTheme.ink.opacity(0.4))
        }
        .foregroundStyle(MeowTheme.ink)
        .contentShape(Rectangle())
        .opacity(configuration.isPressed ? 0.5 : 1)
    }
}
