import Foundation

struct MediaTrack: Identifiable, Equatable {
    enum Kind: String, Equatable {
        case audio
        case video
    }

    let id: String
    let url: URL
    let fileName: String
    let title: String
    let artist: String
    let kind: Kind
    let size: Int64
    let duration: Double
    let artworkData: Data?

    var displayName: String {
        title.isEmpty ? (fileName as NSString).deletingPathExtension : title
    }

    var displayArtist: String {
        artist.isEmpty ? "Неизвестный исполнитель" : artist
    }

    var formatLabel: String {
        url.pathExtension.uppercased()
    }

    var durationText: String {
        guard duration.isFinite, duration > 0 else { return "" }
        let total = Int(duration.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var sizeText: String {
        guard size > 0 else { return "" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

enum TrackFilter: String, CaseIterable, Identifiable {
    case all = "Все"
    case mp3 = "MP3"
    case mp4 = "MP4"

    var id: String { rawValue }
}
