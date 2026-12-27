import Observation

@MainActor @Observable
public final class AgeAssuranceManager {
    public private(set) var status: AgeAssuranceStatus = .notDetermined
    public private(set) var regulatoryContext: RegulatoryContext?
    private let provider: any AgeAssuranceProvider
    private let policy: AgeRequestPolicy
    @ObservationIgnored private var invalidated = false
    @ObservationIgnored private var operation: Task<Void, Never>?

    public init(
        policy: AgeRequestPolicy = .system,
        provider: any AgeAssuranceProvider = AppleAgeAssuranceProvider()
    ) {
        self.policy = policy
        self.provider = provider
    }

    public func decision(for feature: FeaturePolicy) -> FeatureDecision {
        feature.evaluate(status)
    }

    public var significantUpdateRequirement: SignificantUpdateRequirement {
        .evaluate(status: status, context: regulatoryContext)
    }

    /// Forget the previous session immediately, even if a request is still presenting.
    public func invalidate() {
        invalidated = true
        status = .notDetermined
        regulatoryContext = nil
    }

    /// Concurrent callers await the same operation. Completed attempts are sticky until invalidated.
    public func check(in context: AgePresentationContext) async {
        if let operation {
            let joinedAfterInvalidation = invalidated
            await operation.value
            if (joinedAfterInvalidation && status == .notDetermined)
                || status == .temporarilyUnavailable(.presentationContextUnavailable) {
                await check(in: context)
            }
            return
        }
        guard status == .notDetermined || status == .temporarilyUnavailable(.presentationContextUnavailable)
        else { return }
        invalidated = false
        status = .checking
        let task = Task {
            defer { self.operation = nil }
            let result = await self.evaluate(in: context)
            if !self.invalidated { self.status = result }
        }
        operation = task
        await task.value
    }

    private func evaluate(in context: AgePresentationContext) async -> AgeAssuranceStatus {
        do {
            let signals = try await provider.regulatoryContext()
            guard !invalidated else { return .notDetermined }
            regulatoryContext = signals
            guard signals.supportsAgeRange else { return .unsupportedOperatingSystem }
            guard let required = policy.decision(for: signals) else {
                return .temporarilyUnavailable(.requirementsUnknown)
            }
            guard required else { return .notRequired }
            switch try await provider.requestAgeRange(in: context) {
            case .sharing(let age): return .ageRangeAvailable(age)
            case .declinedSharing: return .sharingDeclined
            }
        } catch {
            let issue = error as? AgeAssuranceIssue ?? .unexpected
            switch issue {
            case .network, .serviceUnavailable, .presentationContextUnavailable, .requirementsUnknown:
                return .temporarilyUnavailable(issue)
            default: return .requestFailed(issue)
            }
        }
    }
}
