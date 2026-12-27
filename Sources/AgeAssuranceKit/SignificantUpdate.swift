import DeclaredAgeRange
import PermissionKit
#if os(macOS)
import AppKit
#else
import UIKit
#endif

extension AgeAssuranceManager {
    /// Keep the question ID to match an asynchronous response. Sending is never approval.
    @available(iOS 26.2, macOS 26.2, *)
    public func requestParentalConsent(
        _ question: sending PermissionQuestion<SignificantAppUpdateTopic>,
        in context: AgePresentationContext
    ) async throws {
        guard significantUpdateRequirement == .parentalConsent else {
            throw AgeAssuranceIssue.invalidRequest
        }
        try await AskCenter.shared.ask(question, in: context.presenter())
    }

    #if os(iOS)
    @available(iOS 26.4, *)
    public func acknowledgeSignificantUpdate(
        description: String, in context: AgePresentationContext
    ) async throws {
        guard significantUpdateRequirement == .adultAcknowledgment,
              let scene = try context.presenter().view.window?.windowScene else {
            throw AgeAssuranceIssue.invalidRequest
        }
        try await AgeRangeService.shared.showSignificantUpdateAcknowledgment(
            in: scene, updateDescription: description
        )
    }
    #endif
}
