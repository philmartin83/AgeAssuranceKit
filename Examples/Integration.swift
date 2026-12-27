import AgeAssuranceKit
import PermissionKit
import SwiftUI

// Use this as the host's @main App. Share one manager across its scenes.
struct ExampleApp: App {
    @State private var assurance = AgeAssuranceManager()

    var body: some Scene {
        WindowGroup {
            FeatureScreen().ageAssurance(assurance)
        }
    }
}

struct FeatureScreen: View {
    @Environment(AgeAssuranceManager.self) private var assurance
    private let messaging = try? FeaturePolicy(minimumAge: 16, blockedByCommunicationLimits: true)

    var body: some View {
        VStack {
            Text("My library")
            if let messaging, assurance.decision(for: messaging).isAllowed {
                Text("Messaging available")
            }
            if case .temporarilyUnavailable(.network) = assurance.status {
                Button("Retry") { assurance.invalidate() }
            }
        }
    }
}

#if os(iOS)
import UIKit

final class LibraryController: UIViewController {
    // Inject the same instance into the controllers of each scene.
    var assurance: AgeAssuranceManager?

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        Task { await assurance?.check(in: .viewController(self)) }
    }
}
#else
import AppKit

final class LibraryWindowDelegate: NSObject, NSWindowDelegate {
    let assurance: AgeAssuranceManager
    init(assurance: AgeAssuranceManager) { self.assurance = assurance }

    func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        Task { await assurance.check(in: .window(window)) }
    }
}
#endif

@available(iOS 26.2, macOS 26.2, *)
@MainActor
final class UpdateCoordinator {
    private(set) var pendingID: UUID?

    func request(manager: AgeAssuranceManager, context: AgePresentationContext, change: String) async throws {
        guard pendingID == nil else { return }
        let question = PermissionQuestion(significantAppUpdateTopic: .init(description: change))
        pendingID = question.id
        do {
            try await manager.requestParentalConsent(question, in: context)
        } catch {
            pendingID = nil
            throw error
        }
    }

    // Start once at launch. Restore any pending ID for this account and version first.
    func listen(onDecision: (Bool) -> Void) async {
        for await response in AskCenter.shared.responses(for: SignificantAppUpdateTopic.self) {
            guard response.question.id == pendingID else { continue }
            pendingID = nil
            onDecision(response.choice.answer == .approval)
        }
    }
}
