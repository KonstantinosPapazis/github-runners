#!/bin/bash

# Script to update GitHub registration tokens in AWS Secrets Manager
# This should be run periodically (e.g., via cron) or when tokens expire
# Registration tokens expire after 1 hour, so this needs to run frequently

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
GITHUB_ORG=""
GITHUB_TOKEN=""
AWS_REGION=""
TEAM_NAME=""
SECRET_NAME=""
RUNNER_GROUP_ID=""

# Function to print colored output
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_section() {
    echo -e "\n${BLUE}=== $1 ===${NC}\n"
}

# Function to display usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Update GitHub registration token in AWS Secrets Manager for ECS runners.

Required Options:
    --org ORGANIZATION       GitHub organization name
    --token TOKEN            GitHub Personal Access Token
    --region REGION          AWS region
    --team TEAM              Team name (e.g., team-a)
    --secret-name NAME       Secrets Manager secret name
    --runner-group-id ID     Runner group ID

Optional Options:
    --all-teams              Update tokens for all teams (requires Terraform outputs)
    --help                   Show this help message

Example:
    $0 \\
        --org my-org \\
        --token ghp_xxxxxxxxxxxx \\
        --region us-east-1 \\
        --team team-a \\
        --secret-name github-runners-team-a-runner-token \\
        --runner-group-id 123

EOF
    exit 1
}

# Parse command line arguments
ALL_TEAMS=false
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
        --region)
            AWS_REGION="$2"
            shift 2
            ;;
        --team)
            TEAM_NAME="$2"
            shift 2
            ;;
        --secret-name)
            SECRET_NAME="$2"
            shift 2
            ;;
        --runner-group-id)
            RUNNER_GROUP_ID="$2"
            shift 2
            ;;
        --all-teams)
            ALL_TEAMS=true
            shift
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

# Check if AWS CLI is installed
if ! command -v aws &> /dev/null; then
    print_error "AWS CLI is required but not installed"
    exit 1
fi

# Check if jq is installed
if ! command -v jq &> /dev/null; then
    print_error "jq is required but not installed"
    exit 1
fi

# Function to get registration token from GitHub
get_registration_token() {
    local org=$1
    local token=$2
    local group_id=$3

    print_info "Requesting registration token for runner group $group_id..."
    
    local response=$(curl -s -X POST \
        -H "Authorization: token ${token}" \
        -H "Accept: application/vnd.github.v3+json" \
        "https://api.github.com/orgs/${org}/actions/runner-groups/${group_id}/registration-token")

    local reg_token=$(echo "$response" | jq -r '.token')

    if [[ "$reg_token" == "null" ]] || [[ -z "$reg_token" ]]; then
        print_error "Failed to get registration token"
        echo "$response" | jq '.'
        return 1
    fi

    echo "$reg_token"
}

# Function to update secret in AWS Secrets Manager
update_secret() {
    local secret_name=$1
    local secret_value=$2
    local region=$3

    print_info "Updating secret: $secret_name"
    
    aws secretsmanager update-secret \
        --secret-id "$secret_name" \
        --secret-string "$secret_value" \
        --region "$region" \
        > /dev/null

    if [[ $? -eq 0 ]]; then
        print_info "✅ Secret updated successfully"
    else
        print_error "❌ Failed to update secret"
        return 1
    fi
}

# Function to update token for a single team
update_team_token() {
    local team=$1
    local secret_name=$2
    local group_id=$3

    print_section "Updating token for $team"

    # Get registration token
    local reg_token=$(get_registration_token "$GITHUB_ORG" "$GITHUB_TOKEN" "$group_id")
    if [[ $? -ne 0 ]]; then
        return 1
    fi

    # Update secret
    update_secret "$secret_name" "$reg_token" "$AWS_REGION"
    if [[ $? -ne 0 ]]; then
        return 1
    fi

    print_info "Token updated for $team"
}

# Main execution
if [[ "$ALL_TEAMS" == "true" ]]; then
    print_section "Updating tokens for all teams"
    
    # This would require Terraform outputs or a config file
    # For now, provide instructions
    print_warn "To update all teams, you need to provide team configurations."
    print_info "You can use Terraform outputs or create a config file."
    print_info "Example:"
    echo ""
    echo "  terraform output -json runner_group_ids > runner-groups.json"
    echo "  # Then iterate through teams"
    echo ""
    exit 1
else
    # Validate required parameters
    if [[ -z "$GITHUB_ORG" ]] || [[ -z "$GITHUB_TOKEN" ]] || [[ -z "$AWS_REGION" ]] || \
       [[ -z "$TEAM_NAME" ]] || [[ -z "$SECRET_NAME" ]] || [[ -z "$RUNNER_GROUP_ID" ]]; then
        print_error "Missing required parameters"
        usage
    fi

    update_team_token "$TEAM_NAME" "$SECRET_NAME" "$RUNNER_GROUP_ID"
fi

print_section "Done"

