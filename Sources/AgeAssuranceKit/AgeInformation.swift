/// A category only when the complete returned range fits within that category.
public enum AgeGroup: String, Sendable, CaseIterable {
    case under13, age13To15, age16To17, adult, unknown
}

/// Declaration metadata, without retaining an identity document or payment method.
public enum AgeDeclaration: Sendable, Equatable {
    case selfDeclared, guardianDeclared, confirmed
    /// Confirmation reported by a pre-26.5 API. Specific methods are not retained.
    case legacyConfirmed
    case unknown

    public var isConfirmed: Bool {
        self == .confirmed || self == .legacyConfirmed
    }
}

/// Package-defined flags mapped from known system controls.
public struct ParentalControls: OptionSet, Sendable, Equatable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let communicationLimits = Self(rawValue: 1 << 0)
    public static let legacySignificantChangeApproval = Self(rawValue: 1 << 1)
}

/// Bounds are inclusive. Nil means unbounded, not a particular age.
/// Invalid or ambiguous bounds remain available to the host but never imply adulthood.
public struct AgeInformation: Sendable, Equatable {
    public let lowerBound: Int?
    public let upperBound: Int?
    public let declaration: AgeDeclaration
    public let parentalControls: ParentalControls

    public init(
        lowerBound: Int?, upperBound: Int?,
        declaration: AgeDeclaration = .unknown,
        parentalControls: ParentalControls = []
    ) {
        self.lowerBound = lowerBound
        self.upperBound = upperBound
        self.declaration = declaration
        self.parentalControls = parentalControls
    }

    public var hasValidBounds: Bool {
        guard lowerBound != nil || upperBound != nil else { return false }
        if let lowerBound, lowerBound < 0 { return false }
        if let upperBound, upperBound < 0 { return false }
        if let lowerBound, let upperBound, lowerBound > upperBound { return false }
        return true
    }

    public var ageGroup: AgeGroup {
        guard hasValidBounds else { return .unknown }
        let lower = lowerBound ?? 0
        if lower >= 18 { return .adult }
        guard let upperBound else { return .unknown }
        if upperBound < 13 { return .under13 }
        if lower >= 13 && upperBound < 16 { return .age13To15 }
        if lower >= 16 && upperBound < 18 { return .age16To17 }
        return .unknown
    }

    public var isKnownMinor: Bool {
        hasValidBounds && upperBound.map { $0 < 18 } == true
    }
}
