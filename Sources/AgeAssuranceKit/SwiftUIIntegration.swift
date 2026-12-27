import SwiftUI

extension View {
    /// Install once at each scene root, sharing one manager across an account's windows.
    @MainActor
    public func ageAssurance(_ manager: AgeAssuranceManager) -> some View {
        environment(manager)
            .background {
                PresentationAnchor(manager: manager, needsCheck: manager.status == .notDetermined)
                    .frame(width: 0, height: 0)
            }
    }
}

#if os(macOS)
private typealias NativeView = NSView
private typealias NativeWindow = NSWindow
#else
private typealias NativeView = UIView
private typealias NativeWindow = UIWindow
#endif

/// Track only the window containing this SwiftUI subtree, including late key-window changes.
private final class AnchorView: NativeView {
    weak var manager: AgeAssuranceManager?

    func update(manager: AgeAssuranceManager, needsCheck: Bool) {
        let changed = self.manager !== manager
        self.manager = manager
        if changed || needsCheck { activate() }
    }

    #if os(macOS)
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observeWindow()
    }
    #else
    override func didMoveToWindow() {
        super.didMoveToWindow()
        observeWindow()
    }
    #endif

    private func observeWindow() {
        let center = NotificationCenter.default
        center.removeObserver(self)
        guard let window else { return }
        center.addObserver(self, selector: #selector(activate),
                           name: NativeWindow.didBecomeKeyNotification, object: window)
        #if os(iOS)
        center.addObserver(self, selector: #selector(activate),
                           name: UIScene.didActivateNotification, object: window.windowScene)
        #endif
        activate()
    }

    @objc private func activate() {
        Task { @MainActor [weak self] in
            guard let window = self?.window, window.isKeyWindow, let manager = self?.manager else { return }
            #if os(macOS)
            await manager.check(in: .window(window))
            #else
            guard let controller = window.rootViewController,
                  window.windowScene?.activationState == .foregroundActive else { return }
            await manager.check(in: .viewController(controller))
            #endif
        }
    }
}

#if os(macOS)
private struct PresentationAnchor: NSViewRepresentable {
    let manager: AgeAssuranceManager
    let needsCheck: Bool
    func makeNSView(context: Context) -> AnchorView { AnchorView(frame: .zero) }
    func updateNSView(_ view: AnchorView, context: Context) { view.update(manager: manager, needsCheck: needsCheck) }
}
#else
private struct PresentationAnchor: UIViewRepresentable {
    let manager: AgeAssuranceManager
    let needsCheck: Bool
    func makeUIView(context: Context) -> AnchorView { AnchorView(frame: .zero) }
    func updateUIView(_ view: AnchorView, context: Context) { view.update(manager: manager, needsCheck: needsCheck) }
}
#endif
