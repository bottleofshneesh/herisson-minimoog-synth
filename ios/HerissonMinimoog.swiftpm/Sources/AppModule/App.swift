import AVFoundation
import CoreMIDI
import SwiftUI
import WebKit

/// The one and only synth lives in `web/index.html` and is deployed to
/// GitHub Pages. This iPad shell deliberately contains no second synth:
/// it loads the current Pages build and forwards CoreMIDI events into the
/// same JavaScript MIDI handler that Web MIDI uses on desktop browsers.
private let synthURL = URL(string: "https://bottleofshneesh.github.io/herisson-minimoog-synth/")!

@main
struct HerissonMinimoogApp: App {
    @StateObject private var midi = MIDIBridge()

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(midi: midi)
        }
    }
}

struct ContentView: View {
    @ObservedObject var midi: MIDIBridge
    @State private var reloadToken = UUID()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Circle()
                    .fill(midi.sourceNames.isEmpty ? Color.orange : Color.green)
                    .frame(width: 10, height: 10)
                Text(midi.statusText)
                    .font(.footnote)
                    .lineLimit(1)
                Spacer()
                Button("Neu laden") {
                    reloadToken = UUID()
                }
                .font(.footnote.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color.black.opacity(0.92))
            .foregroundStyle(.white)

            SynthWebView(midi: midi, reloadToken: reloadToken)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .background(Color.black)
        .onAppear { midi.start() }
    }
}

struct SynthWebView: UIViewRepresentable {
    @ObservedObject var midi: MIDIBridge
    let reloadToken: UUID

    func makeCoordinator() -> Coordinator {
        Coordinator(midi: midi)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        // Tell the web synth before its own scripts run that native
        // CoreMIDI is available, so it does not show the Safari warning.
        let bridgeScript = WKUserScript(
            source: "window.__herissonNativeMidi = true;",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
        configuration.userContentController.addUserScript(bridgeScript)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        midi.webView = webView
        context.coordinator.loadLatest(in: webView)
        context.coordinator.lastReloadToken = reloadToken
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        midi.webView = webView
        if context.coordinator.lastReloadToken != reloadToken {
            context.coordinator.lastReloadToken = reloadToken
            context.coordinator.loadLatest(in: webView)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let midi: MIDIBridge
        var lastReloadToken: UUID?
        private var triedCacheFallback = false

        init(midi: MIDIBridge) {
            self.midi = midi
        }

        func loadLatest(in webView: WKWebView) {
            triedCacheFallback = false
            var request = URLRequest(url: synthURL)
            // Auto-update first: every launch/reload asks Pages for the
            // newest synth build instead of silently keeping an old copy.
            request.cachePolicy = .reloadIgnoringLocalCacheData
            webView.load(request)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            webView.evaluateJavaScript(
                "window.__minimoogMidi && window.__minimoogMidi.nativeReady && window.__minimoogMidi.nativeReady();"
            )
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            loadCachedCopyIfPossible(in: webView)
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation!,
            withError error: Error
        ) {
            loadCachedCopyIfPossible(in: webView)
        }

        private func loadCachedCopyIfPossible(in webView: WKWebView) {
            guard !triedCacheFallback else { return }
            triedCacheFallback = true
            var request = URLRequest(url: synthURL)
            request.cachePolicy = .returnCacheDataDontLoad
            webView.load(request)
        }
    }
}

final class MIDIBridge: ObservableObject {
    @Published private(set) var sourceNames: [String] = []
    @Published private(set) var lastEventText = "Noch keine Note"

    weak var webView: WKWebView?

    private var client = MIDIClientRef()
    private var inputPort = MIDIPortRef()
    private var connectedSources: Set<MIDIEndpointRef> = []
    private var started = false

    var statusText: String {
        if sourceNames.isEmpty {
            return "MIDI: kein Gerät gefunden — DP201 an, Kabel steckt?"
        }
        return "MIDI: \(sourceNames.joined(separator: " · ")) — \(lastEventText)"
    }

    func start() {
        guard !started else {
            refreshSources()
            return
        }
        started = true

        let clientStatus = MIDIClientCreateWithBlock(
            "Hérisson Minimoog" as CFString,
            &client
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.refreshSources()
            }
        }
        guard clientStatus == noErr else {
            lastEventText = "CoreMIDI-Client Fehler \(clientStatus)"
            return
        }

        let portStatus = MIDIInputPortCreateWithProtocol(
            client,
            "DP201 Input" as CFString,
            ._1_0,
            &inputPort
        ) { [weak self] eventList, _ in
            self?.receive(eventList)
        }
        guard portStatus == noErr else {
            lastEventText = "CoreMIDI-Port Fehler \(portStatus)"
            return
        }

        refreshSources()
    }

    private func refreshSources() {
        guard inputPort != 0 else { return }

        var currentSources: Set<MIDIEndpointRef> = []
        for index in 0..<MIDIGetNumberOfSources() {
            let source = MIDIGetSource(index)
            if source != 0 {
                currentSources.insert(source)
            }
        }

        for source in connectedSources.subtracting(currentSources) {
            MIDIPortDisconnectSource(inputPort, source)
        }
        for source in currentSources.subtracting(connectedSources) {
            MIDIPortConnectSource(inputPort, source, nil)
        }
        connectedSources = currentSources
        sourceNames = currentSources.map(displayName).sorted()

        if currentSources.isEmpty {
            // Never leave notes hanging when the cable disappears.
            sendToSynth([0xB0, 123, 0])
        }
    }

    private func displayName(for endpoint: MIDIEndpointRef) -> String {
        var unmanagedName: Unmanaged<CFString>?
        let status = MIDIObjectGetStringProperty(
            endpoint,
            kMIDIPropertyDisplayName,
            &unmanagedName
        )
        if status == noErr, let name = unmanagedName?.takeRetainedValue() {
            return name as String
        }
        return "MIDI-Gerät"
    }

    private func receive(_ eventList: UnsafePointer<MIDIEventList>) {
        var packet = eventList.pointee.packet
        for _ in 0..<Int(eventList.pointee.numPackets) {
            let wordCount = Int(packet.wordCount)
            let words = packet.words
            for index in 0..<wordCount {
                let word = withUnsafeBytes(of: words) { rawBuffer in
                    rawBuffer.load(fromByteOffset: index * MemoryLayout<UInt32>.size, as: UInt32.self)
                }
                // UMP message type 2 = MIDI 1.0 channel voice message:
                // [type/group][status][data1][data2].
                guard (word >> 28) == 2 else { continue }
                let status = UInt8((word >> 16) & 0xFF)
                let data1 = UInt8((word >> 8) & 0xFF)
                let data2 = UInt8(word & 0xFF)
                sendToSynth([status, data1, data2])
            }
            packet = MIDIEventPacketNext(&packet).pointee
        }
    }

    private func sendToSynth(_ bytes: [UInt8]) {
        guard bytes.count == 3 else { return }
        let status = bytes[0]
        let data1 = bytes[1]
        let data2 = bytes[2]

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch status & 0xF0 {
            case 0x90 where data2 > 0:
                self.lastEventText = "Note \(data1), Velocity \(data2)"
            case 0x80, 0x90:
                self.lastEventText = "Note \(data1) losgelassen"
            case 0xB0 where data1 == 64:
                self.lastEventText = data2 >= 64 ? "Sustain unten" : "Sustain losgelassen"
            case 0xB0 where data1 == 1:
                self.lastEventText = "Mod-Wheel \(data2)"
            case 0xB0 where data1 == 74:
                self.lastEventText = "Cutoff CC74: \(data2)"
            case 0xE0:
                self.lastEventText = "Pitch-Bend"
            default:
                break
            }
            self.webView?.evaluateJavaScript(
                "window.__minimoogMidi && window.__minimoogMidi.handle([\(status), \(data1), \(data2)]);"
            )
        }
    }
}
