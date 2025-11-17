#!/bin/bash

# Script to get a registration token for a runner group
# This makes it easier to register runners without using the GitHub UI

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default values
GITHUB_ORG=""
GITHUB_TOKEN=""
RUNNER_GROUP_ID=""
RUNNER_NAME=""

# Function to print colored output
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to display usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Get a registration token for a GitHub Actions runner group.

Required Options:
    --org ORGANIZATION       GitHub organization name
    --token TOKEN            GitHub Personal Access Token
    --runner-group-id ID     Runner group ID (from Terraform output)

Optional Options:
    --name NAME              Runner name (for token name)
    --help                   Show this help message

Example:
    $0 \\
        --org my-org \\
        --token ghp_xxxxxxxxxxxx \\
        --runner-group-id 123 \\
        --name team-a-runner-1

EOF
    exit 1
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --org)
            GITHUB_ORG="$2"
            shift 2
            ;;
        --token)
            GITHUB_TOKEN="$2"
            shift 2
            ;;
        --runner-group-id)
            RUNNER_GROUP_ID="$2"
            shift 2
            ;;
        --name)
            RUNNER_NAME="$2"
            shift 2
            ;;
        --help)
            usage
            ;;
        *)
            print_error "Unknown option: $1"
            usage
            ;;
    esac
done

# Validate required parameters
if [[ -z "$GITHUB_ORG" ]] || [[ -z "$GITHUB_TOKEN" ]] || [[ -z "$RUNNER_GROUP_ID" ]]; then
    print_error "Missing required parameters"
    usage
fi

# Check if jq is installed
if ! command -v jq &> /dev/null; then
    print_error "jq is required but not installed. Install it with: brew install jq (macOS) or apt-get install jq (Linux)"
    exit 1
fi

# Get registration token
print_info "Requesting registration token for runner group $RUNNER_GROUP_ID..."

TOKEN_RESPONSE=$(curl -s -X POST \
  -H "Authorization: token ${GITHUB_TOKEN}" \
  -H "Accept: application/vnd.github.v3+json" \
  "https://api.github.com/orgs/${GITHUB_ORG}/actions/runner-groups/${RUNNER_GROUP_ID}/registration-token")

REGISTRATION_TOKEN=$(echo "$TOKEN_RESPONSE" | jq -r '.token')

if [[ "$REGISTRATION_TOKEN" == "null" ]] || [[ -z "$REGISTRATION_TOKEN" ]]; then
    print_error "Failed to get registration token"
    echo "$TOKEN_RESPONSE" | jq '.'
    exit 1
fi

print_info "Registration token obtained successfully!"
echo ""
echo "Registration Token: $REGISTRATION_TOKEN"
echo ""
print_info "⚠️  This token expires in 1 hour. Use it immediately to register your runner."
echo ""
print_info "To register a runner, use:"
echo "  ./scripts/install-runner.sh \\"
echo "    --org $GITHUB_ORG \\"
echo "    --token $REGISTRATION_TOKEN \\"
echo "    --runner-group-id $RUNNER_GROUP_ID \\"
if [[ -n "$RUNNER_NAME" ]]; then
    echo "    --name $RUNNER_NAME \\"
fi
echo "    --labels \"team-label,linux\""

