import Testing
import DeclaredAgeRange
@testable import AgeAssuranceKit

@Test(arguments: [
    (nil, 12, AgeGroup.under13), (0, 0, .under13), (13, 15, .age13To15),
    (16, 17, .age16To17), (18, nil, .adult), (21, 30, .adult),
    (nil, nil, .unknown), (nil, 17, .unknown), (12, 13, .unknown),
    (13, 17, .unknown), (17, 18, .unknown), (16, nil, .unknown),
    (18, 17, .unknown), (-1, 5, .unknown), (nil, -1, .unknown)
] as [(Int?, Int?, AgeGroup)])
func classification(lower: Int?, upper: Int?, expected: AgeGroup) {
    let information = AgeInformation(lowerBound: lower, upperBound: upper)
    #expect(information.ageGroup == expected)
    #expect(information.lowerBound == lower)
    #expect(information.upperBound == upper)
}

@Test func policies() throws {
    #expect(throws: AgeAssuranceIssue.invalidRequest) { try FeaturePolicy(minimumAge: -1) }
    let adult = try FeaturePolicy(minimumAge: 18)
    let optional = try FeaturePolicy(minimumAge: 16, unknownAge: .allow)
    let chat = try FeaturePolicy(minimumAge: 13, blockedByCommunicationLimits: true)
    let confirmed = try FeaturePolicy(minimumAge: 18, requiresConfirmedDeclaration: true)
    for status in [AgeAssuranceStatus.notDetermined, .checking, .sharingDeclined, .notRequired,
                   .unsupportedOperatingSystem, .temporarilyUnavailable(.network), .requestFailed(.unexpected)] {
        #expect(status.ageGroup == .unknown)
        #expect(adult.evaluate(status) == .denied)
        #expect(optional.evaluate(status) == .allowedByUnknownAgePolicy)
    }
    let teen = AgeAssuranceStatus.ageRangeAvailable(.init(lowerBound: 13, upperBound: 15))
    #expect(optional.evaluate(teen) == .denied)
    let mixed = AgeAssuranceStatus.ageRangeAvailable(.init(lowerBound: 15, upperBound: 19))
    #expect(adult.evaluate(mixed) == .denied)
    #expect(optional.evaluate(mixed) == .allowedByUnknownAgePolicy)
    #expect(chat.evaluate(mixed) == .allowed)
    let restricted = AgeAssuranceStatus.ageRangeAvailable(
        .init(lowerBound: 18, upperBound: nil, parentalControls: [.communicationLimits]))
    #expect(chat.evaluate(restricted) == .denied)
    #expect(confirmed.evaluate(restricted) == .denied)
    #expect(adult.evaluate(restricted) == .allowed)
}

@MainActor
struct ManagerTests {
    @Test func decisions() async {
        for (context, policy, expected) in [
            (RegulatoryContext(platform: .iOS, supportsAgeRange: false), AgeRequestPolicy.required,
             AgeAssuranceStatus.unsupportedOperatingSystem),
            (.init(platform: .iOS, supportsAgeRange: true, isEligibleForAgeFeatures: false), .system, .notRequired),
            (.init(platform: .iOS, supportsAgeRange: true, isEligibleForAgeFeatures: true),
             .system, .temporarilyUnavailable(.requirementsUnknown)),
            (.init(platform: .iOS, supportsAgeRange: true), .system, .temporarilyUnavailable(.requirementsUnknown)),
            (.init(platform: .macOS, supportsAgeRange: true, requiredFeatures: [], isEligibleForAgeFeatures: false),
             .system, .temporarilyUnavailable(.requirementsUnknown)),
            (.init(platform: .macOS, supportsAgeRange: true, isEligibleForAgeFeatures: false), .required, .sharingDeclined),
            (.init(platform: .macOS, supportsAgeRange: true), .notRequired, .notRequired),
            (.init(platform: .macOS, supportsAgeRange: true, requiredFeatures: [.declaredAgeRangeRequired],
                   isEligibleForAgeFeatures: false), .system, .sharingDeclined)
        ] {
            let mock = MockAgeAssuranceProvider(signals: .success(context))
            let manager = AgeAssuranceManager(policy: policy, provider: mock)
            await manager.check(in: .preview)
            await manager.check(in: .preview)
            #expect(manager.status == expected)
            #expect(manager.regulatoryContext == context)
            #expect(mock.requests == (expected == .sharingDeclined ? 1 : 0))
            #expect(mock.checks == 1)
        }
    }

    @Test func onlyExplicitAgeRequirementTriggersSystemRequest() async {
        let featureSets: [Set<RegulatoryFeature>] = [
            [], [.significantAppChangeRequiresAdultNotification],
            [.significantAppChangeRequiresParentalConsent], [.unknown],
            [.significantAppChangeRequiresAdultNotification, .significantAppChangeRequiresParentalConsent]
        ]
        for features in featureSets {
            for eligible in [true, false, nil] {
                let context = RegulatoryContext(platform: .iOS, supportsAgeRange: true,
                                                requiredFeatures: features, isEligibleForAgeFeatures: eligible)
                let mock = MockAgeAssuranceProvider(signals: .success(context))
                let manager = AgeAssuranceManager(provider: mock)
                await manager.check(in: .preview)
                #expect(mock.requests == 0)
                #expect(manager.status == (features.contains(.unknown)
                    ? .temporarilyUnavailable(.requirementsUnknown) : .notRequired))
                #expect(manager.regulatoryContext == context)

                mock.signals = .success(.init(platform: .iOS, supportsAgeRange: true,
                    requiredFeatures: features.union([.declaredAgeRangeRequired]), isEligibleForAgeFeatures: eligible))
                manager.invalidate()
                await manager.check(in: .preview)
                #expect(mock.requests == 1)
                #expect(manager.status == .sharingDeclined)
            }
        }
    }

    @Test func concurrencyAndRefresh() async {
        let age = AgeInformation(lowerBound: 14, upperBound: 17, declaration: .guardianDeclared,
                                 parentalControls: [.communicationLimits])
        let mock = MockAgeAssuranceProvider(response: .success(.sharing(age)))
        let manager = AgeAssuranceManager(provider: mock)
        let calls = (0..<20).map { _ in Task { await manager.check(in: .preview) } }
        for call in calls { await call.value }
        #expect(mock.requests == 1)
        #expect(manager.status == .ageRangeAvailable(age))
        manager.invalidate()
        #expect(manager.status == .notDetermined)
        #expect(manager.regulatoryContext == nil)
        mock.response = .success(.declinedSharing)
        await manager.check(in: .preview)
        #expect(mock.requests == 2)
        #expect(manager.status == .sharingDeclined)
    }

    @Test func failures() async {
        let mock = MockAgeAssuranceProvider(signals: .failure(.network))
        let manager = AgeAssuranceManager(provider: mock)
        await manager.check(in: .preview)
        #expect(manager.status == .temporarilyUnavailable(.network))
        #expect(mock.requests == 0)
        mock.signals = .success(.init(platform: .iOS, supportsAgeRange: true, requiredFeatures: [.declaredAgeRangeRequired]))
        manager.invalidate()
        mock.response = .failure(.presentationContextUnavailable)
        await manager.check(in: .preview)
        #expect(manager.status == .temporarilyUnavailable(.presentationContextUnavailable))
        mock.response = .failure(.invalidRequest)
        await manager.check(in: .preview)
        #expect(manager.status == .requestFailed(.invalidRequest))
    }

    @Test func appleMapping() async {
        guard #available(macOS 26.5, iOS 26.5, *) else { return }
        #expect(AppleAgeAssuranceProvider.declaration(.confirmed) == .confirmed)
        #expect(AppleAgeAssuranceProvider.declaration(.guardianDeclared) == .guardianDeclared)
        #expect(AppleAgeAssuranceProvider.declaration(nil) == .unknown)
        await #expect(throws: AgeAssuranceIssue.presentationContextUnavailable) {
            try await AppleAgeAssuranceProvider().requestAgeRange(in: .preview)
        }
    }
}

@Test func significantUpdates() {
    let context = RegulatoryContext(platform: .iOS, supportsAgeRange: true, requiredFeatures: [
        .significantAppChangeRequiresParentalConsent, .significantAppChangeRequiresAdultNotification])
    func requirement(_ age: AgeInformation) -> SignificantUpdateRequirement {
        .evaluate(status: .ageRangeAvailable(age), context: context)
    }
    #expect(requirement(.init(lowerBound: 13, upperBound: 17)) == .parentalConsent)
    #expect(requirement(.init(lowerBound: 16, upperBound: 18)) == .ageInformationRequired)
    #expect(requirement(.init(lowerBound: 18, upperBound: nil)) == .confirmedAgeRequired)
    #expect(requirement(.init(lowerBound: 18, upperBound: nil, declaration: .confirmed)) == .adultAcknowledgment)
    #expect(SignificantUpdateRequirement.evaluate(status: .sharingDeclined, context: context) == .ageInformationRequired)
    #expect(SignificantUpdateRequirement.evaluate(status: .notRequired, context: nil) == .requirementsUnknown)
}

@MainActor
private final class SuspendedProvider: AgeAssuranceProvider {
    var pending: CheckedContinuation<AgeResponse, Never>?

    func regulatoryContext() async throws -> RegulatoryContext {
        .init(platform: .macOS, supportsAgeRange: true, requiredFeatures: [.declaredAgeRangeRequired])
    }

    func requestAgeRange(in context: AgePresentationContext) async throws -> AgeResponse {
        await withCheckedContinuation { pending = $0 }
    }
}

@MainActor @Test func invalidateDuringPresentation() async {
    let provider = SuspendedProvider()
    let manager = AgeAssuranceManager(provider: provider)
    let first = Task { await manager.check(in: .preview) }
    while provider.pending == nil { await Task.yield() }
    #expect(manager.status == .checking)
    manager.invalidate()
    provider.pending?.resume(returning: .sharing(.init(lowerBound: 18, upperBound: nil)))
    await first.value
    #expect(manager.status == .notDetermined)
    #expect(manager.regulatoryContext == nil)
}

@Test func explicitSafeguards() throws {
    let messaging = try FeaturePolicy(minimumAge: 13, unknownAge: .allow, blockedByCommunicationLimits: true)
    let verified = try FeaturePolicy(minimumAge: 18, unknownAge: .allow, requiresConfirmedDeclaration: true)
    #expect(messaging.evaluate(.sharingDeclined) == .denied)
    #expect(verified.evaluate(.notRequired) == .denied)
    let child = AgeInformation(lowerBound: nil, upperBound: 12, parentalControls: [.legacySignificantChangeApproval])
    let context = RegulatoryContext(platform: .macOS, supportsAgeRange: true)
    #expect(SignificantUpdateRequirement.evaluate(status: .ageRangeAvailable(child), context: context) == .parentalConsent)
}
