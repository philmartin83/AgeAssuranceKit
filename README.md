# AgeAssuranceKit

[![CI](https://github.com/philmartin83/AgeAssuranceKit/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/philmartin83/AgeAssuranceKit/actions/workflows/ci.yml) · [Release 1.0.1](https://github.com/philmartin83/AgeAssuranceKit/releases/tag/1.0.1) · [Changelog](CHANGELOG.md)

Developed and maintained by **That iOS Developer** for iOS, iPadOS and macOS. This Swift 6 package asks Apple for a declared age range, exposes the result through Observation and evaluates feature rules chosen by the host app. It has no third-party dependencies or backend.

Integrating the package does **not** establish compliance with California AB 1043 or any other law. Review each app, audience, region and distribution channel with counsel. Apple’s [age assurance guidance](https://developer.apple.com/support/age-assurance/) and [Declared Age Range documentation](https://developer.apple.com/documentation/declaredagerange/) describe the system signals.

[Run the examples](#run-the-examples) · [Installation](#install-and-sign) · [SwiftUI](#swiftui) · [UIKit](#uikit) · [AppKit](#appkit) · [Policies](#feature-rules) · [Tests](#privacy-and-testing) · [MIT license](LICENSE)

## Run the examples

Open [Examples/AgeAssuranceDemo.xcodeproj](Examples/AgeAssuranceDemo.xcodeproj) from a checkout of this repository. The project links the local package one directory above it. Keep the directory structure intact.

1. Select **SwiftUIDemo** or **UIKitDemo**, choose an iPhone or iPad simulator and press **⌘R**. Neither scheme needs a development team in simulated mode.
2. Open **Scenario**. Start with **16–17**, then select **16–17 with limits**. Messaging should switch from Allowed to Blocked while the public profile stays available.
3. Choose **Confirmed adult** to unlock data sharing, then **Sharing declined** to see the restricted actions close. Library access stays available throughout.
4. Choose **Network failure** to try the retry flow. A retry repeats the selected simulation. Choose another scenario to simulate recovery.

| Source | What to copy into your app |
| --- | --- |
| [SwiftUIDemo.swift](Examples/Demo/SwiftUIDemo.swift) | App-level state, environment injection, reactive decisions and a preview |
| [UIKitDemo.swift](Examples/Demo/UIKitDemo.swift) | App and scene delegates, active controller checks and observation |
| [Scenarios.swift](Examples/Demo/Scenarios.swift) | Example feature rules and deterministic mock responses for development |
| [Integration.swift](Examples/Integration.swift) | Additional standalone snippets for AppKit and PermissionKit |

**Live Apple mode is opt-in.** Configure signing and the capability below for the selected sample target, give it a unique bundle identifier and add `-useApple` under **Product → Scheme → Edit Scheme → Run → Arguments Passed On Launch**. Run on a supported device. The scenario picker disappears and the default system policy applies. A system sheet is not guaranteed. Remove the argument before running UI tests. Production hosts should construct `AgeAssuranceManager()` directly and omit the sample’s provider switch.

## Install and sign

Use Xcode 27 or newer with iOS and macOS 27 SDKs for the referenced service error cases. Verified with Xcode 27.3 and Swift 6.4.4 in Swift 6 language mode. Deployment targets are iOS/iPadOS 17 and macOS 14. Native Mac and iOS targets are supported. Catalyst, extensions and other Apple platforms are outside this package’s scope.

### Xcode

Choose **File → Add Package Dependencies**. For a checkout, select **Add Local** and choose the folder containing Package.swift. For the public package, enter `https://github.com/philmartin83/AgeAssuranceKit.git` and select **Up to Next Major Version** starting at **1.0.1**. Add the **AgeAssuranceKit** library product to each host app target. Import it with `import AgeAssuranceKit`.

### Package.swift

Add the following entries to your existing manifest. Set your deployment targets to at least the versions above.

```swift
dependencies: [
    .package(url: "https://github.com/philmartin83/AgeAssuranceKit.git", from: "1.0.1")
],
targets: [
    .target(
        name: "YourFeature",
        dependencies: [.product(name: "AgeAssuranceKit", package: "AgeAssuranceKit")]
    )
]
```

For a sibling checkout, use `.package(path: "../AgeAssuranceKit")` in place of the URL dependency.

### Host configuration

In **Signing & Capabilities**, add **Declared Age Range** to every host target. Check the App ID, regenerate provisioning profiles as needed and verify the signed app contains the Boolean entitlement `com.apple.developer.declared-age-range` set to true. The package cannot grant entitlements. Verify the PermissionKit flow on a provisioned device with the appropriate family account. This package uses no iCloud storage.

| Runtime | Available functionality |
| --- | --- |
| Below 26 | Returns unsupportedOperatingSystem without a request |
| 26.0–26.1 | Range, declaration and communication limits. Automatic requirements remain unknown |
| 26.2–26.3 | Eligibility, legacy approval flag and PermissionKit significant update questions |
| 26.4+ | Required regulatory features and iOS/iPadOS adult acknowledgment |
| 26.5+ | Unified confirmed declaration |
| 27+ | Additional account, onboarding and network errors |

## SwiftUI

Create one main-actor manager per signed-in session at launch. Share it across the windows of that session. Install the modifier at each scene root. It observes the attached key window and uses the active scene’s root controller on iOS. Keep the root free of competing sheets during presentation.

```swift
import SwiftUI
import AgeAssuranceKit

@main
struct LibraryApp: App {
    @State private var manager = AgeAssuranceManager()

    var body: some Scene {
        WindowGroup {
            LibraryView().ageAssurance(manager)
        }
    }
}

struct LibraryView: View {
    @Environment(AgeAssuranceManager.self) private var manager
    private let chat = try? FeaturePolicy(minimumAge: 16, blockedByCommunicationLimits: true)

    var body: some View {
        VStack {
            Text("Library")
            if let chat, manager.decision(for: chat).isAllowed {
                Text("Messaging available")
            }
        }
    }
}
```

The environment manager exposes `status.ageGroup`, `status.ageInformation` (optional lowerBound, upperBound, declaration and parentalControls), `regulatoryContext`, `decision(for:)` and `significantUpdateRequirement`. Read the same policy again when performing a sensitive action. UI visibility alone cannot enforce a rule.

## UIKit

Create a manager in your app delegate or session container. Pass it to each scene’s controller. UIKit hosts call `check(in:)` themselves. The example below observes the policy result as well as checking it again when the person taps the button.

```swift
import AgeAssuranceKit
import Observation
import UIKit

final class MessagesController: UIViewController {
    private let manager: AgeAssuranceManager
    private let policy = try? FeaturePolicy(minimumAge: 16, blockedByCommunicationLimits: true)
    private let button = UIButton(type: .system)

    init(manager: AgeAssuranceManager) {
        self.manager = manager
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        button.setTitle("Open messages", for: .normal)
        button.addTarget(self, action: #selector(openMessages), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            button.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        observeAccess()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        check()
    }

    func check() {
        guard viewIfLoaded?.window?.isKeyWindow == true else { return }
        Task { await manager.check(in: .viewController(self)) }
    }

    private var canMessage: Bool {
        guard let policy else { return false }
        return manager.decision(for: policy).isAllowed
    }

    private func observeAccess() {
        withObservationTracking {
            button.isEnabled = canMessage
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeAccess() }
        }
    }

    @objc private func openMessages() {
        guard canMessage else { return }
        // Present the host app’s messaging screen here.
    }
}
```

In your scene delegate, install `MessagesController(manager: appManager)` as the window’s root controller or push it onto your navigation stack. Call its `check()` from `sceneDidBecomeActive(_:)` when visible in case the scene was inactive at first appearance. The [UIKit sample](Examples/Demo/UIKitDemo.swift) shows both callbacks. Observation tracking fires once before the property changes. The main-actor task reads the new result and subscribes again.

For an intentional retry, call `manager.invalidate()` followed by `check()`. Do not invalidate on every appearance. If your app uses both UI frameworks, inject the same manager into the SwiftUI hierarchy and UIKit controllers.

## AppKit

In AppKit use the initiating window from NSWindowDelegate.

```swift
func windowDidBecomeKey(_ notification: Notification) {
    guard let window = notification.object as? NSWindow else { return }
    Task { await manager.check(in: .window(window)) }
}
```

See [Integration.swift](Examples/Integration.swift) for complete examples and a PermissionKit listener. Retain the window delegate. Retry after dismissal if a sheet or another modal made the presenter unavailable. No global window lookup is used.

## Requests and lifecycle

- As of 1.0.1, the default `.system` policy requests gates 13, 16 and 18 only when Apple reports `.declaredAgeRangeRequired`. General eligibility, significant-change obligations and unrecognized features alone never trigger a request.
- On iOS, a known feature set without that requirement returns `.notRequired`. When the feature list is unavailable (including 26.2–26.3), negative eligibility returns `.notRequired` and positive or missing eligibility returns `.temporarilyUnavailable(.requirementsUnknown)`. Unknown features without an explicit age requirement and inconclusive macOS signals also leave requirements unresolved.
- Choose `AgeAssuranceManager(policy: .required)` for a reviewed requirement even without positive signals, or `.notRequired` for an explicit exemption. Both still check platform support and query available signals. A failed regulatory lookup surfaces an error. Never derive a legal exemption solely from system eligibility.
- State starts at notDetermined and moves through checking. A completed request produces ageRangeAvailable or sharingDeclined. Unsupported systems, transient failures and request failures remain distinct. Only ageRangeAvailable carries age data. Neither notRequired nor a declined response proves adulthood.
- Overlapping calls share one operation. Completed checks, including declines and errors, remain in memory. A missing presenter may be retried with check. For a deliberate retry, a relevant account or control change, or a policy-defined refresh, call `manager.invalidate()`. SwiftUI checks again in an active window. Imperative hosts call check again. Invalidation clears data immediately and discards late responses. It cannot dismiss Apple’s UI. Prefer a fresh manager on account switch.
- The package does not monitor account changes or revocation automatically. Connect host lifecycle and revocation handling. Avoid repeated prompts on every foreground transition or after refusal.

## Feature rules

Apple may override gates. Inclusive bounds are retained even when malformed. A missing lower or upper endpoint is open. Both missing, reversed, negative or cross-category ranges yield unknown. A range of 15–19 can establish a minimum of 13 but cannot establish 18. No exact age is inferred.

Example rules for a throwing configuration function, subject to app-specific review:

```swift
let ai = try FeaturePolicy(minimumAge: 16)
let advertising = try FeaturePolicy(minimumAge: 18, requiresConfirmedDeclaration: true)
let profiles = try FeaturePolicy(minimumAge: 16)
let messaging = try FeaturePolicy(minimumAge: 13, blockedByCommunicationLimits: true)
let location = try FeaturePolicy(minimumAge: 18)
let communityPosts = try FeaturePolicy(minimumAge: 16)
let externalSharing = try FeaturePolicy(minimumAge: 18)
let purchases = try FeaturePolicy(minimumAge: 18)
let optionalHints = try FeaturePolicy(minimumAge: 13, unknownAge: .allow)
```

Leave ordinary features ungated. Unknown defaults to deny. An explicit allow produces allowedByUnknownAgePolicy when the threshold is unresolved, including while checking. It cannot override a known underage result. Confirmation and communication safeguards deny when the required evidence is missing. Communication limits here block the entire configured feature. Use PermissionKit separately for contact-specific decisions. Age checks do not replace purchase authorization or tracking consent.

## Significant updates

The host determines whether a release is significant and pending for this installation. Track handled versions, pending questions and revocations per account. Consult [Apple’s implementation example](https://developer.apple.com/documentation/declaredagerange/implementing-age-assurance-and-permissions).

1. After the check, inspect `manager.significantUpdateRequirement`. Keep the affected change pending for requirementsUnknown, ageInformationRequired or confirmedAgeRequired. Resolve missing evidence through the appropriate system or host process.
2. For parentalConsent on 26.2+, create a PermissionQuestion with SignificantAppUpdateTopic. Record its ID before transferring it to `requestParentalConsent(_:in:)`. Start the AskCenter response listener at launch. Match the ID and account/version, then handle approval, denial and revocation. Sending a question never grants access. The example keeps IDs in memory for illustration.
3. For adultAcknowledgment on iOS/iPadOS 26.4+, await `manager.acknowledgeSignificantUpdate(description: change, in: .viewController(self))`. Keep errors pending. Apple provides no equivalent acknowledgment API on native macOS. Resolve that case through a reviewed host flow.
4. Serialize update UI in the host and deduplicate across windows. Mark completion only after the applicable outcome. A notRequired result describes the available update flags.

## Privacy and testing

No dates of birth, identity documents, analytics, logs, disk cache or package network requests. Apple manages system interactions. Legacy confirmation methods are collapsed into legacyConfirmed. Keep results out of host diagnostics, analytics, screenshots and persistent profiles.

Run `swift test`, `swift test -c release` and `xcodebuild test -scheme AgeAssuranceKit -destination 'platform=iOS Simulator,name=iPhone 17'` with an installed simulator. For a preview inject `MockAgeAssuranceProvider(response: .success(.sharing(.init(lowerBound: 13, upperBound: 15))))` via the manager’s provider argument. Tests can call `check(in: .preview)`. The Apple provider rejects that context.

For [Apple Sandbox testing](https://developer.apple.com/documentation/storekit/testing-age-assurance-in-sandbox), install a signed development host on a supported device with Developer Mode enabled. Open Settings → Developer → Sandbox Apple Account, sign in with a sandbox tester, select the account and choose Manage → Age Assurance. Select a scenario and start a fresh session. Compare the returned bounds, declaration, update requirement and PermissionKit decision with Apple’s table. Exercise all four bands, unconfirmed adults, approval and denial. Use Revoke App Consent to test the host’s revocation path. Also check unregulated sharing, refusal, offline recovery, window switching and older OS fallback. Mock tests cannot validate provisioning or system sheets.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| SwiftUI cannot find the manager | Put `.ageAssurance(manager)` above the first environment reader, including in previews. |
| Status stays notDetermined | Mount the modifier in a key window or call check from the visible controller after activation. |
| presentationContextUnavailable | Dismiss competing sheets and retry with the active window or controller. |
| No system prompt | Check mock mode, OS availability, regulatory signals and the current session status. Apple can share a range automatically. |
| requirementsUnknown on macOS | Resolve the request policy with your app’s regional review. A false eligibility signal alone is inconclusive. |
| Repeated network failure in the example | Select another simulated account to end the failure scenario. |
| Unsupported modules at compile time | Check the selected Xcode installation and SDK versions with `xcodebuild -version` and `xcodebuild -showsdks`. |

## Contributing

Open a pull request against `main`. Use focused commit messages such as `fix: clear stale decisions on account switch`. Both CI checks and one approving review are required before merge.

Run the package tests in debug and release, then press **⌘U** in each demo scheme on an iOS simulator. The [UI test](Examples/Demo/DemoUITests.swift) exercises the same account change in both apps. The [public API tests](Tests/AgeAssuranceKitTests/HostIntegrationTests.swift) import the package like a client and cover re-evaluation, observation and retries. Use synthetic scenarios in tests and bug reports. Include the OS, Xcode version and steps to reproduce without personal account details.

### Publishing a package release

1. Branch from current `main`. Use a focused branch such as `fix/age-request-policy` or `docs/release-history`. Prepare a release on `release/X.Y.Z` with a commit such as `release: publish AgeAssuranceKit X.Y.Z`.
2. Use [three-part semantic versions](https://docs.swift.org/main/documentation/packagemanagerdocs/releasingpublishingapackage/) without a prefix. Increment the patch for a compatible fix, the minor version for a compatible feature and the major version for a breaking change.
3. Update the [changelog](CHANGELOG.md), installation examples and release link. Include the UTC release date, user-visible changes, compatibility notes and migration steps.
4. Open a PR into `main`. Wait for one approving review and successful **macOS package** and **iOS package and demos** checks. Merge through the PR.
5. Create an annotated tag on the reviewed merge commit with `git tag -a X.Y.Z <merge-sha> -m "AgeAssuranceKit X.Y.Z"`. Push only that tag. Publish the matching GitHub release from the existing tag using the changelog entry.
6. Verify the tag resolves to the reviewed commit and Swift Package Manager resolves the intended version. Leave published tags in place and ship corrections in a new release.

## Release checklist

- [ ] Review regional duties, age gates, applicable dates, exemptions and significant changes with counsel.
- [ ] Select the request policy for each platform and document unknown-age behavior for each sensitive feature.
- [ ] Verify production signing and test positive, negative, missing and changing signals.
- [ ] Exercise account changes, pending approvals, denial, revocation and interrupted presentations.
- [ ] Audit data handling and repeat the review when Apple APIs or regional requirements change.

## License

AgeAssuranceKit and the examples are distributed under the [MIT License](LICENSE). Copyright © 2026 That iOS Developer.
