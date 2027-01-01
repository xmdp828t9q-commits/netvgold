import SwiftUI
import AVKit

struct Channel: Identifiable {
    let id = UUID()
    let name: String
    let url: URL
}

func parseM3U(_ text: String) -> [Channel] {
    var result: [Channel] = []
    var name = ""
    for raw in text.components(separatedBy: .newlines) {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("#EXTINF") {
            name = line.split(separator: ",").last.map(String.init) ?? ""
        } else if !line.isEmpty && !line.hasPrefix("#"), let url = URL(string: line), url.scheme != nil {
            result.append(Channel(name: name.isEmpty ? "Kanal \(result.count + 1)" : name, url: url))
            name = ""
        }
    }
    return result
}

@main
struct NetvGoldApp: App {
    var body: some Scene {
        WindowGroup { ContentView().preferredColorScheme(.dark) }
    }
}

struct ContentView: View {
    @AppStorage("playlist") private var playlist = ""
    @State private var channels: [Channel] = []
    @State private var search = ""
    @State private var message = ""
    @State private var loading = false

    var filtered: [Channel] {
        search.isEmpty ? channels : channels.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("M3U liste linki") {
                    TextField("https://...", text: $playlist)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button(loading ? "Yükleniyor..." : "Listeyi yükle") {
                        Task { await load() }
                    }
                    .disabled(loading || playlist.isEmpty)
                    if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
                }
                Section("Kanallar (\(filtered.count))") {
                    ForEach(filtered) { channel in
                        NavigationLink(channel.name) { PlayerView(channel: channel) }
                    }
                }
            }
            .navigationTitle("NETV GOLD")
            .searchable(text: $search, prompt: "Kanal ara")
            .task { if !playlist.isEmpty && channels.isEmpty { await load() } }
        }
    }

    func load() async {
        guard let url = URL(string: playlist.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            message = "Link geçersiz."
            return
        }
        loading = true
        defer { loading = false }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
            channels = parseM3U(text)
            message = channels.isEmpty ? "Listede kanal bulunamadı." : ""
        } catch {
            message = "Liste indirilemedi: \(error.localizedDescription)"
        }
    }
}

struct PlayerView: View {
    let channel: Channel
    @State private var player: AVPlayer?

    var body: some View {
        VideoPlayer(player: player)
            .navigationTitle(channel.name)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                try? AVAudioSession.sharedInstance().setCategory(.playback)
                player = AVPlayer(url: channel.url)
                player?.play()
            }
            .onDisappear { player?.pause() }
    }
}
