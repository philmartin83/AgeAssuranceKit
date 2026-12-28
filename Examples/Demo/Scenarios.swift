import AgeAssuranceKit
import Foundation
import Observation

enum Scenario: String, CaseIterable {
    case teen = "16–17"
    case limited = "16–17 with limits"
    case child = "Under 13"
    case younger = "13–15"
    case adult = "Confirmed adult"
    case mixed = "15–19"
    case declined = "Sharing declined"
    case exempt = "No requirement"
    case offline = "Network failure"
    case unsupported = "Older OS"

    @MainActor
    func configure(_ mock: MockAgeAssuranceProvider) {
        mock.signals = .success(.init(platform: .iOS, supportsAgeRange: self != .unsupported,
                                     requiredFeatures: self == .exempt ? [] : [.declaredAgeRangeRequired],
                                     isEligibleForAgeFeatures: self != .exempt))
        mock.response = switch self {
        case .teen: .success(.sharing(.init(lowerBound: 16, upperBound: 17)))
        case .limited: .success(.sharing(.init(lowerBound: 16, upperBound: 17,
                                              parentalControls: [.communicationLimits])))
        case .child: .success(.sharing(.init(lowerBound: nil, upperBound: 12)))
        case .younger: .success(.sharing(.init(lowerBound: 13, upperBound: 15)))
        case .adult: .success(.sharing(.init(lowerBound: 18, upperBound: nil, declaration: .confirmed)))
        case .mixed: .success(.sharing(.init(lowerBound: 15, upperBound: 19)))
        case .declined: .success(.declinedSharing)
        case .offline: .failure(.network)
        case .exempt, .unsupported: .failure(.invalidRequest) // Should never be requested.
        }
    }
}

@MainActor @Observable
final class DemoSession {
    let manager: AgeAssuranceManager
    private let mock: MockAgeAssuranceProvider?
    private(set) var scenario: Scenario

    init(live: Bool = ProcessInfo.processInfo.arguments.contains("-useApple"), scenario: Scenario = .teen) {
        self.scenario = scenario
        if live {
            mock = nil
            manager = AgeAssuranceManager()
        } else {
            let provider = MockAgeAssuranceProvider()
            scenario.configure(provider)
            mock = provider
            manager = AgeAssuranceManager(provider: provider)
        }
    }

    var isMock: Bool { mock != nil }

    func select(_ scenario: Scenario) {
        guard let mock, self.scenario != scenario else { return }
        self.scenario = scenario
        scenario.configure(mock)
        manager.invalidate()
    }
}

struct Feature: Identifiable {
    let id: String
    let symbol: String
    let rule: FeaturePolicy?

    static let examples = [
        Feature(id: "Library", symbol: "books.vertical", rule: nil),
        Feature(id: "Public profile", symbol: "person.crop.circle", rule: try! .init(minimumAge: 13)),
        Feature(id: "Messaging", symbol: "bubble.left.and.bubble.right",
                rule: try! .init(minimumAge: 16, blockedByCommunicationLimits: true)),
        Feature(id: "Data sharing", symbol: "square.and.arrow.up",
                rule: try! .init(minimumAge: 18, requiresConfirmedDeclaration: true))
    ]

    @MainActor func allowed(by manager: AgeAssuranceManager) -> Bool {
        guard let rule else { return true } // Ordinary library use is ungated.
        return manager.decision(for: rule).isAllowed
    }
}

extension AgeAssuranceStatus {
    var summary: String {
        switch self {
        case .notDetermined: "Waiting for a window"
        case .checking: "Checking…"
        case .notRequired: "No check required"
        case .ageRangeAvailable(let age): age.parentalControls.contains(.communicationLimits)
            ? "Communication limits active" : "Range shared"
        case .sharingDeclined: "Sharing declined"
        case .unsupportedOperatingSystem: "Unsupported system"
        case .temporarilyUnavailable(let issue): "Unavailable · \(issue)"
        case .requestFailed(let issue): "Request failed · \(issue)"
        }
    }
}
