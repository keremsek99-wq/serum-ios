# iOS 27 SDK readiness

## Deadline
App Store Connect returned warning **90725** when build 12 was uploaded on 2026-11-29:

> This app was built with the iOS 26.5 SDK. Starting April 2027, iOS and iPadOS apps must be built with the iOS 27 SDK or later, included in Xcode 27 or later, in order to be uploaded to App Store Connect or submitted for distribution.

From April 2027, App Store Connect rejects uploads built with Xcode 26. Builds already in TestFlight or on the App Store are not affected.

## Current toolchain
| Workflow | Runner | Xcode / SDK |
| --- | --- | --- |
| `testflight.yml` | `macos-26` | Xcode 26.6, iOS 26.5 SDK (the runner default) |
| `build.yml`, `l10n.yml`, `appstore-screenshots.yml` | `macos-15` | runner default Xcode 16.x |

`testflight.yml` does not pin an Xcode version. It builds with whatever the `macos-26` image defines as its default.

## Plan
1. **When Xcode 27 appears on GitHub's macOS runner images** (see the runner-images README for `macos-26`, or a later image), add a step to `testflight.yml` before "Generate the Xcode project":
   ```yaml
   - name: Select Xcode 27
     run: sudo xcode-select -s /Applications/Xcode_27.0.app
   ```
   Use the exact path listed in the image README. Do the same in `build.yml` so CI tests run on the shipping SDK, moving it off `macos-15`.
2. **Build once on a branch with the new SDK** and fix new warnings. Areas most likely to change between SDKs:
   - SwiftData: `SerumMigrationPlan`, schema V1–V5 (`testV2StoreMigratesAndKeepsExistingDoses` must stay green)
   - WidgetKit, App Intents: `SerumWidget`, `LogDoseIntent`
   - StoreKit 2: `PlusEntitlement`, `Products.storekit`
   - HealthKit authorization: `HealthBridge`
   - Swift language mode: the project uses `SWIFT_VERSION 5.9`. A newer Xcode keeps Swift 5 mode, but strict-concurrency warnings may grow.
3. **Deployment target:** the project targets iOS 17.0. The iOS 27 SDK can still build for iOS 17 unless Apple raises the minimum. Check the Xcode 27 release notes for the supported deployment range.
4. **Upload a TestFlight build with Xcode 27 well before April 2027.** Smoke-test reminders, the widget, backup and restore, and purchases in the sandbox.

## Not needed now
No code change is required for the iOS 26 SDK builds that ship today.
