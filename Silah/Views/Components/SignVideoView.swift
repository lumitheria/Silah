import SwiftUI
import AVFoundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins

/// فيديوهات الإشارة من قاموس لغة الإشارة السعودية (sshi.sa) بتصريح رسمي
enum SignVideos {
    /// كل بطاقة أساسية ← الفيديوهات اللي تنعرض لها (بالترتيب)
    static func names(for symbol: String) -> [String] {
        switch symbol {
        case "ear.trianglebadge.exclamationmark": ["word_deaf"]
        case "figure.dress.line.vertical.figure": ["sign_bathroom"]
        case "moon.stars": ["word_where", "word_prayer"]
        case "mappin.and.ellipse": ["sign_place"]
        case "clock.badge.questionmark": ["word_wait"]
        case "exclamationmark.bubble": ["word_help"]
        default: []
        }
    }

    static func url(_ name: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: "mp4")
            ?? Bundle.main.url(forResource: name, withExtension: nil)
    }
}

/// يشغّل فيديوهات الإشارة ورا بعض بدون صوت، ويشيل الخلفية ويحط بدالها لون صِلة
struct SignVideoView: UIViewRepresentable {
    let names: [String]
    var background: Color = Theme.card

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        let traits = UITraitCollection(userInterfaceStyle:
            context.environment.colorScheme == .dark ? .dark : .light)
        let color = CIColor(color: UIColor(background).resolvedColor(with: traits))
        view.backgroundColor = UIColor(background)
        view.play(urls: names.compactMap(SignVideos.url), background: color)
        return view
    }

    func updateUIView(_ uiView: PlayerView, context: Context) {}

    static func dismantleUIView(_ uiView: PlayerView, coordinator: ()) {
        uiView.stop()
    }

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        private let player = AVPlayer()
        private var urls: [URL] = []
        private var index = 0
        private var backdrop = CIColor.white
        private var observer: NSObjectProtocol?

        func play(urls: [URL], background: CIColor) {
            self.urls = urls
            self.backdrop = background
            guard !urls.isEmpty else { return }
            player.isMuted = true
            playerLayer.player = player
            playerLayer.videoGravity = .resizeAspect
            observer = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
            ) { [weak self] note in
                let item = note.object as AnyObject?
                MainActor.assumeIsolated {
                    guard let self, item === self.player.currentItem else { return }
                    self.index = (self.index + 1) % self.urls.count
                    self.load()
                }
            }
            load()
        }

        private func load() {
            let asset = AVURLAsset(url: urls[index])
            let item = AVPlayerItem(asset: asset)
            item.videoComposition = Self.removeBackground(of: asset, color: backdrop)
            player.replaceCurrentItem(with: item)
            player.play()
        }

        /// يفصل الشخص عن الخلفية في كل لقطة (Person Segmentation من أبل)
        nonisolated private static func removeBackground(of asset: AVAsset, color: CIColor) -> AVVideoComposition {
            let backdrop = CIImage(color: color)
            return AVMutableVideoComposition(asset: asset) { request in
                let source = request.sourceImage
                let segmentation = VNGeneratePersonSegmentationRequest()
                segmentation.qualityLevel = .accurate
                segmentation.outputPixelFormat = kCVPixelFormatType_OneComponent8
                try? VNImageRequestHandler(ciImage: source).perform([segmentation])
                guard let buffer = segmentation.results?.first?.pixelBuffer else {
                    request.finish(with: source, context: nil)
                    return
                }
                let mask = CIImage(cvPixelBuffer: buffer)
                let scaled = mask.transformed(by: CGAffineTransform(
                    scaleX: source.extent.width / mask.extent.width,
                    y: source.extent.height / mask.extent.height))
                let blend = CIFilter.blendWithMask()
                blend.inputImage = source
                blend.backgroundImage = backdrop.cropped(to: source.extent)
                blend.maskImage = scaled
                    .applyingFilter("CIMorphologyMaximum", parameters: [kCIInputRadiusKey: 20])
                    .applyingGaussianBlur(sigma: 3)
                    .cropped(to: source.extent)
                request.finish(with: blend.outputImage ?? source, context: nil)
            }
        }

        func stop() {
            player.pause()
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }
}
