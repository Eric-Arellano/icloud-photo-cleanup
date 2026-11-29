# Each recipe is the one definition of its check: CI runs these rather than repeating them.

package := "Packages/PhotoCleanupKit"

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

# Run every test
test:
    .claude/hooks/photos-guard.test.sh
    swift test --package-path {{package}}
    # Building for iOS is what catches an AppKit import in the package; a macOS build allows it.
    cd {{package}} && xcodebuild build -quiet -scheme PhotoCleanupKit \
        -destination 'generic/platform=iOS' -derivedDataPath .build/xcode
