# ECS Deployment Guide

This guide explains how to deploy GitHub Actions runners on AWS ECS (Elastic Container Service).

## Architecture Overview

The ECS deployment uses:
- **ECS Fargate**: Serverless container execution (no EC2 management)
- **ECS Services**: One service per team with auto-scaling
- **Secrets Manager**: Stores GitHub registration tokens securely
- **CloudWatch Logs**: Centralized logging for all runners
- **Auto-scaling**: Automatically scales runners based on CPU utilization

## Prerequisites

1. AWS Account with appropriate permissions
2. VPC with subnets (public or private with NAT gateway)
3. GitHub Enterprise organization
4. GitHub Personal Access Token with `admin:org` and `repo` permissions
5. Terraform >= 1.0
6. AWS CLI configured

## Quick Start

### 1. Configure Variables

Copy and edit `terraform/terraform.tfvars.example`:

```hcl
# GitHub Configuration
github_token        = "ghp_your_token_here"
github_organization = "your-org-name"

# AWS Configuration
aws_region         = "us-east-1"
vpc_id            = "vpc-xxxxxxxxx"
subnet_ids        = ["subnet-xxxxx", "subnet-yyyyy"]
assign_public_ip  = false  # Set to true if using public subnets

# ECS Configuration
cluster_name_prefix = "github-runners"
runner_cpu         = 1024   # 1 vCPU
runner_memory      = 2048   # 2 GB
enable_auto_scaling = true

# Teams Configuration
teams = {
  "team-a" = {
    runner_group_name = "team-a-runners"
    runner_count      = 2
    max_runners       = 10
    labels            = ["team-a", "linux", "ubuntu-latest"]
  }
  "team-b" = {
    runner_group_name = "team-b-runners"
    runner_count      = 2
    max_runners       = 10
    labels            = ["team-b", "linux", "ubuntu-latest"]
  }
}
```

### 2. Deploy Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

This will create:
- ECS cluster
- Runner groups in GitHub
- ECS task definitions
- ECS services (one per team)
- Secrets Manager secrets for registration tokens
- Auto-scaling configurations
- CloudWatch log groups

### 3. Update Registration Tokens

Registration tokens expire after 1 hour. You need to update them in Secrets Manager:

```bash
# Get runner group IDs from Terraform output
terraform output -json runner_group_ids

# Update token for a team
./scripts/update-ecs-runner-tokens.sh \
  --org your-org \
  --token ghp_xxxxx \
  --region us-east-1 \
  --team team-a \
  --secret-name github-runners-team-a-runner-token \
  --runner-group-id 123
```

**Important**: Set up a cron job or scheduled task to update tokens regularly:

```bash
# Add to crontab (runs every 30 minutes)
*/30 * * * * /path/to/update-ecs-runner-tokens.sh --org your-org --token ghp_xxxxx --region us-east-1 --team team-a --secret-name github-runners-team-a-runner-token --runner-group-id 123
```

### 4. Verify Deployment

```bash
# List ECS services
./scripts/manage-ecs-runners.sh list \
  --cluster github-runners-github-runners \
  --region us-east-1

# Check service status
./scripts/manage-ecs-runners.sh status \
  --cluster github-runners-github-runners \
  --region us-east-1 \
  --service github-runners-team-a-runner

# View logs
./scripts/manage-ecs-runners.sh logs \
  --cluster github-runners-github-runners \
  --region us-east-1 \
  --service github-runners-team-a-runner
```

## Runner Image

The default configuration uses `myoung34/github-runner:latest`, a popular pre-built image.

### Using Pre-built Image (Recommended)

The image `myoung34/github-runner` is maintained and works well. Set in `terraform.tfvars`:

```hcl
runner_image = "myoung34/github-runner:latest"
```

### Building Custom Image

If you need a custom image, use the provided `Dockerfile.runner`:

```bash
docker build -f Dockerfile.runner -t your-registry/github-runner:latest .
docker push your-registry/github-runner:latest
```

Then update `terraform.tfvars`:

```hcl
runner_image = "your-registry/github-runner:latest"
```

## Configuration Details

### Environment Variables

Runners receive these environment variables:
- `RUNNER_NAME_PREFIX`: Prefix for runner names (e.g., "team-a-runner")
- `RUNNER_LABELS`: Comma-separated labels
- `RUNNER_GROUP_ID`: GitHub runner group ID
- `GITHUB_ORG`: GitHub organization name
- `GITHUB_TOKEN`: Registration token (from Secrets Manager)
- `RUNNER_WORK_DIR`: Working directory for jobs

### Auto-scaling

Auto-scaling is configured per service:
- **Scale-out**: When CPU > 70% (configurable)
- **Scale-in**: After 5 minutes of low CPU
- **Min capacity**: `runner_count` from team config
- **Max capacity**: `max_runners` from team config

### Networking

- **Security Group**: Allows HTTPS (443) to GitHub, HTTP (80), DNS (53)
- **Subnets**: Use private subnets with NAT gateway (recommended) or public subnets
- **Public IP**: Set `assign_public_ip = true` for public subnets

### Logging

All runner logs go to CloudWatch:
- Log group: `/ecs/{cluster_name_prefix}-github-runners`
- Retention: 7 days (configurable)
- Stream prefix: `{team-name}-runner`

## Management Commands

### Scale Services

```bash
# Scale team-a runners to 5
./scripts/manage-ecs-runners.sh scale \
  --cluster github-runners-github-runners \
  --region us-east-1 \
  --service github-runners-team-a-runner \
  --count 5
```

### Restart Services

```bash
# Force new deployment (restarts all tasks)
./scripts/manage-ecs-runners.sh restart \
  --cluster github-runners-github-runners \
  --region us-east-1 \
  --service github-runners-team-a-runner
```

### View Logs

```bash
# View recent logs
./scripts/manage-ecs-runners.sh logs \
  --cluster github-runners-github-runners \
  --region us-east-1 \
  --service github-runners-team-a-runner

# Follow logs
./scripts/manage-ecs-runners.sh logs \
  --cluster github-runners-github-runners \
  --region us-east-1 \
  --service github-runners-team-a-runner \
  --follow
```

## Cost Optimization

### Fargate Spot

Enable Fargate Spot for cost savings (up to 70% discount):

```hcl
use_fargate_spot = true
```

**Note**: Spot tasks can be interrupted. For critical workloads, use standard Fargate.

### Right-sizing

Adjust CPU and memory based on workload:

```hcl
runner_cpu    = 512   # 0.5 vCPU (for lightweight builds)
runner_memory = 1024  # 1 GB
```

### Auto-scaling

Set appropriate min/max values:

```hcl
teams = {
  "team-a" = {
    runner_count = 1      # Minimum
    max_runners  = 5      # Maximum (adjust based on peak load)
  }
}
```

## Security Considerations

1. **Secrets Management**: Registration tokens stored in Secrets Manager
2. **IAM Roles**: Least-privilege IAM roles for tasks
3. **Network Isolation**: Security groups restrict outbound traffic
4. **Logging**: All activity logged to CloudWatch
5. **Token Rotation**: Tokens expire after 1 hour (update regularly)

## Troubleshooting

### Runners Not Appearing in GitHub

1. Check ECS service status:
   ```bash
   aws ecs describe-services --cluster CLUSTER --services SERVICE
   ```

2. Check task logs:
   ```bash
   ./scripts/manage-ecs-runners.sh logs --cluster CLUSTER --service SERVICE
   ```

3. Verify registration token is valid:
   ```bash
   aws secretsmanager get-secret-value --secret-id SECRET_NAME
   ```

4. Check runner group ID matches:
   ```bash
   terraform output runner_group_ids
   ```

### Tasks Failing to Start

1. Check IAM roles have correct permissions
2. Verify Secrets Manager secret exists and is accessible
3. Check security group allows outbound HTTPS
4. Verify subnets have internet access (NAT gateway or public IP)

### Auto-scaling Not Working

1. Check CloudWatch metrics for CPU utilization
2. Verify auto-scaling target is configured:
   ```bash
   aws application-autoscaling describe-scalable-targets --service-namespace ecs
   ```
3. Check service has correct capacity provider

## Monitoring

### CloudWatch Metrics

Key metrics to monitor:
- `CPUUtilization`: Should trigger auto-scaling
- `MemoryUtilization`: Watch for memory pressure
- `RunningTaskCount`: Current number of running tasks
- `DesiredTaskCount`: Target number of tasks

### CloudWatch Alarms

Set up alarms for:
- High CPU utilization
- Task failures
- Service not reaching desired count

## Best Practices

1. **Token Management**: Automate token updates (cron job)
2. **Monitoring**: Set up CloudWatch alarms
3. **Cost Optimization**: Use Fargate Spot for non-critical workloads
4. **Right-sizing**: Monitor and adjust CPU/memory
5. **Auto-scaling**: Set appropriate min/max based on workload patterns
6. **Logging**: Enable Container Insights for better visibility
7. **Security**: Regularly rotate tokens and review IAM permissions

## Additional Resources

- [ECS Fargate Documentation](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/AWS_Fargate.html)
- [GitHub Actions Runner Documentation](https://docs.github.com/en/actions/hosting-your-own-runners)
- [myoung34/github-runner Image](https://github.com/myoung34/docker-github-runner)

