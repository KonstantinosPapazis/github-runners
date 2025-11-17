#!/bin/bash

# GitHub Actions Runner Installation Script
# This script installs and configures a GitHub Actions runner for a specific team

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Default values
RUNNER_NAME="${HOSTNAME:-runner-$(date +%s)}"
RUNNER_WORK_DIRECTORY="_work"
RUNNER_GROUP_ID=""
RUNNER_LABELS=""
GITHUB_ORG=""
GITHUB_TOKEN=""
RUNNER_VERSION="latest"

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

# Function to display usage
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Install and configure a GitHub Actions self-hosted runner.

Required Options:
    --org ORGANIZATION       GitHub organization name
    --token TOKEN            GitHub Personal Access Token or registration token
    --runner-group-id ID     Runner group ID (from Terraform output)
    --labels LABELS          Comma-separated list of labels (e.g., "team-a,linux")

Optional Options:
    --name NAME              Runner name (default: hostname or timestamp)
    --work-dir DIR           Working directory (default: _work)
    --version VERSION        Runner version (default: latest)
    --help                   Show this help message

Example:
    $0 \\
        --org my-org \\
        --token ghp_xxxxxxxxxxxx \\
        --runner-group-id 123 \\
        --labels "team-a,linux,ubuntu-latest"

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
        --labels)
            RUNNER_LABELS="$2"
            shift 2
            ;;
        --name)
            RUNNER_NAME="$2"
            shift 2
            ;;
        --work-dir)
            RUNNER_WORK_DIRECTORY="$2"
            shift 2
            ;;
        --version)
            RUNNER_VERSION="$2"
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

# Detect OS and architecture
detect_os() {
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        OS="linux"
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        OS="osx"
    elif [[ "$OSTYPE" == "msys" ]] || [[ "$OSTYPE" == "cygwin" ]]; then
        OS="win"
    else
        print_error "Unsupported OS: $OSTYPE"
        exit 1
    fi
    echo "$OS"
}

detect_arch() {
    ARCH=$(uname -m)
    if [[ "$ARCH" == "x86_64" ]]; then
        echo "x64"
    elif [[ "$ARCH" == "aarch64" ]] || [[ "$ARCH" == "arm64" ]]; then
        echo "arm64"
    else
        print_error "Unsupported architecture: $ARCH"
        exit 1
    fi
}

OS=$(detect_os)
ARCH=$(detect_arch)

print_info "Detected OS: $OS, Architecture: $ARCH"

# Create runner directory
RUNNER_DIR="$HOME/actions-runner"
if [[ -d "$RUNNER_DIR" ]]; then
    print_warn "Runner directory already exists: $RUNNER_DIR"
    read -p "Do you want to remove it and reinstall? (y/N) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf "$RUNNER_DIR"
    else
        print_error "Installation cancelled"
        exit 1
    fi
fi

mkdir -p "$RUNNER_DIR"
cd "$RUNNER_DIR"

# Download runner
print_info "Downloading GitHub Actions runner..."
RUNNER_URL="https://github.com/actions/runner/releases/${RUNNER_VERSION}/download/actions-runner-${OS}-${ARCH}-${RUNNER_VERSION}.tar.gz"

if [[ "$RUNNER_VERSION" == "latest" ]]; then
    # Get latest version
    LATEST_VERSION=$(curl -s https://api.github.com/repos/actions/runner/releases/latest | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/')
    RUNNER_URL="https://github.com/actions/runner/releases/download/${LATEST_VERSION}/actions-runner-${OS}-${ARCH}-${LATEST_VERSION#v}.tar.gz"
    print_info "Latest version: $LATEST_VERSION"
fi

curl -o runner.tar.gz -L "$RUNNER_URL"
tar xzf runner.tar.gz
rm runner.tar.gz

# Configure runner
print_info "Configuring runner..."

# Build registration command
REGISTRATION_ARGS=(
    "--url" "https://github.com/${GITHUB_ORG}"
    "--token" "${GITHUB_TOKEN}"
    "--name" "${RUNNER_NAME}"
    "--work" "${RUNNER_WORK_DIRECTORY}"
    "--runnergroup" "${RUNNER_GROUP_ID}"
)

if [[ -n "$RUNNER_LABELS" ]]; then
    REGISTRATION_ARGS+=("--labels" "${RUNNER_LABELS}")
fi

# Run configuration
if [[ "$OS" == "win" ]]; then
    ./config.cmd "${REGISTRATION_ARGS[@]}"
else
    ./config.sh "${REGISTRATION_ARGS[@]}"
fi

print_info "Runner configured successfully!"
print_info "Runner name: $RUNNER_NAME"
print_info "Runner directory: $RUNNER_DIR"
print_info "Working directory: $RUNNER_DIR/$RUNNER_WORK_DIRECTORY"

# Create systemd service (Linux only)
if [[ "$OS" == "linux" ]]; then
    print_info "Creating systemd service..."
    sudo ./svc.sh install
    print_info "To start the runner service, run: sudo ./svc.sh start"
    print_info "To enable auto-start on boot, run: sudo ./svc.sh enable"
fi

print_info "Installation complete!"
print_warn "Remember to keep your registration token secure and rotate it regularly."

