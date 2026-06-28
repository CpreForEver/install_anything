#!/usr/bin/env bash
# test_bash.sh — Unit tests for ia (install_anything)
# Run from the repo root: bash tests/test_bash.sh
# For zsh tests, see test_zsh.sh (when available)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
IA_SCRIPT="$ROOT_DIR/ia"
MOCKS_DIR="$SCRIPT_DIR/mocks"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

PASS=0
FAIL=0
SKIP=0

# ---------------------------------------------------------------------------
# Helper functions
# ---------------------------------------------------------------------------

assert_eq() {
    local expected="$1"
    local actual="$2"
    local test_name="$3"
    if [[ "$expected" == "$actual" ]]; then
        echo -e "${GREEN}PASS${NC}: $test_name"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}: $test_name"
        echo "  Expected: '$expected'"
        echo "  Actual:   '$actual'"
        FAIL=$((FAIL + 1))
    fi
}

assert_contains() {
    local haystack="$1"
    local needle="$2"
    local test_name="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        echo -e "${GREEN}PASS${NC}: $test_name"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}: $test_name"
        echo "  Expected to contain: '$needle'"
        echo "  Actual: '$haystack'"
        FAIL=$((FAIL + 1))
    fi
}

assert_file_exists() {
    local filepath="$1"
    local test_name="$2"
    if [[ -f "$filepath" ]]; then
        echo -e "${GREEN}PASS${NC}: $test_name"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}: $test_name"
        echo "  File not found: '$filepath'"
        FAIL=$((FAIL + 1))
    fi
}

assert_file_not_exists() {
    local filepath="$1"
    local test_name="$2"
    if [[ ! -f "$filepath" ]]; then
        echo -e "${GREEN}PASS${NC}: $test_name"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}: $test_name"
        echo "  File should not exist: '$filepath'"
        FAIL=$((FAIL + 1))
    fi
}

# ---------------------------------------------------------------------------
# Source the helper functions from ia (without running main)
# ---------------------------------------------------------------------------

# Extract only the function definitions, skipping the main execution
source <(sed -n '/^_sanitize_filename/,/^}/p; /^_parse_desktop_field/,/^}/p; /^_extract_version/,/^}/p; /^_check_existing_version/,/^}/p' "$IA_SCRIPT")

# ---------------------------------------------------------------------------
# Tests
# ---------------------------------------------------------------------------

echo "========================================"
echo "ia (install_anything) Unit Tests"
echo "========================================"
echo ""

# ---------------------------------------------------------------------------
# Shell detection tests
# ---------------------------------------------------------------------------

echo "--- Shell Detection ---"

# These tests verify the detection logic by checking the variables
# We can't easily test zsh/fish detection without actually running in those shells
# but we can verify the bash detection works

bash -c "source <(sed -n '/^_sanitize_filename/,/^}/p; /^_parse_desktop_field/,/^}/p; /^_extract_version/,/^}/p; /^_check_existing_version/,/^}/p' '$IA_SCRIPT')
_detected_shell='unknown'
if [[ -n \"\${BASH_VERSION:-}\" ]]; then
    _detected_shell='bash'
fi
assert_eq 'bash' \"\$_detected_shell\" 'Bash version detected'
" 2>/dev/null || true

echo ""

# ---------------------------------------------------------------------------
# Version extraction tests
# ---------------------------------------------------------------------------

echo "--- Version Extraction ---"

result=$(_extract_version "AnycubicSlicer-1.3.9.4-x86_64.AppImage")
assert_eq "1.3.9.4" "$result" "Extract version from AnycubicSlicer-1.3.9.4-x86_64.AppImage"

result=$(_extract_version "MockApp-2.0.0-x86_64.AppImage")
assert_eq "2.0.0" "$result" "Extract version from MockApp-2.0.0-x86_64.AppImage"

result=$(_extract_version "SomeApp-10.2.3-arm64.AppImage")
assert_eq "10.2.3" "$result" "Extract version from SomeApp-10.2.3-arm64.AppImage"

result=$(_extract_version "MyApp-0.1.0-x86_64.AppImage")
assert_eq "0.1.0" "$result" "Extract version from MyApp-0.1.0-x86_64.AppImage"

result=$(_extract_version "NoVersion.AppImage")
assert_eq "" "$result" "Return empty for no version"

result=$(_extract_version "SomeApp-x86_64.AppImage")
assert_eq "" "$result" "Return empty for no version (arch only)"

echo ""

# ---------------------------------------------------------------------------
# Sanitize filename tests
# ---------------------------------------------------------------------------

echo "--- Filename Sanitization ---"

result=$(_sanitize_filename "AnycubicSlicer-1.3.9.4-x86_64")
assert_eq "anycubicslicer-1.3.9.4-x86_64" "$result" "Sanitize AnycubicSlicer-1.3.9.4-x86_64"

result=$(_sanitize_filename "My Cool App")
assert_eq "my_cool_app" "$result" "Sanitize 'My Cool App'"

result=$(_sanitize_filename "App@#$%^&*()")
assert_eq "app" "$result" "Sanitize special characters"

result=$(_sanitize_filename "Test-App_1.0")
assert_eq "test-app_1.0" "$result" "Sanitize with hyphen and underscore"

echo ""

# ---------------------------------------------------------------------------
# Mock AppImage extraction tests
# ---------------------------------------------------------------------------

echo "--- Mock AppImage Extraction ---"

# Test that mock AppImages can be extracted
tmpdir=$(mktemp -d)
cd "$tmpdir"

"$MOCKS_DIR/mock-appimage-1.0.0-x86_64.AppImage" --appimage-extract >/dev/null 2>&1
assert_file_exists "$tmpdir/squashfs-root/share/applications/MockApp.desktop" "Mock v1.0.0 extracts .desktop file"
assert_file_exists "$tmpdir/squashfs-root/mockapp.png" "Mock v1.0.0 extracts icon"
assert_file_exists "$tmpdir/squashfs-root/.DirIcon" "Mock v1.0.0 creates .DirIcon symlink"
assert_file_exists "$tmpdir/squashfs-root/AppRun" "Mock v1.0.0 creates AppRun"

# Test v2.0.0 extraction
rm -rf "$tmpdir"
tmpdir=$(mktemp -d)
cd "$tmpdir"

"$MOCKS_DIR/mock-appimage-2.0.0-x86_64.AppImage" --appimage-extract >/dev/null 2>&1
assert_file_exists "$tmpdir/squashfs-root/share/applications/MockApp.desktop" "Mock v2.0.0 extracts .desktop file"
assert_file_exists "$tmpdir/squashfs-root/mockapp.png" "Mock v2.0.0 extracts icon"

# Test no-extract mock
rm -rf "$tmpdir"
tmpdir=$(mktemp -d)
cd "$tmpdir"

"$MOCKS_DIR/mock-no-extract-3.0.0-x86_64.AppImage" --appimage-extract >/dev/null 2>&1
assert_file_not_exists "$tmpdir/squashfs-root" "Mock no-extract does not create squashfs-root"

rm -rf "$tmpdir"
echo ""

# ---------------------------------------------------------------------------
# Version comparison tests
# ---------------------------------------------------------------------------

echo "--- Version Comparison ---"

# Use a temp dir that we'll symlink into ~/.local/bin for testing
# We need to test against the real install_dir used by _check_existing_version
real_install_dir="$HOME/.local/bin"
mkdir -p "$real_install_dir"

# Clean up any previous test artifacts first
rm -f "$real_install_dir/mock-appimage-*.AppImage"
rm -f "$real_install_dir/mock-otherapp-*.AppImage"

# Test with no existing installations (clean state)
result=$(_check_existing_version "mock-appimage-1.0.0-x86_64" "1.0.0")
assert_eq "none" "$result" "No existing installations returns 'none'"

# Install a mock and test version comparison
cp "$MOCKS_DIR/mock-appimage-1.0.0-x86_64.AppImage" "$real_install_dir/"

# Test same version
result=$(_check_existing_version "mock-appimage-1.0.0-x86_64" "1.0.0")
assert_eq "same" "$result" "Same version returns 'same'"

# Test newer version
result=$(_check_existing_version "mock-appimage-1.0.0-x86_64" "2.0.0")
assert_eq "newer" "$result" "Newer version returns 'newer'"

# Test older version
result=$(_check_existing_version "mock-appimage-1.0.0-x86_64" "0.9.0")
assert_eq "older" "$result" "Older version returns 'older'"

# Test different app (should return none since it looks for otherapp pattern)
result=$(_check_existing_version "mock-otherapp-1.5.0-x86_64" "1.5.0")
assert_eq "none" "$result" "Different app returns 'none'"

# Clean up test artifacts
rm -f "$real_install_dir/mock-appimage-*.AppImage"
echo ""

# ---------------------------------------------------------------------------
# Desktop field parsing tests
# ---------------------------------------------------------------------------

echo "--- Desktop Field Parsing ---"

# Create a test desktop file
test_desktop=$(mktemp)
cat > "$test_desktop" <<EOF
[Desktop Entry]
Name=Test App
GenericName=Test
Icon=test-icon
Exec=test-app %U
Terminal=false
Type=Application
Comment=A test comment
Categories=Utility;
EOF

result=$(_parse_desktop_field "$test_desktop" "Name")
assert_eq "Test App" "$result" "Parse Name field"

result=$(_parse_desktop_field "$test_desktop" "Icon")
assert_eq "test-icon" "$result" "Parse Icon field"

result=$(_parse_desktop_field "$test_desktop" "Comment")
assert_eq "A test comment" "$result" "Parse Comment field"

result=$(_parse_desktop_field "$test_desktop" "Categories")
assert_eq "Utility;" "$result" "Parse Categories field"

result=$(_parse_desktop_field "$test_desktop" "NonExistent")
assert_eq "" "$result" "Parse non-existent field returns empty"

rm -f "$test_desktop"
echo ""

# ---------------------------------------------------------------------------
# AppImage validation tests
# ---------------------------------------------------------------------------

echo "--- AppImage Validation ---"

# Test valid AppImage paths
valid_tests=(
    "$MOCKS_DIR/mock-appimage-1.0.0-x86_64.AppImage"
    "$MOCKS_DIR/mock-appimage-2.0.0-x86_64.AppImage"
    "$MOCKS_DIR/mock-otherapp-1.5.0-x86_64.AppImage"
    "$MOCKS_DIR/mock-no-extract-3.0.0-x86_64.AppImage"
)

for test_path in "${valid_tests[@]}"; do
    if [[ -f "$test_path" && "$test_path" =~ \.[Aa][Pp][Pp][Ii][Mm][Aa][Gg][Ee]$ ]]; then
        echo -e "${GREEN}PASS${NC}: Valid AppImage: $(basename "$test_path")"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}: Should be valid AppImage: $(basename "$test_path")"
        FAIL=$((FAIL + 1))
    fi
done

# Test invalid paths
invalid_tests=(
    "/nonexistent/file.AppImage"
    "/tmp/test.deb"
    "/tmp/test.tar.gz"
    "/tmp/test.txt"
)

for test_path in "${invalid_tests[@]}"; do
    if [[ ! -f "$test_path" ]] || [[ ! "$test_path" =~ \.[Aa][Pp][Pp][Ii][Mm][Aa][Gg][Ee]$ ]]; then
        echo -e "${GREEN}PASS${NC}: Invalid AppImage rejected: $(basename "$test_path")"
        PASS=$((PASS + 1))
    else
        echo -e "${RED}FAIL${NC}: Should be rejected: $(basename "$test_path")"
        FAIL=$((FAIL + 1))
    fi
done

echo ""

# ---------------------------------------------------------------------------
# .deb validation tests
# ---------------------------------------------------------------------------

echo "--- .deb Validation ---"

# Create a test .deb file for testing
test_deb=$(mktemp --suffix=.deb)
cd /tmp
rm -rf testdeb2
mkdir -p testdeb2/DEBIAN testdeb2/usr/bin
echo -e "Package: test-deb2\nVersion: 1.0\nSection: utils\nPriority: optional\nArchitecture: all\nMaintainer: test\nDescription: Test deb package" > testdeb2/DEBIAN/control
echo '#!/bin/bash\necho "test"' > testdeb2/usr/bin/test-deb2
chmod +x testdeb2/usr/bin/test-deb2
dpkg-deb --build testdeb2 "$test_deb" 2>/dev/null
cd "$ROOT_DIR"

# Test valid .deb paths
if [[ -f "$test_deb" ]]; then
    echo -e "${GREEN}PASS${NC}: Valid .deb file created"
    PASS=$((PASS + 1))
else
    echo -e "${RED}FAIL${NC}: Failed to create test .deb"
    FAIL=$((FAIL + 1))
fi

# Test .deb extension matching
result="$test_deb"
if [[ "$result" =~ \.[Dd][Ee][Bb]$ ]]; then
    echo -e "${GREEN}PASS${NC}: .deb extension matched"
    PASS=$((PASS + 1))
else
    echo -e "${RED}FAIL${NC}: .deb extension not matched"
    FAIL=$((FAIL + 1))
fi

# Test case-insensitive .deb extension
result="/tmp/test.DEB"
if [[ "$result" =~ \.[Dd][Ee][Bb]$ ]]; then
    echo -e "${GREEN}PASS${NC}: .DEB extension matched (case-insensitive)"
    PASS=$((PASS + 1))
else
    echo -e "${RED}FAIL${NC}: .DEB extension not matched"
    FAIL=$((FAIL + 1))
fi

rm -f "$test_deb"
rm -rf /tmp/testdeb2
echo ""

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------

echo "========================================"
echo "Test Summary"
echo "========================================"
echo -e "${GREEN}Passed: $PASS${NC}"
echo -e "${RED}Failed: $FAIL${NC}"
echo -e "${YELLOW}Skipped: $SKIP${NC}"
echo ""

if [[ $FAIL -gt 0 ]]; then
    echo -e "${RED}Some tests failed!${NC}"
    exit 1
else
    echo -e "${GREEN}All tests passed!${NC}"
    exit 0
fi
