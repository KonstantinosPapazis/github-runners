#!/bin/bash
set -e

# GitHub Actions Runner Entrypoint for ECS
# This script configures and starts the runner

# Generate unique runner name
RUNNER_NAME="${RUNNER_NAME_PREFIX}-$(hostname)-$(date +%s)"

echo "Configuring GitHub Actions Runner..."
echo "Runner Name: $RUNNER_NAME"
echo "Organization: $GITHUB_ORG"
echo "Runner Group ID: $RUNNER_GROUP_ID"
echo "Labels: $RUNNER_LABELS"

# Configure runner
./config.sh \
    --url "https://github.com/${GITHUB_ORG}" \
    --token "${GITHUB_TOKEN}" \
    --name "${RUNNER_NAME}" \
    --work "${RUNNER_WORK_DIR}" \
    --runnergroup "${RUNNER_GROUP_ID}" \
    --labels "${RUNNER_LABELS}" \
    --replace \
    --unattended

echo "Starting GitHub Actions Runner..."

# Start runner
exec ./run.sh

