import AppKit
import WindDownCore
import SwiftUI

/// The full-screen cards: a reminder in the middle of a blurred screen, and the countdown
/// before the displays or the Mac go to sleep.
@MainActor
final class CardPresenter {
    private var panel: CardPanel?
    private var timer: Timer?

    var isShowing: Bool { panel != nil }

    /// "Time to wind down" or "Bedtime", with Snooze, Skip tonight and OK.
    func showReminder(title: String, message: String, onSnooze: @escaping (Int) -> Void, onSkip: @escaping () -> Void) {
        let view = CardView(symbol: "moon.stars.fill", title: title, message: message) {
            CardButton("Skip tonight", style: .plain) { [weak self] in
                self?.dismiss()
                onSkip()
            }
            CardButton("Snooze 15 min", style: .secondary) { [weak self] in
                self?.dismiss()
                onSnooze(15)
            }
            CardButton("OK", style: .prominent) { [weak self] in self?.dismiss() }
                .keyboardShortcut(.defaultAction)
        }
        present(AnyView(view), onEscape: { [weak self] in self?.dismiss() })
    }

    /// Counts down `seconds`, then sleeps; "Not tonight" or Escape stops it.
    func showSleepCountdown(_ action: SleepAction, ruleName: String, seconds: Int = 60,
                            onSleep: @escaping () -> Void, onCancel: @escaping () -> Void) {
        let deadline = Date().addingTimeInterval(TimeInterval(seconds))
        let what = action == .mac ? "Your Mac goes to sleep" : "The displays turn off"
        let cancel: () -> Void = { [weak self] in
            self?.dismiss()
            onCancel()
        }
        let sleepNow: () -> Void = { [weak self] in
            self?.dismiss()
            onSleep()
        }
        let view = SleepCountdownView(what: what, ruleName: ruleName, deadline: deadline, sleepNow: sleepNow, cancel: cancel)
        present(AnyView(view), onEscape: cancel)
        let timer = Timer(fire: deadline, interval: 0, repeats: false) { _ in
            MainActor.assumeIsolated { sleepNow() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func dismiss() {
        timer?.invalidate()
        timer = nil
        panel?.orderOut(nil)
        panel = nil
    }

    private func present(_ view: AnyView, onEscape: @escaping () -> Void) {
        dismiss()
        guard let screen = Self.activeScreen() else { return }
        let panel = CardPanel(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        // Panels hide while their app isn't active by default, and this one must show over whatever app is.
        panel.hidesOnDeactivate = false
        panel.onEscape = onEscape
        panel.ignoresInputUntil = Date().addingTimeInterval(1)
        panel.contentView = NSHostingView(rootView: view)
        panel.setFrame(screen.frame, display: true)
        self.panel = panel
        if NSApp.isHidden { NSApp.unhideWithoutActivation() }
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    /// The screen the user is looking at, as best we can tell: the one with the pointer.
    private static func activeScreen() -> NSScreen? {
        let pointer = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens.first
    }
}

/// A borderless panel that takes the keyboard, so Return and Escape work.
private final class CardPanel: NSPanel {
    var onEscape: () -> Void = {}
    /// A key or click meant for another app just as the card appears would otherwise act on it unseen.
    var ignoresInputUntil = Date.distantPast

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        let input: Set<NSEvent.EventType> = [.keyDown, .keyUp, .leftMouseDown, .leftMouseUp]
        if input.contains(event.type), Date() < ignoresInputUntil { return }
        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) {
        onEscape()
    }
}

// MARK: - Views

struct CardView<Buttons: View>: View {
    let symbol: String
    let title: String
    let message: String
    /// Off for the README's screenshots, which draw their own blurred desktop.
    var blursDesktop = true
    @ViewBuilder let buttons: Buttons

    var body: some View {
        ZStack {
            if blursDesktop {
                VisualEffectBackground(material: .fullScreenUI)
                Color.black.opacity(0.25)
            }
            VStack(spacing: 18) {
                Image(systemName: symbol)
                    .font(.system(size: 54, weight: .regular))
                    .foregroundStyle(Color.indigo.gradient)
                    .symbolRenderingMode(.hierarchical)
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                Text(message)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) { buttons }
                    .padding(.top, 6)
            }
            .padding(.horizontal, 44)
            .padding(.vertical, 36)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white.opacity(0.12)))
            .shadow(color: .black.opacity(0.35), radius: 40, y: 18)
        }
        .ignoresSafeArea()
    }
}

/// "Your Mac goes to sleep in 0:42", counting down to the second.
struct SleepCountdownView: View {
    let what: String
    let ruleName: String
    let deadline: Date
    let sleepNow: () -> Void
    let cancel: () -> Void
    var blursDesktop = true

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(deadline.timeIntervalSince(context.date).rounded(.up)))
            CardView(symbol: "powersleep", title: "\(what) in \(Formatting.clock(seconds: left))",
                     message: "\(ruleName) is on. Save what you're working on.", blursDesktop: blursDesktop) {
                CardButton("Not tonight", style: .secondary, action: cancel)
                    .keyboardShortcut(.cancelAction)
                CardButton("Sleep now", style: .prominent, action: sleepNow)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

/// A capsule button for the cards.
struct CardButton: View {
    enum Style { case prominent, secondary, plain }

    let title: String
    let style: Style
    let action: () -> Void

    init(_ title: String, style: Style, action: @escaping () -> Void) {
        self.title = title
        self.style = style
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .padding(.horizontal, style == .plain ? 8 : 18)
                .padding(.vertical, 9)
                .foregroundStyle(style == .prominent ? AnyShapeStyle(.white) : style == .plain ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                .background {
                    switch style {
                    case .prominent: Capsule().fill(Color.indigo.gradient)
                    case .secondary: Capsule().fill(Color.primary.opacity(0.1))
                    case .plain: Color.clear
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Blurs whatever is behind the window: the desktop and the apps on it.
struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .fullScreenUI

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
    }
}
