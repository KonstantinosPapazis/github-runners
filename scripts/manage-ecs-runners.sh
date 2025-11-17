#!/bin/bash

# Script to manage ECS runner services
# Provides commands to scale, restart, and check status of ECS runners

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
CLUSTER_NAME=""
SERVICE_NAME=""
AWS_REGION=""
ACTION=""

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
Usage: $0 [ACTION] [OPTIONS]

Manage ECS GitHub runner services.

Actions:
    status      Show status of runner service(s)
    scale       Scale runner service to desired count
    restart     Force new deployment (restart all tasks)
    logs        Show logs from runner tasks
    list        List all runner services

Required Options:
    --cluster CLUSTER        ECS cluster name
    --region REGION          AWS region
    --service SERVICE        ECS service name (for status, scale, restart, logs)

Optional Options:
    --count COUNT            Desired count for scale action
    --follow                 Follow logs (for logs action)
    --help                   Show this help message

Examples:
    # List all services
    $0 list --cluster github-runners-github-runners --region us-east-1

    # Check status
    $0 status --cluster github-runners-github-runners --region us-east-1 --service github-runners-team-a-runner

    # Scale service
    $0 scale --cluster github-runners-github-runners --region us-east-1 --service github-runners-team-a-runner --count 5

    # Restart service
    $0 restart --cluster github-runners-github-runners --region us-east-1 --service github-runners-team-a-runner

    # View logs
    $0 logs --cluster github-runners-github-runners --region us-east-1 --service github-runners-team-a-runner

EOF
    exit 1
}

# Parse command line arguments
ACTION=$1
shift

FOLLOW_LOGS=false
DESIRED_COUNT=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --cluster)
            CLUSTER_NAME="$2"
            shift 2
            ;;
        --region)
            AWS_REGION="$2"
            shift 2
            ;;
        --service)
            SERVICE_NAME="$2"
            shift 2
            ;;
        --count)
            DESIRED_COUNT="$2"
            shift 2
            ;;
        --follow)
            FOLLOW_LOGS=true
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

# Validate action
if [[ -z "$ACTION" ]]; then
    print_error "No action specified"
    usage
fi

# Check if AWS CLI is installed
if ! command -v aws &> /dev/null; then
    print_error "AWS CLI is required but not installed"
    exit 1
fi

# Function to list services
list_services() {
    print_section "Listing ECS Services"
    
    if [[ -z "$CLUSTER_NAME" ]] || [[ -z "$AWS_REGION" ]]; then
        print_error "Cluster name and region are required"
        exit 1
    fi

    aws ecs list-services \
        --cluster "$CLUSTER_NAME" \
        --region "$AWS_REGION" \
        --query 'serviceArns[]' \
        --output table
}

# Function to show status
show_status() {
    print_section "Service Status: $SERVICE_NAME"
    
    if [[ -z "$CLUSTER_NAME" ]] || [[ -z "$SERVICE_NAME" ]] || [[ -z "$AWS_REGION" ]]; then
        print_error "Cluster name, service name, and region are required"
        exit 1
    fi

    aws ecs describe-services \
        --cluster "$CLUSTER_NAME" \
        --services "$SERVICE_NAME" \
        --region "$AWS_REGION" \
        --query 'services[0].{Name:serviceName,Status:status,DesiredCount:desiredCount,RunningCount:runningCount,PendingCount:pendingCount}' \
        --output table

    echo ""
    print_info "Task Details:"
    aws ecs list-tasks \
        --cluster "$CLUSTER_NAME" \
        --service-name "$SERVICE_NAME" \
        --region "$AWS_REGION" \
        --query 'taskArns[]' \
        --output table
}

# Function to scale service
scale_service() {
    print_section "Scaling Service: $SERVICE_NAME"
    
    if [[ -z "$CLUSTER_NAME" ]] || [[ -z "$SERVICE_NAME" ]] || [[ -z "$AWS_REGION" ]] || [[ -z "$DESIRED_COUNT" ]]; then
        print_error "Cluster name, service name, region, and count are required"
        exit 1
    fi

    print_info "Scaling to $DESIRED_COUNT tasks..."
    
    aws ecs update-service \
        --cluster "$CLUSTER_NAME" \
        --service "$SERVICE_NAME" \
        --desired-count "$DESIRED_COUNT" \
        --region "$AWS_REGION" \
        > /dev/null

    print_info "✅ Service scaling initiated"
    print_info "Use 'status' action to check progress"
}

# Function to restart service
restart_service() {
    print_section "Restarting Service: $SERVICE_NAME"
    
    if [[ -z "$CLUSTER_NAME" ]] || [[ -z "$SERVICE_NAME" ]] || [[ -z "$AWS_REGION" ]]; then
        print_error "Cluster name, service name, and region are required"
        exit 1
    fi

    print_info "Forcing new deployment..."
    
    aws ecs update-service \
        --cluster "$CLUSTER_NAME" \
        --service "$SERVICE_NAME" \
        --force-new-deployment \
        --region "$AWS_REGION" \
        > /dev/null

    print_info "✅ New deployment initiated"
    print_info "All tasks will be replaced with new ones"
}

# Function to show logs
show_logs() {
    print_section "Logs for Service: $SERVICE_NAME"
    
    if [[ -z "$CLUSTER_NAME" ]] || [[ -z "$SERVICE_NAME" ]] || [[ -z "$AWS_REGION" ]]; then
        print_error "Cluster name, service name, and region are required"
        exit 1
    fi

    # Get log group name (assuming standard naming)
    LOG_GROUP="/ecs/${CLUSTER_NAME}-github-runners"
    
    print_info "Fetching logs from: $LOG_GROUP"
    
    if [[ "$FOLLOW_LOGS" == "true" ]]; then
        aws logs tail "$LOG_GROUP" \
            --follow \
            --region "$AWS_REGION" \
            --filter-pattern "$SERVICE_NAME"
    else
        aws logs tail "$LOG_GROUP" \
            --region "$AWS_REGION" \
            --filter-pattern "$SERVICE_NAME" \
            --since 1h
    fi
}

# Execute action
case "$ACTION" in
    list)
        list_services
        ;;
    status)
        show_status
        ;;
    scale)
        scale_service
        ;;
    restart)
        restart_service
        ;;
    logs)
        show_logs
        ;;
    *)
        print_error "Unknown action: $ACTION"
        usage
        ;;
esac

