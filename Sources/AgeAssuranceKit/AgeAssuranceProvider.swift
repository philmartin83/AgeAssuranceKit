public enum AgeAssuranceIssue: Error, Sendable, Equatable {
    case serviceUnavailable
    case presentationContextUnavailable
    case requirementsUnknown
    case invalidRequest
    case invalidAccount
    case onboardingDeclined
    case network
    case unexpected
}

public enum AgeResponse: Sendable, Equatable {
    case sharing(AgeInformation)
    case declinedSharing
}

public enum AgeAssuranceStatus: Sendable, Equatable {
    case notDetermined
    case checking
    case notRequired
    case ageRangeAvailable(AgeInformation)
    case sharingDeclined
    case unsupportedOperatingSystem
    case temporarilyUnavailable(AgeAssuranceIssue)
    case requestFailed(AgeAssuranceIssue)

    public var ageInformation: AgeInformation? {
        guard case let .ageRangeAvailable(age) = self else { return nil }
        return age
    }

    public var ageGroup: AgeGroup { ageInformation?.ageGroup ?? .unknown }
}

/// UI-bound operations stay on MainActor, including non-Sendable system responses.
@MainActor
public protocol AgeAssuranceProvider {
    func regulatoryContext() async throws -> RegulatoryContext
    func requestAgeRange(in context: AgePresentationContext) async throws -> AgeResponse
}
