import SwiftUI
import Combine
#if os(watchOS)
import WatchKit
#elseif os(iOS)
import UIKit
#elseif os(macOS)
import IOKit.pwr_mgt
import AppKit
#endif
import UserNotifications

@main
struct VisualCountdownApp: App {
    @StateObject private var store = TimerStore()
    var body: some Scene {
#if os(macOS)
        MenuBarExtra {
            MacTimerPanel(store: store)
        } label: {
            Image(nsImage: MiniDialIcon.image(fraction: store.timer.fraction, background: NSColor(store.backgroundColor), sector: NSColor(store.sectorColor)))
                .accessibilityLabel("倒计时 \(store.timer.display)")
                .help("剩余 \(store.timer.display) · 点击操作")
                .onAppear {
                    if !UserDefaults.standard.bool(forKey: "colorFloatingWindow.introduced") {
                        UserDefaults.standard.set(true, forKey: "colorFloatingWindow.introduced")
                        DispatchQueue.main.async { FullTimerWindow.shared.show(store: store) }
                    }
                }
        }
        .menuBarExtraStyle(.window)
#else
        WindowGroup { ContentView(store: store) }
#endif
    }
}

#if os(macOS)
final class FloatingCountdownWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class FullTimerWindow: ObservableObject {
    static let shared = FullTimerWindow()
    @Published private(set) var compact = false
    private var window: NSWindow?
    private var phaseSubscription: AnyCancellable?
    func show(store: TimerStore) {
        if window == nil {
            let controller = NSHostingController(rootView: FullTimerContent(store: store))
            let panel = FloatingCountdownWindow(contentViewController: controller)
            panel.title = "可视倒计时"
            panel.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            panel.setContentSize(NSSize(width: 360, height: 460))
            panel.contentMinSize = NSSize(width: 240, height: 330)
            panel.isReleasedWhenClosed = false
            panel.isMovableByWindowBackground = true
            panel.center(); window = panel
            phaseSubscription = store.$timer.map(\.phase).removeDuplicates().sink { [weak self] phase in
                guard phase == .running else { return }
                DispatchQueue.main.async {
                    guard let self, self.window?.isVisible == true else { return }
                    self.setCompact(true)
                }
            }
        }
        setCompact(false)
        NSApplication.shared.activate(ignoringOtherApps: true)
        window?.deminiaturize(nil)
        window?.makeKeyAndOrderFront(nil)
    }
    func setCompact(_ value: Bool) {
        guard let window, compact != value else { return }
        let old = window.frame
        compact = value
        window.contentAspectRatio = NSSize(width: 0, height: 0)
        if value {
            window.styleMask = [.borderless, .resizable]
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.backgroundColor = .clear
            window.isOpaque = false
            window.contentView?.wantsLayer = true
            window.contentView?.layer?.backgroundColor = NSColor.clear.cgColor
            window.hasShadow = true
            window.contentMinSize = NSSize(width: 96, height: 96)
            window.contentMaxSize = NSSize(width: 520, height: 520)
            window.contentAspectRatio = NSSize(width: 1, height: 1)
            window.setFrame(NSRect(x: old.minX, y: old.maxY - 148, width: 148, height: 148), display: true)
        } else {
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.level = .normal
            window.collectionBehavior = []
            window.backgroundColor = .windowBackgroundColor
            window.isOpaque = true
            window.contentMinSize = NSSize(width: 240, height: 330)
            window.contentMaxSize = NSSize(width: 10000, height: 10000)
            window.setFrame(NSRect(x: old.minX, y: old.maxY - 480, width: 360, height: 480), display: true)
        }
    }
    func hide() { window?.orderOut(nil) }
}

struct FullTimerContent: View {
    @ObservedObject var store: TimerStore
    @ObservedObject private var windowMode = FullTimerWindow.shared
    @State private var hovering = false
    var body: some View {
        Group {
            if windowMode.compact {
                Dial(fraction: store.timer.fraction, background: store.backgroundColor, sector: store.sectorColor, backgroundDark: store.backgroundIsDark, sectorDark: store.sectorIsDark)
                    .padding(6)
                    .background(store.backgroundColor, in: Circle())
                    .clipShape(Circle())
                    .overlay(alignment: .bottom) {
                        if hovering {
                            HStack(spacing: 10) {
                                Button { store.toggle() } label: {
                                    Image(systemName: store.timer.phase == .running ? "pause.fill" : "play.fill")
                                }.help(store.timer.phase == .running ? "暂停" : "继续")
                                Button { windowMode.setCompact(false) } label: {
                                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                                }.help("展开完整窗口")
                                Button { windowMode.hide() } label: {
                                    Image(systemName: "minus")
                                }.help("收起到菜单栏")
                            }
                            .font(.system(size: 12)).buttonStyle(.plain)
                            .padding(8).background(.regularMaterial, in: Capsule()).padding(5)
                        }
                    }
                    .onHover { hovering = $0 }
                    .help("剩余 \(store.timer.display) · 拖动移位，边缘缩放")
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Button("悬浮小窗") { windowMode.setCompact(true) }
                        Spacer()
                        Button("收起到菜单栏") { windowMode.hide() }
                    }.buttonStyle(.plain).foregroundStyle(.secondary).padding(10)
                    DialColorControls(store: store).padding(.horizontal, 10)
                    ContentView(store: store)
                }.background(.white).preferredColorScheme(.light)
            }
        }
    }
}

struct MacTimerPanel: View {
    @ObservedObject var store: TimerStore
    @State private var minutes = "25"
    private var adjustable: Bool { store.timer.phase == .ready || store.timer.phase == .finished }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(store.timer.display)
                .font(.system(size: 30, weight: .medium, design: .rounded)).monospacedDigit()
                .frame(maxWidth: .infinity)
            HStack {
                Button(store.timer.phase == .running ? "暂停" : store.timer.phase == .paused ? "继续" : "开始") { store.toggle() }
                    .buttonStyle(.borderedProminent).tint(.red)
                Button("重置") { store.reset(); minutes = String(store.timer.minutes) }
            }.frame(maxWidth: .infinity)
            Divider()
            HStack {
                TextField("1–60", text: $minutes).textFieldStyle(.roundedBorder)
                    .frame(width: 62).disabled(!adjustable)
                    .onSubmit { applyMinutes() }
                Text("分钟")
                Button("设定") { applyMinutes() }
                    .disabled(!adjustable || !validMinutes)
            }
            if !adjustable {
                Text("重新设时间请先重置").font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            Button("打开完整窗口…") { FullTimerWindow.shared.show(store: store) }
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("悬浮小表盘") {
                FullTimerWindow.shared.show(store: store)
                FullTimerWindow.shared.setCompact(true)
            }
            DialColorControls(store: store)
            Button("退出") { NSApplication.shared.terminate(nil) }
                .foregroundStyle(.secondary)
        }
        .padding(16).frame(width: 220)
        .onAppear {
            minutes = String(store.timer.minutes)
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
    }
    private var validMinutes: Bool { Int(minutes).map { (1...60).contains($0) } ?? false }
    private func applyMinutes() {
        guard adjustable, validMinutes, let value = Int(minutes) else { return }
        store.select(value)
    }
}

@MainActor
enum MiniDialIcon {
    static func image(fraction: Double, background: NSColor, sector: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let rect = NSRect(x: 1, y: 1, width: 16, height: 16)
            background.setFill()
            NSBezierPath(ovalIn: rect).fill()
            sector.setFill()
            if fraction >= 1 {
                NSBezierPath(ovalIn: rect).fill()
            } else if fraction > 0 {
                let wedge = NSBezierPath()
                wedge.move(to: NSPoint(x: 9, y: 9))
                wedge.line(to: NSPoint(x: 9, y: 17))
                wedge.appendArc(withCenter: NSPoint(x: 9, y: 9), radius: 8,
                    startAngle: 90, endAngle: 90 - 360 * fraction, clockwise: true)
                wedge.close(); wedge.fill()
            }
            NSColor.labelColor.withAlphaComponent(0.8).setStroke()
            let border = NSBezierPath(ovalIn: rect); border.lineWidth = 0.8; border.stroke()
            return true
        }
        image.isTemplate = false
        return image
    }
}
#endif

#if os(macOS) || os(iOS)
struct DialColorControls: View {
    @ObservedObject var store: TimerStore
    @State private var expanded: Bool
    init(store: TimerStore, initiallyExpanded: Bool = false) {
        self.store = store
        _expanded = State(initialValue: initiallyExpanded)
    }
    var body: some View {
        DisclosureGroup("表盘颜色", isExpanded: $expanded) {
            VStack(spacing: 10) {
                ColorPicker("背景", selection: Binding(get: { store.backgroundColor }, set: {
                    store.backgroundHex = DialPalette.hex($0)
                }), supportsOpacity: false)
                HStack(spacing: 10) {
                    swatch("背景白色", hex: "FFFFFF", background: true)
                    swatch("背景米色", hex: "F3E9D2", background: true)
                    swatch("背景浅蓝", hex: "DBEAFE", background: true)
                    swatch("背景深灰", hex: "242424", background: true)
                }
                ColorPicker("倒计时扇面", selection: Binding(get: { store.sectorColor }, set: {
                    store.sectorHex = DialPalette.hex($0)
                }), supportsOpacity: false)
                HStack(spacing: 10) {
                    swatch("扇面红色", hex: "FF3038", background: false)
                    swatch("扇面蓝色", hex: "2563EB", background: false)
                    swatch("扇面绿色", hex: "168A54", background: false)
                    swatch("扇面橙色", hex: "F59E0B", background: false)
                    swatch("扇面紫色", hex: "8B5CF6", background: false)
                }
                Button("恢复白底红色") { store.backgroundHex = "FFFFFF"; store.sectorHex = "FF3038" }
                    .font(.caption)
            }.padding(.top, 8)
        }
    }
    private func swatch(_ name: String, hex: String, background: Bool) -> some View {
        Button {
            if background { store.backgroundHex = hex } else { store.sectorHex = hex }
        } label: {
            Circle().fill(DialPalette.color(hex))
                .overlay(Circle().stroke(.gray.opacity(0.5), lineWidth: 1))
                .frame(width: 20, height: 20)
        }.buttonStyle(.plain).accessibilityLabel(name).help(name)
#if os(iOS)
        .frame(minWidth: 44, minHeight: 44)
#endif
    }

}

#endif

@MainActor
final class TimerStore: ObservableObject {
    @Published var timer: Countdown
    @Published var notice = ""
    @Published var backgroundHex = UserDefaults.standard.string(forKey: "dial.background") ?? "FFFFFF" {
        didSet { UserDefaults.standard.set(backgroundHex, forKey: "dial.background") }
    }
    @Published var sectorHex = UserDefaults.standard.string(forKey: "dial.sector") ?? "FF3038" {
        didSet { UserDefaults.standard.set(sectorHex, forKey: "dial.sector") }
    }
    var backgroundColor: Color { DialPalette.color(backgroundHex) }
    var sectorColor: Color { DialPalette.color(sectorHex) }
    var backgroundIsDark: Bool { DialPalette.isDark(backgroundHex) }
    var sectorIsDark: Bool { DialPalette.isDark(sectorHex) }
    private var heartbeat: AnyCancellable?
    private var reminderTask: Task<Void, Never>?
    private var active = true
    private let screen = ScreenAwake()
    private let key = "countdown.v1"
    private let center = UNUserNotificationCenter.current()
    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode(Countdown.self, from: data) {
            timer = saved
        } else { timer = Countdown() }
        tick()
        heartbeat = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }
    func save() {
        if let data = try? JSONEncoder().encode(timer) { UserDefaults.standard.set(data, forKey: key) }
    }
    func select(_ minutes: Int) { timer.select(minutes); save() }
    func tick() {
        if timer.update(now: Date()) {
#if os(watchOS)
            WKInterfaceDevice.current().play(.notification)
#endif
            screen.set(false)
            save()
        }
    }
    func toggle() {
        if timer.phase == .running {
            timer.pause(now: Date()); screen.set(false); cancel(); save(); return
        }
        // Timing and controls must never wait for notification permission.
        cancel()
        timer.start(now: Date())
#if os(macOS)
        screen.set(true)
#else
        screen.set(active)
#endif
        save()
        guard let deadline = timer.deadline else { return }
        let identifier = key + "." + UUID().uuidString
        UserDefaults.standard.set(identifier, forKey: key + ".notification")
        reminderTask = Task { [weak self] in
            guard let self else { return }
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound])
                guard !Task.isCancelled, timer.phase == .running, timer.deadline == deadline else { return }
                notice = granted ? "" : "通知未允许，后台结束提醒不可用"
                guard granted, deadline > Date() else { return }
                let content = UNMutableNotificationContent()
                content.title = "时间到"; content.body = "倒计时已结束"; content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, deadline.timeIntervalSinceNow), repeats: false)
                try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
                if Task.isCancelled || timer.phase != .running || timer.deadline != deadline {
                    center.removePendingNotificationRequests(withIdentifiers: [identifier])
                }
            } catch {
                if !Task.isCancelled { notice = "后台提醒设置失败，计时仍会继续" }
            }
        }
    }
    func reset() { cancel(); timer.reset(); screen.set(false); save() }
    func setActive(_ active: Bool) {
        self.active = active
        tick()
#if os(macOS)
        screen.set(timer.phase == .running)
#else
        screen.set(active && timer.phase == .running)
#endif
    }
    private func cancel() {
        reminderTask?.cancel(); reminderTask = nil
        let identifier = UserDefaults.standard.string(forKey: key + ".notification") ?? key
        center.removePendingNotificationRequests(withIdentifiers: [key, identifier])
        center.removeDeliveredNotifications(withIdentifiers: [key, identifier])
        UserDefaults.standard.removeObject(forKey: key + ".notification")
    }
}

struct ContentView: View {
    @ObservedObject var store: TimerStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var crown = 25.0
    @State private var editing = false
    @State private var input = "25"
#if os(iOS)
    @State private var showingColors = false
    @State private var focusDisplay = false
#endif
#if os(watchOS)
    @FocusState private var crownFocused: Bool
#endif
    private let pulse = Timer.publish(every: 0.2, on: .main, in: .common).autoconnect()
    private var adjustable: Bool { store.timer.phase == .ready || store.timer.phase == .finished }
    var body: some View {
        GeometryReader { geometry in
            Group {
#if os(iOS)
                mobileContent(size: geometry.size)
#else
                mainContent
#endif
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 7).padding(.bottom, 3)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(screenBackground).preferredColorScheme(.light)
        #if os(watchOS)
        .focusable().focused($crownFocused)
        .digitalCrownRotation($crown, from: 1, through: 60, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
        #endif
        .onChange(of: crown) { _, value in
            if adjustable && !editing { store.select(Int(value.rounded())) }
        }
        .onAppear {
            crown = Double(store.timer.minutes); store.setActive(true)
#if os(iOS)
            focusDisplay = store.timer.phase == .running
#endif
            focusCrown()
        }
#if os(iOS)
        .onChange(of: store.timer.phase) { _, phase in
            withAnimation(.easeInOut(duration: 0.25)) {
                focusDisplay = phase == .running
            }
        }
#endif
        .onReceive(pulse) { _ in store.tick() }
        .onChange(of: scenePhase) { _, phase in
            store.setActive(phase == .active)
            if phase == .active { focusCrown() }
        }
        .onDisappear { store.setActive(false) }
        .sheet(isPresented: $editing, onDismiss: { focusCrown() }) {
            minuteEditor
        }
#if os(iOS)
        .sheet(isPresented: $showingColors) {
            NavigationStack {
                Form {
                    Section {
                        Dial(fraction: store.timer.fraction, background: store.backgroundColor,
                             sector: store.sectorColor, backgroundDark: store.backgroundIsDark,
                             sectorDark: store.sectorIsDark)
                            .frame(height: 150).frame(maxWidth: .infinity)
                            .listRowBackground(Color.clear)
                    }
                    Section { DialColorControls(store: store, initiallyExpanded: true) }
                }
                .navigationTitle("表盘配色")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { showingColors = false }
                    }
                }
            }
            .presentationDetents([.large])
        }
#endif
    }
    private var mainContent: some View {
        VStack(spacing: 8) {
            interactiveDial.frame(maxWidth: 520, maxHeight: .infinity)
            timerControls
        }
    }
    private var interactiveDial: some View {
                GeometryReader { dialGeometry in
                    Dial(fraction: store.timer.fraction, background: store.backgroundColor, sector: store.sectorColor, backgroundDark: store.backgroundIsDark, sectorDark: store.sectorIsDark)
                        .contentShape(Circle())
                        .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                            guard adjustable else { return }
#if os(iOS)
                            guard !focusDisplay else { return }
#endif
                            let dx = value.location.x - dialGeometry.size.width / 2
                            let dy = value.location.y - dialGeometry.size.height / 2
                            guard hypot(dx, dy) > 12 else { return }
                            let minute = DialSelection.minutes(x: dx, y: dy)
                            store.select(minute); crown = Double(minute)
                        })
                        .accessibilityLabel("时间表盘，当前 \(store.timer.minutes) 分钟")
                        .accessibilityAdjustableAction { direction in
                            guard adjustable else { return }
                            store.select(store.timer.minutes + (direction == .increment ? 1 : -1))
                            crown = Double(store.timer.minutes)
                        }
                }
                .aspectRatio(1, contentMode: .fit)
    }
    private var timerControls: some View {
        VStack(spacing: 12) {
                Button {
                    input = String(store.timer.minutes); editing = true
                } label: {
                    Text(store.timer.display).font(.system(size: timerFontSize, weight: .semibold, design: .rounded)).monospacedDigit()
                }
                .buttonStyle(.plain).foregroundStyle(.black).disabled(!adjustable)
                .accessibilityLabel("剩余时间 \(store.timer.display)，点按输入分钟")
#if os(iOS)
                .padding(.bottom, 8)
#endif
                HStack(spacing: 6) {
                    Button(store.timer.phase == .running ? "暂停" : store.timer.phase == .paused ? "继续" : "开始") {
                        store.toggle()
                    }
                    Button("重置") { store.reset(); crown = Double(store.timer.minutes) }
                }
                .font(.system(size: actionFontSize, weight: .semibold))
                .buttonStyle(.bordered).tint(.red).fixedSize(horizontal: false, vertical: true)
#if os(iOS)
                .controlSize(.large)
#endif
#if os(iOS)
                Button { showingColors = true } label: {
                    Label("表盘颜色", systemImage: "paintpalette")
                        .padding(.vertical, 10).frame(minWidth: 120)
                }
                .buttonStyle(.bordered).tint(.black)
                .padding(.top, 8)
#endif
                if !store.notice.isEmpty { Text(store.notice).font(.system(size: 10)).foregroundStyle(.black) }
        }
    }
    private var timerFontSize: CGFloat {
#if os(iOS)
        44
#else
        24
#endif
    }
    private var actionFontSize: CGFloat {
#if os(iOS)
        18
#else
        13
#endif
    }
    private var screenBackground: Color {
#if os(iOS)
        focusDisplay ? Color(white: 0.035) : .white
#else
        .white
#endif
    }
#if os(iOS)
    @ViewBuilder
    private func mobileContent(size: CGSize) -> some View {
        let landscape = size.width > size.height
        let side = focusDisplay
            ? max(80, min(size.width - 28, size.height - 28, 600))
            : landscape
                ? max(80, min(size.height - 24, size.width * 0.38, 520))
                : max(80, min(size.width - 28, size.height * 0.38, 520))
        ZStack {
            if focusDisplay {
                Dial(fraction: store.timer.fraction, background: store.backgroundColor,
                     sector: store.sectorColor, backgroundDark: store.backgroundIsDark,
                     sectorDark: store.sectorIsDark)
                    .frame(width: side, height: side)
                    .contentShape(Circle())
                    .onTapGesture { withAnimation { focusDisplay = false } }
                    .accessibilityLabel("专注倒计时，剩余 \(store.timer.display)，点按显示控制")
                    .accessibilityAddTraits(.isButton)
            } else if landscape {
                interactiveDial.frame(width: side, height: side)
                    .simultaneousGesture(TapGesture().onEnded {
                        if store.timer.phase == .running { withAnimation { focusDisplay = true } }
                    })
                HStack {
                    Spacer()
                    mobileControls.frame(width: min(220, max(160, size.width * 0.24)))
                }.padding(.trailing, 12)
            } else {
                VStack(spacing: max(28, min(44, size.height * 0.055))) {
                    interactiveDial.frame(width: side, height: side)
                        .simultaneousGesture(TapGesture().onEnded {
                            if store.timer.phase == .running { withAnimation { focusDisplay = true } }
                        })
                    mobileControls
                    Spacer(minLength: 12)
                }
                .padding(.top, max(20, min(110, size.height * 0.14)))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .frame(width: size.width, height: size.height)
    }
    private var mobileControls: some View {
        VStack(spacing: 8) {
            timerControls
            if store.timer.phase == .running {
                Button("只看表盘") { withAnimation { focusDisplay = true } }
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
#endif
    private var minuteEditor: some View {
        VStack(spacing: 8) {
                Text("输入分钟 · 1–60").font(.headline)
                TextField("分钟", text: $input).multilineTextAlignment(.center)
#if os(iOS)
                    .keyboardType(.numberPad)
#endif
#if !os(watchOS)
                Stepper("\(Int(input) ?? store.timer.minutes) 分钟", value: Binding(get: { Int(input) ?? store.timer.minutes }, set: {
                    input = String($0)
                }), in: 1...60)
#endif
                if let value = Int(input), (1...60).contains(value) {
                    Button("确定") { store.select(value); crown = Double(value); editing = false }
                } else { Text("请输入 1–60 的整数").font(.footnote) }
                Button("取消") { editing = false }
            }.padding().frame(minWidth: 180, minHeight: 170)
    }
    private func focusCrown() {
#if os(watchOS)
        crownFocused = true
#endif
    }
}

struct Dial: View {
    let fraction: Double
    var background: Color = .white
    var sector: Color = .red
    var backgroundDark = false
    var sectorDark = false
    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = side / 2 - 2
            let rect = CGRect(x: center.x-radius, y: center.y-radius, width: radius*2, height: radius*2)
            context.fill(Path(ellipseIn: rect), with: .color(background))
            if fraction >= 1 {
                context.fill(Path(ellipseIn: rect), with: .color(sector))
            } else if fraction > 0 {
                var wedge = Path(); wedge.move(to: center)
                wedge.addArc(center: center, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(-90 + fraction*360), clockwise: false)
                wedge.closeSubpath(); context.fill(wedge, with: .color(sector))
            }
            func point(_ minute: Int, _ distance: Double) -> CGPoint {
                let angle = Double(minute) * .pi / 30 - .pi / 2
                return CGPoint(x: center.x + cos(angle)*distance, y: center.y + sin(angle)*distance)
            }
            context.stroke(Path(ellipseIn: rect), with: .color(backgroundDark ? .white : .black), lineWidth: 1.5)
            for minute in 0..<60 {
                let onSector = fraction > 0 && Double(minute) < fraction * 60
                let ink: Color = (minute == 0 ? backgroundDark : (onSector ? sectorDark : backgroundDark)) ? .white : .black
                var tick = Path(); tick.move(to: point(minute, radius-1))
                tick.addLine(to: point(minute, radius-(minute % 5 == 0 ? radius * 0.12 : radius * 0.065)))
                context.stroke(tick, with: .color(ink), lineWidth: minute % 5 == 0 ? 2.8 : 1.5)
                if minute % 5 == 0 {
                    context.draw(Text("\(minute)").font(.system(size: max(9, side*0.075), weight: .medium)).foregroundColor(ink), at: point(minute, radius * 0.76))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("60分钟表盘，0在上、15在右、30在下、45在左")
    }
}


/// Only hold a display assertion while the timer is running and the scene is active.
@MainActor
final class ScreenAwake {
#if os(macOS)
    private var assertion: IOPMAssertionID = 0
#endif
    func set(_ enabled: Bool) {
#if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = enabled
#elseif os(macOS)
        if enabled && assertion == 0 {
            IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn), "Visual countdown running" as CFString, &assertion)
        } else if !enabled && assertion != 0 {
            IOPMAssertionRelease(assertion); assertion = 0
        }
#endif
        // watchOS has no public API to disable display sleep indefinitely.
    }
}


enum DialPalette {
    static func components(_ hex: String) -> (Double, Double, Double) {
        let value = UInt32(hex, radix: 16) ?? 0xFFFFFF
        return (Double((value >> 16) & 255)/255, Double((value >> 8) & 255)/255, Double(value & 255)/255)
    }
    static func color(_ hex: String) -> Color {
        let (r,g,b) = components(hex)
        return Color(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }
    static func isDark(_ hex: String) -> Bool {
        let (r,g,b) = components(hex)
        return 0.2126*r + 0.7152*g + 0.0722*b < 0.5
    }
#if os(macOS)
    static func hex(_ color: Color) -> String {
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return "FFFFFF" }
        return String(format: "%02X%02X%02X", Int((rgb.redComponent*255).rounded()),
            Int((rgb.greenComponent*255).rounded()), Int((rgb.blueComponent*255).rounded()))
    }
#elseif os(iOS)
    static func hex(_ color: Color) -> String {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        guard UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return "FFFFFF" }
        return String(format: "%02X%02X%02X", Int((red*255).rounded()),
                      Int((green*255).rounded()), Int((blue*255).rounded()))
    }
#endif
}
