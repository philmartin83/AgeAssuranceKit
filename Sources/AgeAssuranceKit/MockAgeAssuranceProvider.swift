@MainActor
public final class MockAgeAssuranceProvider: AgeAssuranceProvider {
    public var signals: Result<RegulatoryContext, AgeAssuranceIssue>
    public var response: Result<AgeResponse, AgeAssuranceIssue>
    public private(set) var checks = 0
    public private(set) var requests = 0

    public init(
        signals: Result<RegulatoryContext, AgeAssuranceIssue> = .success(
            .init(platform: .iOS, supportsAgeRange: true, requiredFeatures: [.declaredAgeRangeRequired])
        ),
        response: Result<AgeResponse, AgeAssuranceIssue> = .success(.declinedSharing)
    ) {
        self.signals = signals
        self.response = response
    }

    public func regulatoryContext() async throws -> RegulatoryContext {
        checks += 1
        return try signals.get()
    }

    public func requestAgeRange(in context: AgePresentationContext) async throws -> AgeResponse {
        requests += 1
        await Task.yield()
        return try response.get()
    }
}
