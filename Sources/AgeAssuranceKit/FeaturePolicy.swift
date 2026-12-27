public enum UnknownAgePolicy: Sendable {
    case deny, allow
}

public enum FeatureDecision: Sendable, Equatable {
    case allowed
    case denied
    /// An explicit host fallback; it makes no claim about the person's age.
    case allowedByUnknownAgePolicy

    public var isAllowed: Bool { self != .denied }
}

public struct FeaturePolicy: Sendable {
    public let minimumAge: Int
    public let unknownAge: UnknownAgePolicy
    public let requiresConfirmedDeclaration: Bool
    public let blockedByCommunicationLimits: Bool

    public init(
        minimumAge: Int, unknownAge: UnknownAgePolicy = .deny,
        requiresConfirmedDeclaration: Bool = false,
        blockedByCommunicationLimits: Bool = false
    ) throws {
        guard minimumAge >= 0 else { throw AgeAssuranceIssue.invalidRequest }
        self.minimumAge = minimumAge
        self.unknownAge = unknownAge
        self.requiresConfirmedDeclaration = requiresConfirmedDeclaration
        self.blockedByCommunicationLimits = blockedByCommunicationLimits
    }

    public func evaluate(_ status: AgeAssuranceStatus) -> FeatureDecision {
        guard let age = status.ageInformation else {
            return requiresConfirmedDeclaration || blockedByCommunicationLimits ? .denied : unknownDecision
        }
        if blockedByCommunicationLimits && age.parentalControls.contains(.communicationLimits) {
            return .denied
        }
        if requiresConfirmedDeclaration && !age.declaration.isConfirmed { return .denied }
        guard age.hasValidBounds else { return unknownDecision }
        let lower = age.lowerBound ?? 0
        if lower >= minimumAge { return .allowed }
        if let upper = age.upperBound, upper < minimumAge { return .denied }
        return unknownDecision
    }

    private var unknownDecision: FeatureDecision {
        unknownAge == .allow ? .allowedByUnknownAgePolicy : .denied
    }
}
