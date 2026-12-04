# Each recipe is the one definition of its check: CI runs these rather than repeating them.

package := "Packages/PhotoCleanupKit"
# Derived data inside the checkout, so worktrees building at once don't share one.
xcode := "-project PhotoCleanup.xcodeproj -scheme PhotoCleanup -destination platform=macOS -derivedDataPath .build/xcode"

# List the recipes
default:
    @just --list

# Lint everything
lint:
    shellcheck .claude/hooks/*.sh
    swift format lint --strict --recursive --parallel .

# Format every Swift file in place
fmt:
    swift format --in-place --recursive --parallel .

# Build the app
build:
    xcodebuild build -quiet {{xcode}}

# Run every test but the UI tests, which only build
test:
    .claude/hooks/photos-guard.test.sh
    swift test --package-path {{package}}
    # Building for iOS is what catches an AppKit import in the package; a macOS build allows it.
    cd {{package}} && xcodebuild build -quiet -scheme PhotoCleanupKit \
        -destination 'generic/platform=iOS' -derivedDataPath .build/xcode
    xcodebuild build-for-testing -quiet {{xcode}}

# Run the UI tests. They need macOS's Automation Mode, which asks for an admin password, so run
# them locally only when asked; CI runs them on every PR.
test-ui:
    xcodebuild test -quiet {{xcode}}
