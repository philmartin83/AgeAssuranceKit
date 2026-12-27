public enum AgePlatform: Sendable, Equatable {
    case iOS, macOS, unsupported
}

public enum RegulatoryFeature: Sendable, Hashable {
    case declaredAgeRangeRequired
    case significantAppChangeRequiresAdultNotification
    case significantAppChangeRequiresParentalConsent
    case unknown
}

/// System signals are technical inputs, not a determination of legal obligations.
public struct RegulatoryContext: Sendable, Equatable {
    public let platform: AgePlatform
    public let supportsAgeRange: Bool
    /// Nil means unavailable or not queried, whereas an empty set is a successful query.
    public let requiredFeatures: Set<RegulatoryFeature>?
    public let isEligibleForAgeFeatures: Bool?

    public init(
        platform: AgePlatform, supportsAgeRange: Bool,
        requiredFeatures: Set<RegulatoryFeature>? = nil,
        isEligibleForAgeFeatures: Bool? = nil
    ) {
        self.platform = platform
        self.supportsAgeRange = supportsAgeRange
        self.requiredFeatures = requiredFeatures
        self.isEligibleForAgeFeatures = isEligibleForAgeFeatures
    }
}

public enum AgeRequestPolicy: Sendable {
    /// Follow positive regulatory signals. An absence of signals on macOS is unresolved.
    case system
    /// A host-reviewed requirement, or an intentional age-appropriate experience.
    case required
    /// An explicit host-reviewed determination. Does not classify anyone as an adult.
    case notRequired

    func decision(for context: RegulatoryContext) -> Bool? {
        switch self {
        case .required: return true
        case .notRequired: return false
        case .system:
            if context.requiredFeatures?.isEmpty == false { return true }
            if context.isEligibleForAgeFeatures == true { return true }
            // macOS eligibility=false alone is never a compliance exemption.
            if context.platform == .macOS { return nil }
            if context.requiredFeatures != nil { return false }
            if context.isEligibleForAgeFeatures == false { return false }
            return nil
        }
    }
}

public enum SignificantUpdateRequirement: Sendable, Equatable {
    case notRequired
    case requirementsUnknown
    case ageInformationRequired
    case parentalConsent
    case adultAcknowledgment
    case confirmedAgeRequired

    /// Call only for a change the host has determined is significant and still pending.
    public static func evaluate(
        status: AgeAssuranceStatus, context: RegulatoryContext?
    ) -> Self {
        guard let context else { return .requirementsUnknown }
        let legacy = status.ageInformation?.parentalControls.contains(.legacySignificantChangeApproval) == true
        guard let features = context.requiredFeatures else {
            return legacy ? .parentalConsent : .requirementsUnknown
        }
        if features.contains(.unknown) { return .requirementsUnknown }
        let parental = features.contains(.significantAppChangeRequiresParentalConsent) || legacy
        let adult = features.contains(.significantAppChangeRequiresAdultNotification)
        guard parental || adult else { return .notRequired }
        guard let age = status.ageInformation, age.hasValidBounds else { return .ageInformationRequired }
        if age.isKnownMinor { return parental ? .parentalConsent : .notRequired }
        guard age.ageGroup == .adult else { return .ageInformationRequired }
        guard adult else { return .notRequired }
        return age.declaration.isConfirmed ? .adultAcknowledgment : .confirmedAgeRequired
    }
}
