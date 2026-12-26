import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var player = PlayerModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var query = ""
    @State private var filter: TrackFilter = .all
    @State private var showImporter = false
    @State private var showFolders = false

    private var filteredTracks: [MediaTrack] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return player.tracks.filter { track in
            let matchesFilter: Bool
            switch filter {
            case .all: matchesFilter = true
            case .mp3: matchesFilter = track.url.pathExtension.lowercased() == "mp3"
            case .mp4: matchesFilter = ["mp4", "mov", "m4v"].contains(track.url.pathExtension.lowercased())
            }
            guard matchesFilter else { return false }
            if q.isEmpty { return true }
            return track.displayName.lowercased().contains(q)
                || track.fileName.lowercased().contains(q)
                || track.artist.lowercased().contains(q)
        }
    }

    var body: some View {
        ZStack {
            PlayerBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    header
                    nowPlayingCard
                    searchAndFilters
                    if player.tracks.isEmpty && !player.isScanning {
                        emptyState
                    } else {
                        trackList
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 40)
            }
        }
        .preferredColorScheme(.dark)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            miniPlayer
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.folder, .audio, .movie],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                player.addPickedURLs(urls)
            }
        }
        .sheet(isPresented: $showFolders) {
            FoldersSheet(player: player, showImporter: $showImporter)
        }
        .task {
            player.scanLibrary(autoPlay: true)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                player.scanLibrary()
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x3CE39A), Color(hex: 0x17C98A)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 52, height: 52)
                Image(systemName: "music.note")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color(hex: 0x06120E))
            }
            .shadow(color: Color(hex: 0x3CE39A).opacity(0.4), radius: 12, x: 0, y: 6)
            VStack(alignment: .leading, spacing: 2) {
                Text("Клевер Плеер")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(PlayerTheme.text)
                Text(headerSubtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(PlayerTheme.dim)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                showFolders = true
            } label: {
                Image(systemName: "folder.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(PlayerTheme.accent)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(PlayerTheme.card.opacity(0.9)))
                    .overlay(Circle().stroke(PlayerTheme.accent.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.plain)
            Button {
                player.scanLibrary(autoPlay: true)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(PlayerTheme.accent)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(PlayerTheme.card.opacity(0.9)))
                    .overlay(Circle().stroke(PlayerTheme.accent.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private var headerSubtitle: String {
        if player.isScanning { return "Сканирую папки…" }
        if player.tracks.isEmpty { return "MP3 и MP4 из всех доступных папок" }
        return "\(player.tracks.count) треков • \(player.sourceFolders.count) папок"
    }

    // MARK: Now playing card

    private var nowPlayingCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                artworkView
                VStack(alignment: .leading, spacing: 4) {
                    Text(player.currentTrackID == nil ? "Ничего не играет" : player.currentTitle)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(PlayerTheme.text)
                        .lineLimit(2)
                    Text(player.currentTrackID == nil ? "Нажми на трек или «Слушать всё»" : player.currentArtist)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(PlayerTheme.dim)
                        .lineLimit(1)
                    if player.currentTrackID != nil {
                        Text(player.isPlaying ? "Играет сейчас" : "На паузе")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(PlayerTheme.accent)
                            .padding(.horizontal, 9)
                            .frame(height: 22)
                            .background(Capsule().fill(PlayerTheme.accent.opacity(0.14)))
                    }
                }
                Spacer(minLength: 0)
            }
            progressBar
            controls
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(PlayerTheme.card.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [PlayerTheme.accent.opacity(0.55), PlayerTheme.accent2.opacity(0.4)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
                .shadow(color: PlayerTheme.accent.opacity(0.18), radius: 22, x: 0, y: 10)
        )
    }

    private var artworkView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [PlayerTheme.accent2.opacity(0.7), PlayerTheme.accent.opacity(0.6)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 92, height: 92)
            if let data = player.currentArtwork, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 92, height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                Image(systemName: player.isPlaying ? "waveform" : "music.note")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.white.opacity(0.9))
            }
        }
        .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 6)
    }

    private var progressBar: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { min(max(player.currentTime, 0), max(player.duration, 0.1)) },
                    set: { player.currentTime = $0 }
                ),
                in: 0...max(player.duration, 0.1),
                onEditingChanged: { editing in
                    if !editing {
                        player.seek(to: player.currentTime)
                    }
                }
            )
            .tint(PlayerTheme.accent)
            .disabled(player.currentTrackID == nil)
            HStack {
                Text(timeText(player.currentTime))
                Spacer()
                Text(timeText(player.duration))
            }
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundColor(PlayerTheme.dim)
        }
    }

    private var controls: some View {
        HStack(spacing: 22) {
            Button {
                player.isShuffle.toggle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(player.isShuffle ? PlayerTheme.accent : PlayerTheme.dim)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            Button {
                player.playPrevious()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(PlayerTheme.text)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color(hex: 0x06120E))
                    .frame(width: 64, height: 64)
                    .background(
                        Circle().fill(
                            LinearGradient(
                                colors: [Color(hex: 0x3CE39A), Color(hex: 0x17C98A)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    )
                    .shadow(color: PlayerTheme.accent.opacity(0.5), radius: 14, x: 0, y: 6)
            }
            .buttonStyle(.plain)
            Button {
                player.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(PlayerTheme.text)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            Button {
                player.cycleRepeatMode()
            } label: {
                Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(player.repeatMode == .off ? PlayerTheme.dim : PlayerTheme.accent)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Search and filters

    private var searchAndFilters: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(PlayerTheme.dim)
                TextField("Поиск по названию, файлу, исполнителю", text: $query)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(PlayerTheme.text)
                    .tint(PlayerTheme.accent)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(PlayerTheme.dim)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(PlayerTheme.card.opacity(0.9))
            )
            HStack(spacing: 8) {
                ForEach(TrackFilter.allCases) { item in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                            filter = item
                        }
                    } label: {
                        Text(item.rawValue)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(filter == item ? Color(hex: 0x06120E) : PlayerTheme.dim)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(filter == item ? PlayerTheme.accent : PlayerTheme.card.opacity(0.85))
                            )
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    showImporter = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                        Text("Файлы")
                    }
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(PlayerTheme.accent)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(PlayerTheme.accent.opacity(0.14))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Track list

    private var trackList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Треки")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(PlayerTheme.text)
                Spacer()
                if !player.tracks.isEmpty {
                    Button {
                        playAll()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "play.fill")
                            Text("Слушать всё")
                        }
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(PlayerTheme.accent)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .background(Capsule().fill(PlayerTheme.accent.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                }
            }
            if filteredTracks.isEmpty && !player.tracks.isEmpty {
                Text("По запросу ничего не найдено")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(PlayerTheme.dim)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(filteredTracks) { track in
                        trackRow(track)
                    }
                }
            }
        }
    }

    private func trackRow(_ track: MediaTrack) -> some View {
        let isCurrent = player.currentTrackID == track.id
        return Button {
            player.play(track, autoPlay: true)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isCurrent ? PlayerTheme.accent.opacity(0.22) : PlayerTheme.accent.opacity(0.12))
                        .frame(width: 44, height: 44)
                    Image(systemName: isCurrent && player.isPlaying ? "waveform" : (track.kind == .video ? "film.fill" : "music.note"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(isCurrent ? PlayerTheme.accent : PlayerTheme.text)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.displayName)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(PlayerTheme.text)
                        .lineLimit(1)
                    Text(trackSubtitle(track))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(PlayerTheme.dim)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: isCurrent && player.isPlaying ? "speaker.wave.2.fill" : "play.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(isCurrent ? PlayerTheme.accent : PlayerTheme.dim.opacity(0.8))
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(PlayerTheme.card.opacity(isCurrent ? 0.98 : 0.8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(isCurrent ? PlayerTheme.accent.opacity(0.6) : Color.clear, lineWidth: 1.2)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func trackSubtitle(_ track: MediaTrack) -> String {
        var parts: [String] = [track.displayArtist, track.formatLabel]
        if !track.durationText.isEmpty { parts.append(track.durationText) }
        if !track.sizeText.isEmpty { parts.append(track.sizeText) }
        return parts.joined(separator: " • ")
    }

    private func playAll() {
        let list = filteredTracks
        guard let first = list.first else { return }
        if player.currentTrackID == nil || !list.contains(where: { $0.id == player.currentTrackID }) {
            player.play(first, autoPlay: true)
        } else {
            player.togglePlayPause()
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "music.note.list")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(PlayerTheme.accent)
                .frame(width: 80, height: 80)
                .background(Circle().fill(PlayerTheme.accent.opacity(0.12)))
            Text("Пока нет музыки")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(PlayerTheme.text)
            Text("Положите MP3 или MP4 в «Файлы» → На моём iPhone → Клевер Плеер (можно в папку Downloads) или нажмите «Файлы», чтобы выбрать папки и файлы для поиска. Приложение само найдёт медиа и сразу включит музыку.")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(PlayerTheme.dim)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button {
                    player.scanLibrary(autoPlay: true)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text("Искать файлы")
                    }
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: 0x06120E))
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(Capsule().fill(PlayerTheme.accent))
                }
                .buttonStyle(.plain)
                Button {
                    showImporter = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.badge.plus")
                        Text("Выбрать папку")
                    }
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(PlayerTheme.accent)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(Capsule().fill(PlayerTheme.accent.opacity(0.14)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(PlayerTheme.card.opacity(0.85))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(PlayerTheme.accent.opacity(0.2), lineWidth: 1)
                )
        )
    }

    // MARK: Mini player

    @ViewBuilder
    private var miniPlayer: some View {
        if let id = player.currentTrackID, let track = player.tracks.first(where: { $0.id == id }) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [PlayerTheme.accent2.opacity(0.7), PlayerTheme.accent.opacity(0.6)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 40, height: 40)
                    if let data = player.currentArtwork, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    } else {
                        Image(systemName: "music.note")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(track.displayName)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(PlayerTheme.text)
                        .lineLimit(1)
                    Text(player.isPlaying ? "Играет" : "Пауза")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(PlayerTheme.dim)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Color(hex: 0x06120E))
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(PlayerTheme.accent))
                }
                .buttonStyle(.plain)
                Button {
                    player.playNext()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(PlayerTheme.text)
                        .frame(width: 38, height: 40)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(PlayerTheme.card.opacity(0.96))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(PlayerTheme.accent.opacity(0.35), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 16, x: 0, y: 8)
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
    }

    private func timeText(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - Background

struct PlayerBackground: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    PlayerTheme.bg
                    Circle()
                        .fill(PlayerTheme.accent.opacity(0.28))
                        .frame(width: w * 0.9, height: w * 0.9)
                        .blur(radius: 80)
                        .offset(
                            x: CGFloat(sin(t * 0.28)) * w * 0.2 - w * 0.25,
                            y: CGFloat(cos(t * 0.24)) * h * 0.08 - h * 0.32
                        )
                    Circle()
                        .fill(PlayerTheme.accent2.opacity(0.34))
                        .frame(width: w * 0.95, height: w * 0.95)
                        .blur(radius: 90)
                        .offset(
                            x: CGFloat(cos(t * 0.25)) * w * 0.22 + w * 0.22,
                            y: CGFloat(sin(t * 0.29)) * h * 0.1 + h * 0.22
                        )
                }
                .frame(width: w, height: h)
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Folders sheet

struct FoldersSheet: View {
    @ObservedObject var player: PlayerModel
    @Binding var showImporter: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            PlayerTheme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Папки и файлы")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundColor(PlayerTheme.text)
                        Spacer()
                        Button("Готово") {
                            dismiss()
                        }
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(PlayerTheme.accent)
                    }
                    Text("Клевер Плеер ищет MP3, MP4, M4A, WAV, FLAC, MOV и другие медиафайлы в своих документах (включая папку Downloads) и во всех папках и файлах, которые вы добавите из «Файлов».")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(PlayerTheme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ГДЕ ИЩЕТ СЕЙЧАС")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(PlayerTheme.dim)
                            .kerning(1.1)
                        ForEach(player.sourceFolders, id: \.self) { folder in
                            HStack(spacing: 10) {
                                Image(systemName: "folder.fill")
                                    .foregroundColor(PlayerTheme.accent)
                                Text(folder)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundColor(PlayerTheme.text)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(PlayerTheme.card.opacity(0.9))
                            )
                        }
                    }
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            showImporter = true
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "folder.badge.plus")
                            Text("Добавить папку или файлы из «Файлов»")
                        }
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(Color(hex: 0x06120E))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(PlayerTheme.accent)
                        )
                    }
                    .buttonStyle(.plain)
                    Button {
                        player.scanLibrary(autoPlay: true)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.clockwise")
                            Text("Сканировать заново")
                        }
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(PlayerTheme.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(PlayerTheme.accent.opacity(0.14))
                        )
                    }
                    .buttonStyle(.plain)
                    Button {
                        player.clearAddedFolders()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "trash")
                            Text("Очистить добавленные папки")
                        }
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(Color(hex: 0xFF8D7A))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(hex: 0xFF8D7A).opacity(0.12))
                        )
                    }
                    .buttonStyle(.plain)
                    Text("Совет: в «Файлах» откройте «На моём iPhone» → «Клевер Плеер» и скопируйте музыку туда — она появится автоматически. Там же можно выбрать папку «Загрузки» и другие папки для поиска.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(PlayerTheme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
        }
        .preferredColorScheme(.dark)
    }
}
