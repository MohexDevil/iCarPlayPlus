import ReplayKit
import AVFoundation
import UniformTypeIdentifiers
import CoreMedia

// Video-only experimental HLS producer, limited to a rolling local buffer.
final class SampleHandler: RPBroadcastSampleHandler, AVAssetWriterDelegate {
    private let queue = DispatchQueue(label: "icarplayplus.broadcast")
    private var writer: AVAssetWriter?
    private var input: AVAssetWriterInput?
    private var directory: URL?
    private var token = UUID().uuidString
    private var sequence = 0
    private var segments: [(Int, Double)] = []
    private var running = false
    private var lastPTS: CMTime = .invalid
    private var failed = false

    override func broadcastStarted(withSetupInfo setupInfo: [String : NSObject]?) {
        queue.sync {
            guard let folder = MirrorStorage.directory else {
                fail("App Group não autorizado."); return
            }
            do {
                try? FileManager.default.removeItem(at: folder)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                directory = folder
                running = true
            } catch { fail(error.localizedDescription) }
        }
    }
    override func broadcastPaused() { queue.sync { running = false; clearActive() } }
    override func broadcastResumed() { queue.sync { running = !failed; if segments.count >= 3 { publish() } } }
    override func broadcastFinished() {
        queue.sync {
            running = false
            clearActive()
            input?.markAsFinished()
            writer?.cancelWriting()
            writer = nil
            if let directory { try? FileManager.default.removeItem(at: directory) }
        }
    }
    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, CMSampleBufferDataIsReady(sampleBuffer) else { return }
        queue.sync {
            guard running, !failed, let image = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            if lastPTS.isValid, CMTimeGetSeconds(CMTimeSubtract(pts, lastPTS)) < 1.0/30.0 { return }
            if writer == nil {
                let width = CVPixelBufferGetWidth(image), height = CVPixelBufferGetHeight(image)
                let scale = min(1.0, 960.0 / Double(max(width,height)))
                let w = max(2, Int(Double(width)*scale)/2*2), h = max(2, Int(Double(height)*scale)/2*2)
                do {
                    let asset = AVAssetWriter(contentType: .mpeg4Movie)
                    asset.outputFileTypeProfile = .mpeg4AppleHLS
                    asset.preferredOutputSegmentInterval = CMTime(seconds: 1, preferredTimescale: 600)
                    asset.initialSegmentStartTime = pts
                    asset.delegate = self
                    let settings: [String: Any] = [
                        AVVideoCodecKey: AVVideoCodecType.h264,
                        AVVideoWidthKey: w, AVVideoHeightKey: h,
                        AVVideoCompressionPropertiesKey: [
                            AVVideoAverageBitRateKey: 1_500_000,
                            AVVideoExpectedSourceFrameRateKey: 30,
                            AVVideoMaxKeyFrameIntervalKey: 30,
                            AVVideoAllowFrameReorderingKey: false
                        ]
                    ]
                    let stream = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
                    stream.expectsMediaDataInRealTime = true
                    guard asset.canAdd(stream) else { fail("Codificador indisponível."); return }
                    asset.add(stream)
                    guard asset.startWriting() else { fail(asset.error?.localizedDescription ?? "Falha ao iniciar vídeo."); return }
                    asset.startSession(atSourceTime: pts)
                    writer = asset; input = stream
                }
            }
            guard let input, input.isReadyForMoreMediaData else { return }
            if input.append(sampleBuffer) { lastPTS = pts }
            else if writer?.status == .failed { fail(writer?.error?.localizedDescription ?? "Falha de codificação.") }
        }
    }
    func assetWriter(_ writer: AVAssetWriter, didOutputSegmentData segmentData: Data, segmentType: AVAssetSegmentType, segmentReport: AVAssetSegmentReport?) {
        queue.async { [weak self] in
            guard let self, self.running, let directory = self.directory else { return }
            do {
                if segmentType == .initialization {
                    try segmentData.write(to: directory.appendingPathComponent("init.mp4"), options: .atomic)
                } else {
                    let duration = segmentReport?.trackReports.first.map { CMTimeGetSeconds($0.duration) } ?? 1
                    let safeDuration = duration.isFinite && duration > 0 ? duration : 1
                    let n = self.sequence; self.sequence += 1
                    try segmentData.write(to: directory.appendingPathComponent("seg\(n).m4s"), options: .atomic)
                    self.segments.append((n,safeDuration))
                    if self.segments.count > 8 {
                        let old = self.segments.removeFirst()
                        try? FileManager.default.removeItem(at: directory.appendingPathComponent("seg\(old.0).m4s"))
                    }
                    if self.segments.count >= 3 { self.publish() }
                }
            } catch { self.fail(error.localizedDescription) }
        }
    }
    private func publish() {
        guard running, let directory, let first = segments.first else { return }
        let maxDuration = max(1, Int(ceil(segments.map { $0.1 }.max() ?? 1)))
        var manifest = "#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:\(maxDuration)\n#EXT-X-MEDIA-SEQUENCE:\(first.0)\n#EXT-X-INDEPENDENT-SEGMENTS\n#EXT-X-MAP:URI=\"init.mp4\"\n"
        for (n,duration) in segments { manifest += "#EXTINF:\(String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), duration)),\nseg\(n).m4s\n" }
        do {
            try Data(manifest.utf8).write(to: directory.appendingPathComponent("live.m3u8"), options: .atomic)
            try Data(token.utf8).write(to: directory.appendingPathComponent("active"), options: .atomic)
        } catch { fail(error.localizedDescription) }
    }
    private func clearActive() {
        if let directory { try? FileManager.default.removeItem(at: directory.appendingPathComponent("active")) }
    }
    private func fail(_ message: String) {
        guard !failed else { return }
        failed = true; running = false; clearActive()
        finishBroadcastWithError(NSError(domain: "iCarPlayPlus.Mirror", code: 1, userInfo: [NSLocalizedDescriptionKey: message]))
    }
}
