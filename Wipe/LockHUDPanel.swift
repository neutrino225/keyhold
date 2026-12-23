import AppKit
import SwiftUI

/// Owns the floating, non-activating panel that hosts the lock HUD.
@MainActor
final class LockHUDPanel {
    /// Larger than the HUD so its shadow and spring are never clipped. The
    /// transparent margin lets clicks through.
    private static let size = NSSize(width: 400, height: 440)

    private let lock: KeyboardLock
    private let presentation = HUDPresentation()
    private var panel: NSPanel?
    private var dismissal: Task<Void, Never>?

    init(lock: KeyboardLock) {
        self.lock = lock
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.center() }
        }
    }

    #if DEBUG
    /// For the end-to-end self-test.
    var isVisible: Bool { panel?.isVisible == true }
    var contentView: NSView? { panel?.contentView }
    #endif

    func show() {
        dismissal?.cancel()
        let panel = panel ?? makePanel()
        self.panel = panel
        center()
        panel.orderFrontRegardless()
        // Flip on the next turn so the view animates from its hidden state.
        DispatchQueue.main.async { [presentation, lock] in
            presentation.isPresented = lock.isLocked
        }
    }

    func hide() {
        presentation.isPresented = false
        dismissal?.cancel()
        dismissal = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.3))
            guard !Task.isCancelled else { return }
            self?.panel?.orderOut(nil)
        }
    }

    /// Centres the panel on the screen that has keyboard focus.
    private func center() {
        guard let panel, let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = screen.visibleFrame
        panel.setFrameOrigin(
            NSPoint(x: frame.midX - Self.size.width / 2, y: frame.midY - Self.size.height / 2)
        )
    }

    private func makePanel() -> NSPanel {
        let panel = PassivePanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.title = "Keyboard Locked"
        panel.contentView = FirstClickHostingView(
            rootView: LockHUDView(lock: lock, presentation: presentation)
        )
        return panel
    }
}

/// Never takes focus away from the app being worked in.
private final class PassivePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Lets the Unlock button respond to the first click in an inactive window.
private final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
