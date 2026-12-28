import DeclaredAgeRange
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Supply the initiating window or visible controller. Only injected test providers accept preview.
@MainActor
public enum AgePresentationContext {
    case preview
    #if os(macOS)
    case window(NSWindow)

    func presenter() throws -> NSWindow {
        guard case .window(let window) = self, window.isVisible, window.isKeyWindow,
              window.attachedSheet == nil else { throw AgeAssuranceIssue.presentationContextUnavailable }
        return window
    }
    #else
    case viewController(UIViewController)

    func presenter() throws -> UIViewController {
        guard case .viewController(let controller) = self,
              let window = controller.viewIfLoaded?.window, window.isKeyWindow,
              window.windowScene?.activationState == .foregroundActive,
              controller.presentedViewController == nil, !controller.isBeingDismissed
        else { throw AgeAssuranceIssue.presentationContextUnavailable }
        return controller
    }
    #endif
}

@MainActor
public struct AppleAgeAssuranceProvider: AgeAssuranceProvider {
    public init() {}

    public nonisolated func regulatoryContext() async throws -> RegulatoryContext {
        #if os(macOS)
        let platform = AgePlatform.macOS
        #else
        let platform = AgePlatform.iOS
        #endif
        guard #available(iOS 26, macOS 26, *) else {
            return .init(platform: platform, supportsAgeRange: false)
        }
        var features: Set<RegulatoryFeature>?
        var eligible: Bool?
        let service = AgeRangeService.shared
        do {
            if #available(iOS 26.4, macOS 26.4, *) {
                features = try await Set(service.requiredRegulatoryFeatures.map { feature in
                    switch feature {
                    case .declaredAgeRangeRequired: return .declaredAgeRangeRequired
                    case .significantAppChangeRequiresAdultNotification:
                        return .significantAppChangeRequiresAdultNotification
                    case .significantAppChangeRequiresParentalConsent:
                        return .significantAppChangeRequiresParentalConsent
                    @unknown default: return .unknown
                    }
                })
            }
            if #available(iOS 26.2, macOS 26.2, *) {
                eligible = try await service.isEligibleForAgeFeatures
            }
        } catch {
            if features?.contains(.declaredAgeRangeRequired) != true { throw Self.issue(error) }
        }
        return .init(platform: platform, supportsAgeRange: true,
                     requiredFeatures: features, isEligibleForAgeFeatures: eligible)
    }

    public func requestAgeRange(in context: AgePresentationContext) async throws -> AgeResponse {
        guard #available(iOS 26, macOS 26, *) else { throw AgeAssuranceIssue.serviceUnavailable }
        let presenter = try context.presenter()
        do {
            let response = try await AgeRangeService.shared.requestAgeRange(ageGates: 13, 16, 18, in: presenter)
            switch response {
            case .declinedSharing: return .declinedSharing
            case .sharing(let range):
                var controls: ParentalControls = []
                if range.activeParentalControls.contains(.communicationLimits) {
                    controls.insert(.communicationLimits)
                }
                if #available(iOS 26.4, macOS 26.4, *) {
                    // Replaced by requiredRegulatoryFeatures.
                } else if #available(iOS 26.2, macOS 26.2, *),
                          range.activeParentalControls.contains(.significantAppChangeApprovalRequired) {
                    controls.insert(.legacySignificantChangeApproval)
                }
                return .sharing(.init(lowerBound: range.lowerBound, upperBound: range.upperBound,
                                      declaration: Self.declaration(range.ageRangeDeclaration),
                                      parentalControls: controls))
            @unknown default: throw AgeAssuranceIssue.unexpected
            }
        } catch { throw Self.issue(error) }
    }

    @available(iOS 26, macOS 26, *)
    static func declaration(_ value: AgeRangeService.AgeRangeDeclaration?) -> AgeDeclaration {
        guard let value else { return .unknown }
        if value == .selfDeclared { return .selfDeclared }
        if value == .guardianDeclared { return .guardianDeclared }
        if #available(iOS 26.5, macOS 26.5, *), value == .confirmed { return .confirmed }
        if #available(iOS 26.2, macOS 26.2, *) {
            switch value {
            case .checkedByOtherMethod, .guardianCheckedByOtherMethod, .governmentIDChecked,
                 .guardianGovernmentIDChecked, .paymentChecked, .guardianPaymentChecked:
                return .legacyConfirmed
            default: break
            }
        }
        return .unknown
    }

    @available(iOS 26, macOS 26, *)
    private nonisolated static func issue(_ error: any Error) -> AgeAssuranceIssue {
        guard let error = error as? AgeRangeService.Error else { return .unexpected }
        if error == .notAvailable { return .serviceUnavailable }
        if error == .invalidRequest { return .invalidRequest }
        if #available(iOS 27, macOS 27, *) {
            if error == .invalidAccount { return .invalidAccount }
            if error == .declinedOnboarding { return .onboardingDeclined }
            if error == .network { return .network }
        }
        return .unexpected
    }
}
