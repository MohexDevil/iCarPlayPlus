import SwiftUI
import ReplayKit
import AVKit
struct BroadcastPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let view = RPSystemBroadcastPickerView(frame: .zero)
        view.preferredExtension = (Bundle.main.bundleIdentifier ?? "org.icarplayplus.app") + ".MirrorBroadcast"
        view.showsMicrophoneButton = false
        return view
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
struct MirrorView: View {
    @State private var available = MirrorStorage.directory != nil
    var body: some View {
        List {
            Section("Espelhamento — experimental") {
                Text("Com o veículo estacionado, inicie a transmissão pelo botão do sistema. Depois selecione Espelhamento na lista do CarPlay autorizado.")
                HStack { Label("Iniciar transmissão de tela", systemImage: "record.circle"); Spacer(); BroadcastPicker().frame(width: 60, height: 50) }
                Text("Para transmitir o navegador ou outro app, deixe a transmissão ativa e abra-o no iPhone. O vídeo é experimental, sem áudio capturado e com atraso de HLS. Conteúdo protegido pode ficar preto.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Diagnóstico") {
                Text(available ? "App Group disponível" : "App Group indisponível nesta assinatura. O espelhamento necessita de autorização de App Group no aplicativo e na extensão.")
                Button("Verificar novamente") { available = MirrorStorage.directory != nil }
                Text("Pare a transmissão pelo indicador de gravação do sistema. Nenhum vídeo é enviado a servidor externo. O CarPlay controla a disponibilidade de vídeo.")
            }
        }.navigationTitle("Espelhar")
    }
}
