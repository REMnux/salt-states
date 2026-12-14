#!/bin/bash
#
# Cast Release Script for REMnux
#
# Usage:
#   export COSIGN_PASSWORD="..." GITHUB_TOKEN="..."
#   export CLOUDFLARE_API_TOKEN="..." CLOUDFLARE_ACCOUNT_ID="..."
#   .ci/release.sh
#
# Requirements:
#   - cast v1.0.0+
#   - cosign v2.x or v3.x (script auto-detects; Cast v1.0.0 may need updating for v3.x)
#   - git, jq, curl, shasum, python3, npx
#
# This script:
#   1. Checks that required binaries are installed
#   2. Validates that required environment variables are set
#   3. Checks that cosign.key exists
#   4. Validates the Cosign password
#   5. Checks that master matches origin/master
#   6. Computes the next version tag (vYYYY.W.R format)
#   7. Updates VERSION file, creates and pushes the git tag
#   8. Runs cast release
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"

cd "$REPO_ROOT"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo_error() { echo -e "${RED}ERROR: $1${NC}" >&2; }
echo_success() { echo -e "${GREEN}$1${NC}"; }
echo_info() { echo -e "${YELLOW}$1${NC}"; }

# Step 1: Check required binaries
echo_info "==> Checking required binaries..."

for cmd in cast cosign git jq curl shasum python3 npx; do
    if ! command -v "$cmd" &> /dev/null; then
        echo_error "$cmd is not installed or not in PATH"
        exit 1
    fi
done

# Detect Cosign version
COSIGN_VERSION=$(cosign version 2>&1 | grep -oE 'v[0-9]+\.[0-9]+\.[0-9]+' | head -1)
COSIGN_MAJOR=$(echo "$COSIGN_VERSION" | cut -d. -f1 | tr -d 'v')

# Stop on Cosign v3.x before anything is tagged. Cast signs checksums.txt with
# --output-signature and --tlog-upload=false, which Cosign v3.x rejects, so
# cast release would fail after the tag and an empty GitHub release exist.
if [ "$COSIGN_MAJOR" -ge 3 ] 2>/dev/null; then
    COSIGN_ARCH=$(uname -m | sed 's/x86_64/amd64/')
    echo_error "Cosign $COSIGN_VERSION found at $(command -v cosign), but cast release needs Cosign v2.x"
    echo "Put Cosign v2.4.1 earlier in PATH, then rerun this script:"
    echo "  curl -Lo ~/.local/bin/cosign https://github.com/sigstore/cosign/releases/download/v2.4.1/cosign-darwin-${COSIGN_ARCH}"
    echo "  chmod +x ~/.local/bin/cosign"
    exit 1
fi

echo_success "Required binaries found (Cosign $COSIGN_VERSION)"

# Step 2: Check required environment variables
echo_info "==> Checking environment variables..."

# Use ${VAR+x} to check if variable is set (even if empty)
if [ -z "${COSIGN_PASSWORD+x}" ]; then
    echo_error "COSIGN_PASSWORD environment variable is not set"
    echo "Usage:"
    echo "  export COSIGN_PASSWORD=\"...\" GITHUB_TOKEN=\"...\""
    echo "  .ci/release.sh"
    exit 1
fi

if [ -z "${GITHUB_TOKEN+x}" ] || [ -z "$GITHUB_TOKEN" ]; then
    echo_error "GITHUB_TOKEN environment variable is not set or empty"
    echo "Create a token at: https://github.com/settings/tokens"
    echo "Required scope: repo (or public_repo)"
    echo "Usage:"
    echo "  export COSIGN_PASSWORD=\"...\" GITHUB_TOKEN=\"...\""
    echo "  .ci/release.sh"
    exit 1
fi

echo_success "Environment variables are set"

# Step 3: Check required files exist
echo_info "==> Checking required files..."

if [ ! -f "cosign.key" ]; then
    echo_error "cosign.key not found in repository root"
    exit 1
fi

echo_success "Required key files found"

# Step 4: Validate Cosign password
echo_info "==> Validating Cosign password..."

# Use version-appropriate syntax for Cosign password validation
if [ "$COSIGN_MAJOR" -ge 3 ] 2>/dev/null; then
    # Cosign v3.x: Use --bundle flag (new bundle format)
    COSIGN_TEST_BUNDLE=$(mktemp)
    if ! echo "test" | cosign sign-blob --key cosign.key --yes --bundle "$COSIGN_TEST_BUNDLE" - > /dev/null 2>&1; then
        rm -f "$COSIGN_TEST_BUNDLE"
        echo_error "Cosign password is incorrect or cosign.key is invalid"
        exit 1
    fi
    rm -f "$COSIGN_TEST_BUNDLE"
else
    # Cosign v2.x: Use --output-signature and --tlog-upload=false
    if ! echo "test" | cosign sign-blob --key cosign.key --yes --output-signature /dev/null --tlog-upload=false - > /dev/null 2>&1; then
        echo_error "Cosign password is incorrect or cosign.key is invalid"
        exit 1
    fi
fi

echo_success "Cosign password validated"

# Step 5: Check that master matches origin/master. In step 7, the script commits
# VERSION on top of the local master and tags whatever HEAD is. With a stale or
# diverged checkout, either the push fails or the script tags a commit that
# origin doesn't have.
echo_info "==> Checking that master matches origin/master..."

git fetch --quiet --tags origin

BRANCH=$(git rev-parse --abbrev-ref HEAD)
if [ "$BRANCH" != "master" ]; then
    echo_error "Check out master before releasing (current branch: $BRANCH)"
    exit 1
fi

if [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/master)" ]; then
    AHEAD=$(git rev-list --count origin/master..HEAD)
    BEHIND=$(git rev-list --count HEAD..origin/master)
    echo_error "master is $AHEAD commit(s) ahead of origin/master and $BEHIND commit(s) behind it"
    echo "Make master match origin/master, then rerun this script:"
    echo "  If master is only behind: git pull --ff-only"
    echo "  If master is ahead: push the commits you want to release, or drop them with: git reset --keep origin/master"
    exit 1
fi

echo_success "master matches origin/master"

# Step 6: Compute the next version tag
echo_info "==> Computing next version tag..."

YEAR=$(date +%Y)
WEEK=$(date +%-V)

# Find the highest release number for this week
EXISTING_TAGS=$(git tag -l "v${YEAR}.${WEEK}.*" 2>/dev/null | sed 's/.*\.//' | sort -n | tail -1)

if [ -z "$EXISTING_TAGS" ]; then
    RELEASE_NUM=1
else
    RELEASE_NUM=$((EXISTING_TAGS + 1))
fi

TAG="v${YEAR}.${WEEK}.${RELEASE_NUM}"

echo_success "Next version tag: $TAG"

# Step 7: Update VERSION file and create tag
VERSION_FILE="remnux/VERSION"
if [ -f "$VERSION_FILE" ] && [ "$(cat "$VERSION_FILE")" != "$TAG" ]; then
    echo_info "==> Updating VERSION file..."
    echo "$TAG" > "$VERSION_FILE"
    git add "$VERSION_FILE"
    git commit -m "Updating VERSION to $TAG"
    git push origin master
fi

echo_info "==> Creating git tag..."
git tag "$TAG"

echo_info "==> Pushing tag to origin..."
git push origin --tags

echo_success "Tag $TAG pushed to origin"

# Step 8: Run cast release
echo_info "==> Running cast release..."
CHECKPOINT_DISABLE=1 cast release --rm-dist

echo ""
echo_success "============================================"
echo_success "Release $TAG completed successfully!"
echo_success "============================================"

