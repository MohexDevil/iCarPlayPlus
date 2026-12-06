import SwiftUI
import AVKit
import AVFoundation
import WebKit
import UniformTypeIdentifiers

// The UIKit scene lifecycle now hosts both the phone and the authorized CarPlay scene.
struct HomeView: View {
    var body: some View {
        TabView {
            NavigationStack { TVView() }.tabItem { Label("IPTV", systemImage: "tv") }
            NavigationStack { BrowserView() }.tabItem { Label("Navegador", systemImage: "globe") }
            NavigationStack { MirrorView() }.tabItem { Label("Espelhar", systemImage: "rectangle.on.rectangle") }
            NavigationStack { ConnectionView() }.tabItem { Label("Conectar", systemImage: "airplay.video") }
        }
    }
}
struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = true
        picker.activeTintColor = .systemBlue
        return picker
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
struct ConnectionView: View {
    var body: some View {
        List {
            Section("Teste de vídeo — veículo estacionado") {
                HStack { Label("Selecionar saída AirPlay", systemImage: "airplay.video"); Spacer(); RoutePicker().frame(width: 50, height: 50) }
                Text("Se sua central aparecer como destino de vídeo AirPlay, selecione-a e abra um canal IPTV. Uma conexão CarPlay comum não garante esse recurso.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Espelhamento do iPhone") {
                Text("Abra a Central de Controle do iPhone, toque em Espelhar a Tela e verifique se sua central aparece. O espelhamento próprio ainda não está implementado. A cena nativa de IPTV depende do entitlement oficial de vídeo do CarPlay.")
            }
            Section("Build 0.0.3") {
                Text("Sem anúncios ou assinaturas. Utiliza APIs públicas. Reproduza vídeos apenas com o veículo estacionado.")
            }
        }.navigationTitle("Conectar")
    }
}
struct TVView: View {
    @State private var address = ""
    @State private var channels: [Channel] = ChannelLibrary.load()
    @State private var search = ""
    @State private var message = ""
    @State private var loading = false
    @State private var importer = false
    @State private var current: Channel?
    var body: some View {
        List {
            Section("Sua lista IPTV") {
                TextField("https://…/lista.m3u", text: $address).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Carregar lista M3U") { Task { await load() } }.disabled(loading)
                Button("Abrir arquivo M3U") { importer = true }
                Button("Reproduzir URL diretamente") {
                    if let u = validURL { current = Channel(title: "Vídeo", url: u); message = "" }
                    else { message = "Informe uma URL HTTP ou HTTPS válida." }
                }
                if loading { ProgressView() }
                if !message.isEmpty { Text(message).font(.footnote).foregroundStyle(.secondary) }
            }
            Section("Canais (\(channels.count))") {
                ForEach(channels.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) }) { channel in
                    Button { current = channel } label: { Label(channel.title, systemImage: "play.circle") }
                }
            }
        }
        .navigationTitle("IPTV")
        .searchable(text: $search, prompt: "Buscar canal")
        .fileImporter(isPresented: $importer, allowedContentTypes: [.item]) { result in
            do {
                let url = try result.get()
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                try importData(data, base: nil)
            } catch { message = "Não foi possível importar: \(error.localizedDescription)" }
        }
        .sheet(item: $current) { channel in NavigationStack { PlayerView(channel: channel) } }
    }
    private var validURL: URL? {
        guard let url = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)), let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme), url.host != nil else { return nil }
        return url
    }
    @MainActor private func load() async {
        guard let url = validURL else { message = "Informe uma URL válida."; return }
        loading = true; defer { loading = false }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { throw URLError(.badServerResponse) }
            try importData(data, base: response.url ?? url)
        } catch { message = "Falha ao carregar. Verifique a URL e a conexão. \(error.localizedDescription)" }
    }
    private func importData(_ data: Data, base: URL?) throws {
        guard let content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { throw URLError(.cannotDecodeContentData) }
        let parsed = Playlist.parse(content, base: base)
        try ChannelLibrary.save(parsed)
        channels = parsed
        message = channels.isEmpty ? "Nenhum canal encontrado." : "\(channels.count) canais carregados."
    }
}
struct PlayerView: View {
    let channel: Channel
    @State private var player: AVPlayer
    @Environment(\.dismiss) private var dismiss
    init(channel: Channel) {
        self.channel = channel
        let p = AVPlayer(url: channel.url)
        p.allowsExternalPlayback = true
        _player = State(initialValue: p)
    }
    var body: some View {
        VStack {
            VideoPlayer(player: player).frame(minHeight: 220)
            HStack { Text("Saída AirPlay"); RoutePicker().frame(width: 50, height: 50) }
            Text("Use apenas conteúdo autorizado. Formatos e destinos dependem do AVPlayer e da central.").font(.footnote).foregroundStyle(.secondary)
            Spacer()
        }
        .padding().navigationTitle(channel.title).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fechar") { dismiss() } } }
        .onAppear { try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback); try? AVAudioSession.sharedInstance().setActive(true); player.play() }
        .onDisappear { player.pause() }
    }
}
final class BrowserModel: NSObject, ObservableObject, WKNavigationDelegate {
    let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
    @Published var error = ""
    @Published var mediaStatus = ""
    override init() { super.init(); web.navigationDelegate = self; web.allowsBackForwardNavigationGestures = true }
    func go(_ address: String) {
        let raw = address.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = raw.contains("://") ? raw : "https://" + raw
        guard let url = URL(string: normalized), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme), url.host != nil else { error = "Endereço inválido."; return }
        error = ""; web.load(URLRequest(url: url))
    }
    func saveVideo() {
        web.evaluateJavaScript("Array.from(document.querySelectorAll('video,video source')).map(v=>v.currentSrc||v.src).find(s=>/^https?:/.test(s))||''") { [weak self] result, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let candidate = (result as? String).flatMap(URL.init(string:)) ?? self.web.url
                guard let url = candidate, ["https","http"].contains(url.scheme ?? ""),
                      ["m3u8","mp4","mov","m4v"].contains(url.pathExtension.lowercased()) || ((result as? String)?.hasPrefix("http") == true) else {
                    self.mediaStatus = "Nenhum vídeo direto compatível encontrado. DRM, blob e páginas sem mídia acessível não são suportados."
                    return
                }
                do {
                    try BrowserMediaLibrary.add(Channel(title: self.web.title ?? "Vídeo web", url: url))
                    self.mediaStatus = "Vídeo adicionado à lista do CarPlay."
                } catch { self.mediaStatus = error.localizedDescription }
            }
        }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { self.error = error.localizedDescription }
}
struct BrowserSurface: UIViewRepresentable {
    let web: WKWebView
    func makeUIView(context: Context) -> WKWebView { web }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
struct BrowserView: View {
    @StateObject private var model = BrowserModel()
    @State private var address = "https://www.apple.com"
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Endereço do site", text: $address).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(.roundedBorder).onSubmit { model.go(address) }
                Button("Ir") { model.go(address) }.buttonStyle(.borderedProminent)
            }.padding(.horizontal)
            HStack(spacing: 24) {
                Button { model.web.goBack() } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Voltar")
                Button { model.web.goForward() } label: { Image(systemName: "chevron.right") }.accessibilityLabel("Avançar")
                Button { model.web.reload() } label: { Image(systemName: "arrow.clockwise") }.accessibilityLabel("Recarregar")
                Spacer(); RoutePicker().frame(width: 44, height: 44)
            }.padding(.horizontal)
            if !model.error.isEmpty { Text(model.error).font(.footnote).foregroundStyle(.secondary) }
            Button("Adicionar vídeo ao CarPlay") { model.saveVideo() }.buttonStyle(.bordered)
            if !model.mediaStatus.isEmpty { Text(model.mediaStatus).font(.footnote).foregroundStyle(.secondary) }
            BrowserSurface(web: model.web)
        }.navigationTitle("Navegador").navigationBarTitleDisplayMode(.inline)
        .onAppear { if model.web.url == nil { model.go(address) } }
    }
}
