#!/bin/bash

# Verification script to ensure team isolation for GitHub Actions runners
# This script checks that teams cannot access each other's runners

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
MODE="all"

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

Verify that GitHub Actions runners are properly isolated between teams.

Required Options:
    --org ORGANIZATION       GitHub organization name
    --token TOKEN            GitHub Personal Access Token

Optional Options:
    --check-access           Only check runner group access controls
    --test-workflows         Only test workflow execution isolation
    --audit                  Only audit runner usage logs
    --help                   Show this help message

Example:
    $0 --org my-org --token ghp_xxxxxxxxxxxx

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
        --check-access)
            MODE="access"
            shift
            ;;
        --test-workflows)
            MODE="workflows"
            shift
            ;;
        --audit)
            MODE="audit"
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

# Validate required parameters
if [[ -z "$GITHUB_ORG" ]] || [[ -z "$GITHUB_TOKEN" ]]; then
    print_error "Missing required parameters"
    usage
fi

# Check if jq is installed
if ! command -v jq &> /dev/null; then
    print_error "jq is required but not installed. Install it with: brew install jq (macOS) or apt-get install jq (Linux)"
    exit 1
fi

# Function to make GitHub API calls
github_api() {
    local endpoint="$1"
    curl -s -H "Authorization: token ${GITHUB_TOKEN}" \
         -H "Accept: application/vnd.github.v3+json" \
         "https://api.github.com/${endpoint}"
}

# Function to check runner group access
check_runner_group_access() {
    print_section "Checking Runner Group Access Controls"
    
    # Get all runner groups
    print_info "Fetching runner groups..."
    RUNNER_GROUPS=$(github_api "orgs/${GITHUB_ORG}/actions/runner-groups")
    
    if [[ -z "$RUNNER_GROUPS" ]] || [[ "$RUNNER_GROUPS" == "[]" ]]; then
        print_warn "No runner groups found. Run Terraform to create runner groups first."
        return
    fi
    
    # Parse runner groups
    GROUP_COUNT=$(echo "$RUNNER_GROUPS" | jq '. | length')
    print_info "Found $GROUP_COUNT runner group(s)"
    
    # Check each runner group
    echo "$RUNNER_GROUPS" | jq -r '.[] | "\(.id)|\(.name)|\(.visibility)|\(.allows_public_repositories)"' | while IFS='|' read -r group_id group_name visibility allows_public; do
        print_info "\nRunner Group: $group_name (ID: $group_id)"
        echo "  Visibility: $visibility"
        echo "  Allows Public Repos: $allows_public"
        
        # Get teams with access to this runner group
        TEAMS=$(github_api "orgs/${GITHUB_ORG}/actions/runner-groups/${group_id}/teams")
        TEAM_COUNT=$(echo "$TEAMS" | jq '. | length')
        
        if [[ "$TEAM_COUNT" -eq 0 ]]; then
            print_warn "  ⚠️  No teams have access to this runner group"
        else
            print_info "  Teams with access ($TEAM_COUNT):"
            echo "$TEAMS" | jq -r '.[] | "    - \(.name) (ID: \(.id))"'
        fi
        
        # Get runners in this group
        RUNNERS=$(github_api "orgs/${GITHUB_ORG}/actions/runners?per_page=100")
        GROUP_RUNNERS=$(echo "$RUNNERS" | jq --arg group_id "$group_id" '[.runners[] | select(.runner_group_id == ($group_id | tonumber))]')
        RUNNER_COUNT=$(echo "$GROUP_RUNNERS" | jq '. | length')
        
        print_info "  Runners in group: $RUNNER_COUNT"
        if [[ "$RUNNER_COUNT" -gt 0 ]]; then
            echo "$GROUP_RUNNERS" | jq -r '.[] | "    - \(.name) (Status: \(.status), Labels: \(.labels | map(.name) | join(", ")))"'
        fi
    done
    
    # Verify isolation
    print_section "Verifying Isolation"
    
    # Get all teams
    ALL_TEAMS=$(github_api "orgs/${GITHUB_ORG}/teams")
    TEAM_NAMES=$(echo "$ALL_TEAMS" | jq -r '.[] | .name')
    
    ISOLATION_OK=true
    
    for team1 in $TEAM_NAMES; do
        for team2 in $TEAM_NAMES; do
            if [[ "$team1" != "$team2" ]]; then
                # Check if team1 can access team2's runner groups
                TEAM1_ID=$(echo "$ALL_TEAMS" | jq -r --arg name "$team1" '.[] | select(.name == $name) | .id')
                
                # Get runner groups accessible by team1
                TEAM1_GROUPS=$(github_api "orgs/${GITHUB_ORG}/teams/${TEAM1_ID}/actions/runner-groups")
                TEAM1_GROUP_NAMES=$(echo "$TEAM1_GROUPS" | jq -r '.[] | .name')
                
                # Check if team1 can access team2's groups
                for group_name in $TEAM1_GROUP_NAMES; do
                    if echo "$group_name" | grep -qi "$team2"; then
                        print_error "❌ Isolation violation: Team '$team1' has access to '$team2' runner group: $group_name"
                        ISOLATION_OK=false
                    fi
                done
            fi
        done
    done
    
    if [[ "$ISOLATION_OK" == "true" ]]; then
        print_info "✅ Runner group isolation verified successfully"
    else
        print_error "❌ Isolation violations detected!"
        exit 1
    fi
}

# Function to test workflow execution isolation
test_workflow_isolation() {
    print_section "Testing Workflow Execution Isolation"
    
    print_warn "This test requires test repositories for each team."
    print_info "Create test workflows that attempt to use runners from other teams."
    print_info "Expected behavior: Workflows should fail if they try to use runners from other teams."
    
    # This would require actual test repositories and workflows
    # For now, provide instructions
    cat << EOF

To test workflow isolation:

1. Create a test repository for Team A
2. Add a workflow that tries to use Team B's runner labels:
   ```yaml
   jobs:
     test:
       runs-on: [self-hosted, team-b]
   ```

3. Expected result: The workflow should fail with an error indicating
   that Team A cannot access Team B's runners.

4. Repeat for Team B trying to use Team A's runners.

EOF
}

# Function to audit runner usage
audit_runner_usage() {
    print_section "Auditing Runner Usage"
    
    # Get all runners
    RUNNERS=$(github_api "orgs/${GITHUB_ORG}/actions/runners?per_page=100")
    RUNNER_COUNT=$(echo "$RUNNERS" | jq '.runners | length')
    
    print_info "Found $RUNNER_COUNT runner(s)"
    
    # Group runners by runner group
    echo "$RUNNERS" | jq -r '.runners[] | "\(.runner_group_id)|\(.name)|\(.status)|\(.labels | map(.name) | join(","))"' | while IFS='|' read -r group_id name status labels; do
        if [[ "$group_id" != "null" ]]; then
            GROUP_NAME=$(github_api "orgs/${GITHUB_ORG}/actions/runner-groups/${group_id}" | jq -r '.name')
            print_info "Runner: $name (Group: $GROUP_NAME, Status: $status, Labels: $labels)"
        else
            print_warn "Runner: $name (No group assigned, Status: $status, Labels: $labels)"
        fi
    done
    
    print_info "\nTo view detailed runner activity, check GitHub Actions logs in your repositories."
}

# Main execution
case "$MODE" in
    access)
        check_runner_group_access
        ;;
    workflows)
        test_workflow_isolation
        ;;
    audit)
        audit_runner_usage
        ;;
    all)
        check_runner_group_access
        test_workflow_isolation
        audit_runner_usage
        ;;
esac

print_section "Verification Complete"

