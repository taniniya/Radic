import SwiftUI

struct ContentView: View {
    @EnvironmentObject var player: RadioPlayer
    @State private var elapsed: Double = 0
    @State private var showUrlAlert = false
    @State private var urlText = ""

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                background
                if geo.size.width > geo.size.height {
                    landscapeLayout
                } else {
                    portraitLayout
                }
                stopAllPill
            }
        }
        .onReceive(ticker) { _ in
            let n = player.now
            if n.startedAt > 0 && n.duration > 0 {
                elapsed = min(max(Date().timeIntervalSince1970 - n.startedAt, 0), n.duration)
            } else {
                elapsed = 0
            }
        }
        .alert("接続先URL", isPresented: $showUrlAlert) {
            TextField("https://…", text: $urlText)
            Button("保存") {
                UserDefaults.standard.set(urlText, forKey: "custom_url")
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("空にすると自動判定に戻ります")
        }
        .sheet(item: Binding(
            get: { player.shareURL.map { ShareItem(url: $0) } },
            set: { if $0 == nil { player.shareURL = nil } }
        )) { item in
            ShareSheet(url: item.url)
        }
    }

    // MARK: - pieces

    private var background: some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.05)
            if let art = player.art {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 60)
                    .opacity(0.55)
            }
        }
        .ignoresSafeArea()
    }

    private var stopAllPill: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    player.toggleStopAll()
                } label: {
                    Text(player.now.stopped ? "全体再開" : "全体停止")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(player.now.stopped ? .green : Color(red: 1, green: 0.42, blue: 0.51))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Capsule())
                }
            }
            Spacer()
        }
        .padding(14)
    }

    private var livePill: some View {
        HStack(spacing: 6) {
            Circle().fill(Color(red: 1, green: 0.22, blue: 0.37)).frame(width: 7, height: 7)
            Text("LIVE")
                .font(.system(size: 12, weight: .bold))
                .tracking(1.5)
                .foregroundColor(Color(red: 1, green: 0.22, blue: 0.37))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.08))
        .clipShape(Capsule())
    }

    private var artView: some View {
        Group {
            if let art = player.art {
                Image(uiImage: art).resizable().scaledToFill()
            } else {
                Color(red: 0.08, green: 0.08, blue: 0.1)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.6), radius: 30, y: 15)
    }

    private var titleBlock: some View {
        VStack(spacing: 5) {
            Text(player.now.playing ? (player.now.title ?? "TaniRadio") : "TaniRadio")
                .font(.system(size: 24, weight: .heavy))
                .foregroundColor(.white)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            Text(player.now.playing ? (player.now.artist ?? "") : (player.connected ? "曲を準備中です" : "接続中…"))
                .font(.system(size: 17))
                .foregroundColor(.white.opacity(0.55))
                .lineLimit(1)
        }
    }

    private var progressBlock: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.22)).frame(height: 4)
                    Capsule().fill(Color.white)
                        .frame(width: g.size.width * progressRatio, height: 4)
                }
            }
            .frame(height: 4)
            HStack {
                Text(fmt(elapsed))
                Spacer()
                Text(fmt(player.now.duration))
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white.opacity(0.55))
        }
        .opacity(player.now.duration > 0 ? 1 : 0)
    }

    private var progressRatio: CGFloat {
        guard player.now.duration > 0 else { return 0 }
        return CGFloat(elapsed / player.now.duration)
    }

    private var controlsBlock: some View {
        HStack(spacing: 30) {
            Button {
                player.togglePlay()
            } label: {
                Image(systemName: player.isPlaying ? "speaker.wave.3.fill" : "speaker.slash.fill")
                    .font(.system(size: 30))
                    .foregroundColor(.black)
                    .frame(width: 80, height: 80)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.5), radius: 15, y: 8)
            }
            Button {
                player.downloadCurrent()
            } label: {
                Image(systemName: "arrow.down.to.line")
                    .font(.system(size: 22))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 56, height: 56)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Circle())
            }
            .disabled(!player.now.playing)
            .opacity(player.now.playing ? 1 : 0.35)
        }
    }

    private var stateBlock: some View {
        VStack(spacing: 6) {
            Text(player.isPlaying ? "音が出ています" : "音は止まっています")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.55))
            Button("RADIC") {
                urlText = UserDefaults.standard.string(forKey: "custom_url") ?? ""
                showUrlAlert = true
            }
            .font(.system(size: 13, weight: .bold))
            .tracking(2.5)
            .foregroundColor(.white.opacity(0.3))
        }
    }

    // MARK: - layouts

    private var portraitLayout: some View {
        VStack(spacing: 0) {
            livePill
            artView
                .frame(width: min(UIScreen.main.bounds.width * 0.68, 340),
                       height: min(UIScreen.main.bounds.width * 0.68, 340))
                .padding(.top, 26)
            titleBlock.padding(.top, 24)
            progressBlock
                .frame(width: min(UIScreen.main.bounds.width * 0.78, 380))
                .padding(.top, 22)
            controlsBlock.padding(.top, 32)
            stateBlock.padding(.top, 14)
        }
        .padding(.horizontal, 24)
    }

    private var landscapeLayout: some View {
        HStack(spacing: 36) {
            artView
                .frame(width: 230, height: 230)
            VStack(spacing: 0) {
                livePill
                titleBlock.padding(.top, 12)
                progressBlock
                    .frame(width: 320)
                    .padding(.top, 16)
                controlsBlock.padding(.top, 20)
                stateBlock.padding(.top, 10)
            }
        }
        .padding(.horizontal, 24)
    }

    private func fmt(_ s: Double) -> String {
        let t = max(0, Int(s))
        return "\(t / 60):" + String(format: "%02d", t % 60)
    }
}

struct ShareItem: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
