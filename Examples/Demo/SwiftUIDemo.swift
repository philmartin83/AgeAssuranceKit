import AgeAssuranceKit
import SwiftUI

@main
struct SwiftUIDemo: App {
    @State private var session = DemoSession()

    var body: some Scene {
        WindowGroup {
            AccessView(session: session).ageAssurance(session.manager)
        }
    }
}

struct AccessView: View {
    let session: DemoSession
    @Environment(AgeAssuranceManager.self) private var manager

    var body: some View {
        NavigationStack {
            Form {
                Section(session.isMock ? "Simulated account" : "Apple account") {
                    if session.isMock {
                        Picker("Scenario", selection: Binding(get: { session.scenario }, set: session.select)) {
                            ForEach(Scenario.allCases, id: \.self) { Text($0.rawValue) }
                        }
                    }
                    Label(manager.status.summary, systemImage: "shield.lefthalf.filled")
                    if case .temporarilyUnavailable = manager.status {
                        Button("Retry") { manager.invalidate() }
                    }
                }
                Section {
                    ForEach(Feature.examples) { feature in
                        let enabled = feature.allowed(by: manager)
                        LabeledContent {
                            Text(enabled ? "Allowed" : "Blocked")
                                .foregroundStyle(enabled ? Color.teal : .secondary)
                        } label: {
                            Label(feature.id, systemImage: feature.symbol)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(feature.id)
                        .accessibilityValue(enabled ? "Allowed" : "Blocked")
                        .accessibilityIdentifier(feature.id)
                    }
                } header: {
                    Text("Feature access")
                } footer: {
                    Text("Profiles require 13+. Messaging requires 16+ without communication limits. Data sharing requires a confirmed adult.")
                }
            }
            .navigationTitle("Age assurance")
            .tint(.teal)
        }
    }
}

#Preview("Communication limits") {
    let session = DemoSession(live: false, scenario: .limited)
    AccessView(session: session).ageAssurance(session.manager)
}
