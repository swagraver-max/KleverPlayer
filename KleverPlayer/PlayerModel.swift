import Foundation
import AVFoundation
import Combine
import UIKit

final class PlayerModel: NSObject, ObservableObject {
    @Published var tracks: [MediaTrack] = []
    @Published var currentTrackID: String?
    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var isScanning = false
    @Published var scanSummary = ""
    @Published var sourceFolders: [String] = []
    @Published var currentArtwork: Data?
    @Published var currentTitle = ""
    @Published var currentArtist = ""
    @Published var isShuffle = false
    @Published var repeatMode: RepeatMode = .all

    enum RepeatMode: Equatable {
        case off
        case all
        case one
    }

    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var activeScopedURLs: [URL] = []
    private let bookmarksKey = "kleverPlayer.bookmarks"
    private let lastTrackKey = "kleverPlayer.lastTrack"
    private var didInitialScan = false

    override init() {
        super.init()
        configureAudioSession()
    }

    deinit {
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
        }
        if let endObserver = endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        for url in activeScopedURLs {
            url.stopAccessingSecurityScopedResource()
        }
    }

    // MARK: - Library scanning

    private struct ScanResult {
        let tracks: [MediaTrack]
        let folders: [String]
    }

    func scanLibrary(autoPlay: Bool = false) {
        guard !isScanning else { return }
        isScanning = true
        var roots: [URL] = []
        var folders: [String] = ["Клевер Плеер: Документы и Загрузки"]
        for bookmark in loadBookmarks() {
            var stale = false
            guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { continue }
            if url.startAccessingSecurityScopedResource() {
                if !activeScopedURLs.contains(where: { $0.path == url.path }) {
                    activeScopedURLs.append(url)
                } else {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            roots.append(url)
            folders.append(url.lastPathComponent)
        }
        let externalRoots = roots
        let folderNames = folders
        Task { [weak self] in
            let result = await Self.scanInBackground(externalRoots: externalRoots, folderNames: folderNames)
            await MainActor.run {
                guard let self = self else { return }
                self.tracks = result.tracks
                self.sourceFolders = result.folders
                self.isScanning = false
                self.scanSummary = result.tracks.isEmpty ? "Файлы не найдены" : "Найдено: \(result.tracks.count)"
                let shouldAutoPlay = autoPlay || !self.didInitialScan
                self.didInitialScan = true
                if let current = self.currentTrackID {
                    if !result.tracks.contains(where: { $0.id == current }) {
                        self.stopPlayback()
                    }
                } else if shouldAutoPlay, let first = result.tracks.first {
                    self.play(first, autoPlay: true)
                }
            }
        }
    }

    func addPickedURLs(_ urls: [URL]) {
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            do {
                let data = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
                var list = loadBookmarks()
                if !list.contains(data) {
                    list.append(data)
                    UserDefaults.standard.set(list, forKey: bookmarksKey)
                }
            } catch {
                copyIntoDocuments(url)
            }
            if scoped {
                url.stopAccessingSecurityScopedResource()
            }
        }
        scanLibrary()
    }

    func clearAddedFolders() {
        UserDefaults.standard.removeObject(forKey: bookmarksKey)
        for url in activeScopedURLs {
            url.stopAccessingSecurityScopedResource()
        }
        activeScopedURLs.removeAll()
        scanLibrary()
    }

    private func copyIntoDocuments(_ url: URL) {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let imported = docs.appendingPathComponent("Из Файлов", isDirectory: true)
        try? fm.createDirectory(at: imported, withIntermediateDirectories: true)
        let dest = imported.appendingPathComponent(url.lastPathComponent)
        if !fm.fileExists(atPath: dest.path) {
            try? fm.copyItem(at: url, to: dest)
        }
    }

    private func loadBookmarks() -> [Data] {
        (UserDefaults.standard.array(forKey: bookmarksKey) as? [Data]) ?? []
    }

    private static let supportedExtensions: Set<String> = ["mp3", "mp4", "m4a", "wav", "aac", "flac", "mov", "m4v", "ogg", "opus"]

    private static func isSupportedMedia(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    private static func enumerateMedia(in root: URL) -> [URL] {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: root.path, isDirectory: &isDirectory) else { return [] }
        if !isDirectory.boolValue {
            return isSupportedMedia(root) ? [root] : []
        }
        var results: [URL] = []
        if let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles], errorHandler: nil) {
            for case let url as URL in enumerator {
                if isSupportedMedia(url) {
                    results.append(url)
                }
            }
        }
        return results
    }

    private static func scanInBackground(externalRoots: [URL], folderNames: [String]) async -> ScanResult {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        var urls = enumerateMedia(in: docs)
        for root in externalRoots {
            urls.append(contentsOf: enumerateMedia(in: root))
        }
        var seen = Set<String>()
        var unique: [URL] = []
        for url in urls where seen.insert(url.standardizedFileURL.path).inserted {
            unique.append(url)
        }
        var tracks: [MediaTrack] = []
        for url in unique {
            tracks.append(await makeTrack(url: url))
        }
        tracks.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        return ScanResult(tracks: tracks, folders: folderNames)
    }

    private static func makeTrack(url: URL) async -> MediaTrack {
        let ext = url.pathExtension.lowercased()
        let kind: MediaTrack.Kind = ["mp4", "mov", "m4v"].contains(ext) ? .video : .audio
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        var title = ""
        var artist = ""
        var artwork: Data?
        var duration = 0.0
        let asset = AVURLAsset(url: url)
        if let metadata = try? await asset.load(.commonMetadata) {
            for item in metadata {
                if item.commonKey == .commonKeyTitle, let value = item.stringValue, !value.isEmpty {
                    title = value
                } else if item.commonKey == .commonKeyArtist, let value = item.stringValue, !value.isEmpty {
                    artist = value
                } else if item.commonKey == .commonKeyAlbumName, let value = item.stringValue, !value.isEmpty, artist.isEmpty {
                    artist = value
                } else if item.commonKey == .commonKeyArtwork, let data = item.dataValue {
                    artwork = data
                }
            }
        }
        if let cmTime = try? await asset.load(.duration) {
            let seconds = cmTime.seconds
            if seconds.isFinite && seconds > 0 {
                duration = seconds
            }
        }
        return MediaTrack(
            id: url.standardizedFileURL.path,
            url: url,
            fileName: url.lastPathComponent,
            title: title,
            artist: artist,
            kind: kind,
            size: size,
            duration: duration,
            artworkData: artwork
        )
    }

    // MARK: - Playback

    func play(_ track: MediaTrack, autoPlay: Bool = true) {
        configureAudioSession()
        cleanupObservers()
        let item = AVPlayerItem(url: track.url)
        let newPlayer = AVPlayer(playerItem: item)
        player = newPlayer
        currentTrackID = track.id
        currentTitle = track.displayName
        currentArtist = track.displayArtist
        currentArtwork = track.artworkData
        duration = track.duration
        currentTime = 0
        isPlaying = false
        addObservers(for: newPlayer, item: item, trackID: track.id)
        UserDefaults.standard.set(track.id, forKey: lastTrackKey)
        if autoPlay {
            newPlayer.play()
            isPlaying = true
        }
    }

    private func addObservers(for player: AVPlayer, item: AVPlayerItem, trackID: String) {
        let interval = CMTime(seconds: 0.4, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self = self else { return }
            let seconds = time.seconds
            if seconds.isFinite {
                self.currentTime = seconds
            }
            if self.duration <= 0, item.duration.seconds.isFinite, item.duration.seconds > 0 {
                self.duration = item.duration.seconds
            }
        }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            self?.handleTrackEnded(trackID: trackID)
        }
    }

    private func cleanupObservers() {
        if let observer = timeObserver {
            player?.removeTimeObserver(observer)
            timeObserver = nil
        }
        if let endObserver = endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }

    private func handleTrackEnded(trackID: String) {
        if repeatMode == .one, let track = tracks.first(where: { $0.id == trackID }) {
            play(track)
            return
        }
        if isShuffle {
            playNext()
            return
        }
        guard let index = tracks.firstIndex(where: { $0.id == trackID }) else { return }
        let next = index + 1
        if next < tracks.count {
            play(tracks[next])
        } else if repeatMode == .all, let first = tracks.first {
            play(first)
        } else {
            isPlaying = false
            currentTime = duration
        }
    }

    func togglePlayPause() {
        if let player = player {
            if isPlaying {
                player.pause()
                isPlaying = false
            } else {
                if duration > 0, currentTime >= duration - 0.3 {
                    player.seek(to: .zero)
                    currentTime = 0
                }
                player.play()
                isPlaying = true
            }
        } else if let first = tracks.first {
            play(first)
        }
    }

    func playNext() {
        guard !tracks.isEmpty else { return }
        if repeatMode == .one, let id = currentTrackID, let track = tracks.first(where: { $0.id == id }) {
            play(track)
            return
        }
        guard let id = currentTrackID, let index = tracks.firstIndex(where: { $0.id == id }) else {
            if let first = tracks.first { play(first) }
            return
        }
        if isShuffle, tracks.count > 1 {
            var candidates = Array(tracks.indices)
            candidates.removeAll(where: { $0 == index })
            if let pick = candidates.randomElement() {
                play(tracks[pick])
                return
            }
        }
        let next = (index + 1) % tracks.count
        play(tracks[next])
    }

    func playPrevious() {
        if currentTime > 3, let player = player {
            player.seek(to: .zero)
            currentTime = 0
            return
        }
        guard !tracks.isEmpty else { return }
        guard let id = currentTrackID, let index = tracks.firstIndex(where: { $0.id == id }) else {
            if let first = tracks.first { play(first) }
            return
        }
        let prev = (index - 1 + tracks.count) % tracks.count
        play(tracks[prev])
    }

    func seek(to seconds: Double) {
        guard let player = player else { return }
        let clamped = max(0, min(seconds, max(duration, 0)))
        player.seek(to: CMTime(seconds: clamped, preferredTimescale: 600))
        currentTime = clamped
    }

    func stopPlayback() {
        cleanupObservers()
        player?.pause()
        player = nil
        isPlaying = false
        currentTrackID = nil
        currentTitle = ""
        currentArtist = ""
        currentArtwork = nil
        currentTime = 0
        duration = 0
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetoothA2DP])
        try? session.setActive(true)
    }
}
