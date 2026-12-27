import AgeAssuranceKit
import Observation
import Testing

/// Exercise only symbols available to clients importing the library normally.
@MainActor
struct HostIntegrationTests {
    @Test func changesToCommunicationLimitsAndConsent() async throws {
        let chat = try FeaturePolicy(minimumAge: 16, blockedByCommunicationLimits: true)
        let provider = MockAgeAssuranceProvider(response: .success(.sharing(
            .init(lowerBound: 16, upperBound: 17)
        )))
        let session = AgeAssuranceManager(provider: provider)
        #expect(!session.decision(for: chat).isAllowed)
        await session.check(in: .preview)
        #expect(session.decision(for: chat).isAllowed)

        provider.response = .success(.sharing(.init(
            lowerBound: 16, upperBound: 17, parentalControls: [.communicationLimits]
        )))
        session.invalidate()
        #expect(!session.decision(for: chat).isAllowed)
        await session.check(in: .preview)
        #expect(session.status.ageGroup == .age16To17)
        #expect(session.decision(for: chat) == .denied)

        provider.response = .success(.declinedSharing)
        session.invalidate()
        await session.check(in: .preview)
        #expect(session.status.ageInformation == nil)
        #expect(session.decision(for: chat) == .denied)
        #expect(provider.requests == 3)
    }

    @Test func observersNoticePolicyInvalidation() async throws {
        let policy = try FeaturePolicy(minimumAge: 18, requiresConfirmedDeclaration: true)
        let mock = MockAgeAssuranceProvider(response: .success(.sharing(
            .init(lowerBound: 18, upperBound: nil, declaration: .confirmed)
        )))
        let session = AgeAssuranceManager(provider: mock)
        await session.check(in: .preview)
        await confirmation("Feature consumer receives one invalidation") { changed in
            let decision = withObservationTracking {
                session.decision(for: policy)
            } onChange: {
                changed()
            }
            #expect(decision == .allowed)
            session.invalidate()
        }
        #expect(session.decision(for: policy) == .denied)
    }

    @Test func failureRequiresDeliberateRetry() async {
        let mock = MockAgeAssuranceProvider(response: .failure(.network))
        let session = AgeAssuranceManager(provider: mock)
        await session.check(in: .preview)
        mock.response = .success(.sharing(.init(lowerBound: 15, upperBound: 19)))
        await session.check(in: .preview)
        #expect(session.status == .temporarilyUnavailable(.network))
        #expect(mock.requests == 1)
        session.invalidate()
        await session.check(in: .preview)
        #expect(session.status.ageGroup == .unknown)
        #expect(session.status.ageInformation?.lowerBound == 15)
        #expect(mock.requests == 2)
    }
}
