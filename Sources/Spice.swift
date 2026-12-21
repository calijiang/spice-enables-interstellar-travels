import Cocoa
import SwiftUI

final class WriterState: ObservableObject {
    @Published var text = UserDefaults.standard.string(forKey: "draft") ?? "" {
        didSet { UserDefaults.standard.set(text, forKey: "draft") }
    }
    @Published var writing = false
    @Published var arrived = false
    let start = Date()
    let skySeed = Double.random(in: 1...10000)
    var fileURL: URL?
    func save(asCopy: Bool = false) {
        if let url = fileURL, !asCopy { write(url); return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "Untitled.txt"
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url { write(url) }
    }
    private func write(_ url: URL) {
        do { try text.write(to: url, atomically: true, encoding: .utf8); fileURL = url }
        catch { NSAlert(error: error).runModal() }
    }
}

struct SkySchedule: TimelineSchedule {
    let start: Date
    let seed: Double
    let still: Bool

    func eventStart(_ slot: Double) -> Double {
        let n = sin(seed + slot * 73.9) * 43758.5453
        return slot * 120 + 12 + (n - floor(n)) * 66
    }

    func entries(from date: Date, mode: TimelineScheduleMode) -> AnySequence<Date> {
        AnySequence {
            var next: Date? = date
            return AnyIterator<Date> {
                guard let frame = next else { return nil }
                guard !still else { next = nil; return frame }
                let t = frame.timeIntervalSince(start)
                let slot = floor((t + 30) / 120)
                let event = eventStart(slot)
                // Skip directly to the next event, with a final frame to clear trails.
                if t < 1.65 || (t >= event - 0.000001 && t < event + 3.25) {
                    next = frame.addingTimeInterval(1.0 / 30)
                } else {
                    next = start.addingTimeInterval(t < event ? event : eventStart(slot + 1))
                }
                return frame
            }
        }
    }
}

struct StarField: View {
    let start: Date
    let skySeed: Double
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        let schedule = SkySchedule(start: start, seed: skySeed, still: reduceMotion)
        return TimelineView(schedule) { timeline in
            Canvas { context, size in
                let elapsed = timeline.date.timeIntervalSince(start)
                let warp = reduceMotion ? 0 : max(0, 1 - elapsed / 1.65)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                for i in 0..<680 {
                    let seed = Double(i)
                    let u = fract(sin(seed * 127.1 + 4) * 43758.5453)
                    let v = fract(sin(seed * 311.7 + 8) * 19642.349)
                    let depth = fract(sin(seed * 74.7 + 2) * 29831.13)
                    let x = u * size.width
                    let y = v * size.height
                    let point = CGPoint(x: x, y: y)
                    let radius = 0.45 + depth * 0.85
                    let color = Color(red: 0.70 + depth * 0.28, green: 0.80 + depth * 0.18, blue: 1)
                    if warp > 0 {
                        let scale = 1 + warp * 2.6
                        let head = CGPoint(x: center.x + (x-center.x)*scale, y: center.y + (y-center.y)*scale)
                        let tail = CGPoint(x: center.x + (head.x-center.x)*(1-warp*0.42), y: center.y + (head.y-center.y)*(1-warp*0.42))
                        var line = Path(); line.move(to: tail); line.addLine(to: head)
                        context.stroke(line, with: .color(color.opacity(0.35 + depth*0.5)), lineWidth: radius)
                    } else {
                        context.fill(Path(ellipseIn: CGRect(x: point.x, y: point.y, width: radius, height: radius)), with: .color(color.opacity(0.26 + depth*0.55)))
                    }
                }
                if !reduceMotion { meteors(&context, size, elapsed, schedule) }
            }
        }.background(Color(red: 0.006, green: 0.009, blue: 0.023))
    }
    // One jittered event per two-minute interval, stable across editor redraws.
    func meteors(_ context: inout GraphicsContext, _ size: CGSize, _ elapsed: Double, _ schedule: SkySchedule) {
        let slot = floor((elapsed + 30) / 120)
        func random(_ index: Double) -> Double {
            fract(sin(skySeed + slot * 73.9 + index * 17.3) * 43758.5453)
        }
        let age = elapsed - schedule.eventStart(slot)
        guard age >= 0, age < 3.25 else { return }
        let count = random(1) < 0.3 ? (random(2) < 0.5 ? 2 : 3) : 1
        let direction = random(3) < 0.5 ? -1.0 : 1.0
        for i in 0..<count {
            let k = Double(i) * 8 + 4
            let t = (age - Double(i) * (0.45 + random(k) * 0.55)) / (0.7 + random(k+1) * 0.55)
            guard t > 0, t < 1 else { continue }
            let dx = direction * size.width * (0.14 + random(k+2) * 0.16)
            let dy = abs(dx) * (0.3 + random(k+3) * 0.45)
            let x = size.width * (0.17 + random(k+4) * 0.66) + dx * (t - 0.5)
            let y = size.height * (0.05 + random(k+5) * 0.59) + dy * t
            let head = CGPoint(x: x, y: y)
            let tail = CGPoint(x: x - dx * 0.34, y: y - dy * 0.34)
            let light = Color.white.opacity(0.76 * sin(.pi * t))
            var path = Path()
            path.move(to: tail)
            path.addLine(to: head)
            let fade = Gradient(colors: [.clear, light])
            context.stroke(path, with: .linearGradient(fade, startPoint: tail, endPoint: head), lineWidth: 1.1)
            context.fill(Path(ellipseIn: CGRect(x: x-1, y: y-1, width: 2, height: 2)), with: .color(light))
        }
    }
    func fract(_ x: Double) -> Double { x - floor(x) }
}

struct Editor: NSViewRepresentable {
    @ObservedObject var state: WriterState
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        let text = WritingTextView()
        text.onTyping = { state.writing = true }
        text.delegate = context.coordinator
        text.string = state.text
        text.isRichText = false
        text.drawsBackground = false
        text.textColor = NSColor(white: 0.91, alpha: 1)
        text.insertionPointColor = .white
        text.font = NSFont(name: "Literata18pt-Regular", size: 18)
            ?? NSFont(name: "NotoSerif-Regular", size: 18)
            ?? NSFont(name: "LiberationSerif", size: 18)
            ?? NSFont(name: "Charter", size: 18)
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = 26
        paragraph.maximumLineHeight = 26
        text.defaultParagraphStyle = paragraph
        text.textStorage?.addAttribute(.paragraphStyle, value: paragraph,
                                       range: NSRange(location: 0, length: text.string.utf16.count))
        text.typingAttributes[.paragraphStyle] = paragraph
        text.textContainerInset = NSSize(width: 20, height: 24)
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true
        text.textContainer?.containerSize = NSSize(width: 680, height: CGFloat.greatestFiniteMagnitude)
        scroll.documentView = text
        return scroll
    }
    func updateNSView(_ view: NSScrollView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(state) }
    final class Coordinator: NSObject, NSTextViewDelegate {
        let state: WriterState
        init(_ state: WriterState) { self.state = state }
        func textDidChange(_ notification: Notification) {
            if let text = notification.object as? NSTextView { state.text = text.string }
        }
    }
}
final class WritingTextView: NSTextView {
    var onTyping: (() -> Void)?
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            NotificationCenter.default.post(name: Notification.Name("showControls"), object: nil)
            return
        }
        onTyping?()
        super.keyDown(with: event)
    }
}

struct ContentView: View {
    @ObservedObject var state: WriterState
    var body: some View {
        GeometryReader { geo in
            ZStack {
                StarField(start: state.start, skySeed: state.skySeed)
                RadialGradient(colors: [.black.opacity(0.64), .clear], center: .center, startRadius: 80, endRadius: 600)
                Editor(state: state)
                    .frame(width: min(720, geo.size.width * 0.78), height: geo.size.height * 0.6)
                    .opacity(state.arrived ? 1 : 0)
                VStack {
                    HStack {
                        Text("S P I C E").font(.system(size: 12, weight: .medium))
                        Spacer()
                        Button("Save .txt") { state.save() }
                        Button { NSApp.keyWindow?.toggleFullScreen(nil) } label: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                    }
                    Spacer()
                    Text("Begin writing · ⌘S to save · Esc for controls")
                        .font(.system(size: 11, weight: .medium))
                }
                .fontWeight(.medium).buttonStyle(.plain).foregroundStyle(.white.opacity(0.5)).padding(32)
                .opacity(state.arrived && !state.writing ? 1 : 0)
                .allowsHitTesting(state.arrived && !state.writing)
            }
            .animation(.easeOut(duration: 0.45), value: state.writing)
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("showControls"))) { _ in state.writing = false }
            .task {
                try? await Task.sleep(for: .seconds(1.7))
                withAnimation(.easeIn(duration: 0.7)) { state.arrived = true }
            }
        }.ignoresSafeArea()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let state = WriterState()
    func applicationDidFinishLaunching(_ notification: Notification) {
        if let fontURL = Bundle.main.url(forResource: "Literata_18pt-Regular", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)
        }
        NSApp.setActivationPolicy(.regular)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "Spice"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.collectionBehavior = [.fullScreenPrimary]
        window.contentView = NSHostingView(rootView: ContentView(state: state))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.toggleFullScreen(nil)
        let menu = NSMenu()
        let appMenu = NSMenu(); let appItem = NSMenuItem(); appItem.submenu = appMenu; menu.addItem(appItem)
        appMenu.addItem(withTitle: "Quit Spice", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let file = NSMenu(); let fileItem = NSMenuItem(title: "File", action: nil, keyEquivalent: ""); fileItem.submenu = file; menu.addItem(fileItem)
        let save = file.addItem(withTitle: "Save…", action: #selector(saveDocument), keyEquivalent: "s"); save.target = self
        let saveAs = file.addItem(withTitle: "Save As…", action: #selector(saveAsDocument), keyEquivalent: "S"); saveAs.target = self
        let edit = NSMenu(); let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: ""); editItem.submenu = edit; menu.addItem(editItem)
        for (title, action, key) in [("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        NSApp.mainMenu = menu
    }
    @objc func saveDocument() { state.save() }
    @objc func saveAsDocument() { state.save(asCopy: true) }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
