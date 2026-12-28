# AgeAssuranceKit changelog

This file records changes that matter to apps integrating AgeAssuranceKit. Versions follow [Semantic Versioning](https://semver.org/). Dates use UTC.

## [1.0.1] – 2026-12-28

### Fixed

- The default `.system` policy requests an age range only when Apple reports `.declaredAgeRangeRequired`. In 1.0.0, general eligibility, a significant-change obligation or an unrecognized regulatory feature could trigger a request on its own.
- An eligibility lookup failure now surfaces an error unless the feature list already establishes an explicit age-range requirement.

### Upgrade notes

- Apps using `AgeAssuranceManager()` receive the fix by updating the Swift package. The public API, 13/16/18 gates and explicit `.required` and `.notRequired` overrides are unchanged.
- Positive eligibility without a feature list, including on 26.2–26.3, now returns `.temporarilyUnavailable(.requirementsUnknown)`. So does an unknown feature without an explicit age-range requirement. Keep protections in place when age is unknown.
- On iOS and iPadOS, a known feature list containing only significant-change requirements returns `.notRequired` for the age request. Continue to evaluate significant changes separately. A skipped request does not establish adulthood.

### Examples and tests

- Updated simulated accounts to specify the age-range requirement explicitly.
- Added tests that count requests for empty, unknown, significant-change and combined feature sets with each eligibility state.

[Release notes](https://github.com/philmartin83/AgeAssuranceKit/releases/tag/1.0.1) · [Compare 1.0.0 and 1.0.1](https://github.com/philmartin83/AgeAssuranceKit/compare/1.0.0...1.0.1)

## [1.0.0] – 2026-12-27

### Added

- First public Swift 6 package for iOS, iPadOS and macOS with SwiftUI, UIKit and AppKit integration examples.
- An observable manager for Apple’s Declared Age Range service, including sharing decisions, unsupported systems and recoverable errors.
- Feature policies for age ranges, declaration methods and parental controls, plus support for evaluating significant updates and using PermissionKit.
- A mock provider and runnable SwiftUI and UIKit demos for testing without live account data.

[1.0.1]: https://github.com/philmartin83/AgeAssuranceKit/releases/tag/1.0.1
[1.0.0]: https://github.com/philmartin83/AgeAssuranceKit/releases/tag/1.0.0
