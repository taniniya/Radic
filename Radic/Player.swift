import AVFoundation
import Foundation
import MediaPlayer
import UIKit

struct NowPlaying: Decodable {
    var playing: Bool = false
    var file: String?
    var title: String?
    var artist: String?
    var album: String?
    var duration: Double = 0
    var startedAt: Double = 0
    var stopped: Bool = false
}

final class RadioPlayer: ObservableObject {
    @Published var isPlaying = false
    @Published var now = NowPlaying()
    @Published var art: UIImage?
    @Published var connected = false
    @Published var shareURL: URL?

    private(set) var base = ""
    private var player: AVPlayer?
    private var curFile: String?
    private var pollTimer: Timer?
    private var resolving = false

    static let candidates = [
        "https://radio.taniniya.f5.si",
        "http://100.95.202.88:8001",
        "http://192.168.1.26:8001",
    ]

    init() {
        setupAudioSession()
        setupRemoteCommands()
        resolveBase()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.fetchNow()
        }
    }

    // MARK: - base URL

    private func resolveBase() {
        if resolving { return }
        resolving = true
        var list = Self.candidates
        if let custom = UserDefaults.standard.string(forKey: "custom_url"),
           !custom.isEmpty {
            list.insert(custom, at: 0)
        }
        tryNext(list, 0)
    }

    private func tryNext(_ list: [String], _ idx: Int) {
        guard idx < list.count else {
            resolving = false
            return
        }
        let candidate = list[idx]
        guard let url = URL(string: candidate + "/api/now") else {
            tryNext(list, idx + 1)
            return
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 2.5
        URLSession.shared.dataTask(with: req) { [weak self] data, _, _ in
            if let data = data,
               let decoded = try? JSONDecoder().decode(NowPlaying.self, from: data) {
                DispatchQueue.main.async {
                    self?.base = candidate
                    self?.connected = true
                    self?.now = decoded
                    self?.resolving = false
                    self?.applyNow(decoded)
                }
            } else {
                self?.tryNext(list, idx + 1)
            }
        }.resume()
    }

    // MARK: - metadata polling

    private func fetchNow() {
        if base.isEmpty {
            resolveBase()
            return
        }
        guard let url = URL(string: base + "/api/now") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self, let data = data,
                  let decoded = try? JSONDecoder().decode(NowPlaying.self, from: data)
            else { return }
            DispatchQueue.main.async {
                self.now = decoded
                self.connected = true
                self.applyNow(decoded)
            }
        }.resume()
    }

    private func applyNow(_ d: NowPlaying) {
        if d.file != curFile {
            curFile = d.file
            if d.playing {
                fetchArt()
            }
        }
        updateNowPlayingInfo()
    }

    private func fetchArt() {
        guard let url = URL(string: base + "/art?t=" + String(Date().timeIntervalSince1970)) else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let img = UIImage(data: data) else { return }
            DispatchQueue.main.async {
                self?.art = img
                self?.updateNowPlayingInfo()
            }
        }.resume()
    }

    // MARK: - playback

    private func setupAudioSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func togglePlay() {
        if isPlaying {
            mute()
        } else {
            play()
        }
    }

    func play() {
        if base.isEmpty {
            resolveBase()
            return
        }
        setupAudioSession()
        guard let url = URL(string: base + "/stream?t=" + String(Date().timeIntervalSince1970)) else { return }
        if player == nil {
            player = AVPlayer()
        }
        player?.replaceCurrentItem(with: AVPlayerItem(url: url))
        player?.play()
        isPlaying = true
        updateNowPlayingInfo()
    }

    func mute() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        isPlaying = false
        updateNowPlayingInfo()
    }

    // MARK: - lock screen / control center

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            self?.play()
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            self?.mute()
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.togglePlay()
            return .success
        }
        center.nextTrackCommand.isEnabled = false
        center.previousTrackCommand.isEnabled = false
    }

    private func updateNowPlayingInfo() {
        var info: [String: Any] = [:]
        info[MPMediaItemPropertyTitle] = now.title ?? "TaniRadio"
        info[MPMediaItemPropertyArtist] = now.artist ?? ""
        info[MPMediaItemPropertyAlbumTitle] = "TaniRadio"
        info[MPNowPlayingInfoPropertyIsLiveStream] = true
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        if let art = art {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: art.size) { _ in art }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - actions

    func toggleStopAll() {
        let path = now.stopped ? "/api/start-all" : "/api/stop-all"
        guard let url = URL(string: base + path) else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        URLSession.shared.dataTask(with: req) { [weak self] _, _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self?.fetchNow()
            }
        }.resume()
    }

    func downloadCurrent() {
        guard now.playing, let url = URL(string: base + "/download") else { return }
        URLSession.shared.downloadTask(with: url) { [weak self] tmp, response, _ in
            guard let tmp = tmp else { return }
            let name = (response?.suggestedFilename).flatMap { $0.isEmpty ? nil : $0 }
                ?? "track.mp3"
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent(name)
            try? FileManager.default.removeItem(at: dest)
            do {
                try FileManager.default.moveItem(at: tmp, to: dest)
                DispatchQueue.main.async {
                    self?.shareURL = dest
                }
            } catch {}
        }.resume()
    }
}
