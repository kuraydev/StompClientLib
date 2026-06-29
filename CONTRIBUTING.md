# Contributing to StompClientLib

Thanks for taking the time to contribute! This document explains how to set up
the project, the conventions we follow, and how to get a change merged.

## Getting started

```bash
git clone https://github.com/kuraydev/StompClientLib.git
cd StompClientLib/StompClientLibExample
pod install
open StompClientLibExample.xcworkspace
```

The library source lives in `StompClientLib/Classes/`. The wire-format core
(`StompFrame.swift`) is pure Foundation and is unit tested in
`StompClientLibExample/StompClientLibExampleTests/`.

## Running the checks locally

The same checks run in CI (`.github/workflows/ci.yml`):

```bash
# Lint
swiftlint lint --strict

# Validate the podspec
pod lib lint StompClientLib.podspec --allow-warnings

# Build & test the example app
cd StompClientLibExample
xcodebuild test \
  -workspace StompClientLibExample.xcworkspace \
  -scheme StompClientLibExample \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```

## Pull request guidelines

- Branch off `master` and open the PR against `master`.
- Keep the **public API stable.** Exported type names, the `StompClientLibDelegate`
  method signatures, public method names, and their default values are a contract
  for existing CocoaPods consumers. Any source-breaking change must be called out
  explicitly and warrants a major version bump.
- Preserve **Objective-C run-time compatibility** (`@objc` / `@objcMembers`) — it
  is an advertised feature.
- Use [Conventional Commits](https://www.conventionalcommits.org/) for commit
  messages (e.g. `fix:`, `feat:`, `docs:`, `chore:`).
- Add or update tests for any behavioural change.
- Update `CHANGELOG.md` under `## [Unreleased]`.

## Reporting bugs

Open an issue using the bug-report template and include the STOMP broker you are
connecting to (e.g. Spring Boot), the deployment target, and a minimal repro.
