import UIKit
import CarPlay
import AVFoundation
import MediaPlayer

// The system controls the video presentation and driving restrictions.
// No private scene roles, entitlement overrides or manual vehicle-state assumptions.
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate, CPSessionConfigurationDelegate {
    private var controller: CPInterfaceController?
    private var root: CPListTemplate?
    private var configuration: CPSessionConfiguration?
    private var observer: NSObjectProtocol?
    private var player: AVPlayer?
    private let mirrorServer = MirrorHTTPServer()
    private var commands: [(MPRemoteCommand, Any)] = []

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        controller = interfaceController
        configuration = CPSessionConfiguration(delegate: self)
        let list = CPListTemplate(title: "IPTV", sections: sections())
        root = list
        interfaceController.setRootTemplate(list, animated: false, completion: nil)
        observer = NotificationCenter.default.addObserver(forName: ChannelLibrary.changed, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.root?.updateSections(self.sections())
            }
        }
        let center = MPRemoteCommandCenter.shared()
        let play = center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player?.play(); self?.updateRate(1) }
            return .success
        }
        let pause = center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player?.pause(); self?.updateRate(0) }
            return .success
        }
        commands = [(center.playCommand, play), (center.pauseCommand, pause)]
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        for (command, target) in commands { command.removeTarget(target) }
        commands.removeAll()
        player?.pause()
        mirrorServer.stop()
        player = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        root = nil
        controller = nil
        configuration = nil
    }

    private func sections() -> [CPListSection] {
        let channels = ChannelLibrary.load()
        guard #available(iOS 27.0, *), configuration?.supportsVideoPlayback == true else {
            let row = CPListItem(text: "Vídeo indisponível", detailText: "Esta sessão não oferece vídeo CarPlay.")
            row.isEnabled = false
            return [CPListSection(items: [row])]
        }
        let mirror = CPListItem(text: "Espelhamento de tela (experimental)", detailText: "Inicie a transmissão no iPhone antes de selecionar")
        mirror.playbackConfiguration = CPPlaybackConfiguration(preferredPresentation: .video, playbackAction: .play, elapsedTime: .invalid, duration: .indefinite)
        mirror.handler = { [weak self] _, completion in
            self?.startMirror()
            completion()
        }
        let links = BrowserMediaLibrary.load()
        let browserRows = links.prefix(8).map { channel -> CPListItem in
            let row = CPListItem(text: channel.title, detailText: "Vídeo do navegador")
            row.playbackConfiguration = CPPlaybackConfiguration(preferredPresentation: .video, playbackAction: .play, elapsedTime: .invalid, duration: .indefinite)
            row.handler = { [weak self] _, completion in self?.start(channel); completion() }
            return row
        }
        let rows = channels.prefix(max(0, CPListTemplate.maximumItemCount - browserRows.count - 1)).map { channel -> CPListItem in
            let row = CPListItem(text: channel.title, detailText: "IPTV")
            row.playbackConfiguration = CPPlaybackConfiguration(preferredPresentation: .video, playbackAction: .play, elapsedTime: .invalid, duration: .indefinite)
            row.handler = { [weak self] _, completion in
                self?.start(channel)
                completion()
            }
            return row
        }
        return [CPListSection(items: [mirror]), CPListSection(items: browserRows + rows)]
    }

    private func startMirror() {
        guard #available(iOS 27.0, *), configuration?.supportsVideoPlayback == true else { return }
        guard let url = mirrorServer.start() else {
            let alert = CPAlertTemplate(titleVariants: ["Inicie o espelhamento no iPhone primeiro."], actions: [CPAlertAction(title: "OK", style: .default, handler: { [weak self] _ in self?.controller?.dismissTemplate(animated: true, completion: nil) })])
            controller?.presentTemplate(alert, animated: true, completion: nil)
            return
        }
        start(Channel(title: "Tela do iPhone", url: url))
    }

    private func start(_ channel: Channel) {
        guard #available(iOS 27.0, *), configuration?.supportsVideoPlayback == true else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { return }
        player?.pause()
        let next = AVPlayer(url: channel.url)
        next.allowsExternalPlayback = true
        player = next
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: channel.title,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0
        ]
        next.play()
    }

    private func updateRate(_ rate: Double) {
        guard var info = MPNowPlayingInfoCenter.default().nowPlayingInfo else { return }
        info[MPNowPlayingInfoPropertyPlaybackRate] = rate
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
