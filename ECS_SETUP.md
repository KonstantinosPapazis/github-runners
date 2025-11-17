# ECS Setup Summary

This document provides a quick reference for setting up GitHub Actions runners on AWS ECS.

## What Was Created

### Terraform Resources

1. **ECS Cluster** (`ecs-cluster.tf`)
   - ECS Fargate cluster for runners
   - CloudWatch Container Insights (optional)
   - CloudWatch log group

2. **Task Definitions** (`ecs-task-definitions.tf`)
   - Task definition per team
   - IAM roles (execution and task)
   - Secrets Manager integration
   - Environment variables configuration

3. **ECS Services** (`ecs-services.tf`)
   - One service per team
   - Auto-scaling configuration
   - Security groups
   - Service discovery (optional)

4. **GitHub Resources** (`main.tf`)
   - Runner groups per team
   - Team access controls
   - Isolation enforcement

### Scripts

1. **`scripts/update-ecs-runner-tokens.sh`**
   - Updates registration tokens in Secrets Manager
   - Must run regularly (tokens expire after 1 hour)

2. **`scripts/manage-ecs-runners.sh`**
   - Manage ECS services (scale, restart, status, logs)
   - View logs and monitor services

## Quick Setup Steps

### 1. Configure Variables

Edit `terraform/terraform.tfvars`:

```hcl
github_token        = "ghp_xxxxx"
github_organization = "your-org"
aws_region         = "us-east-1"
vpc_id            = "vpc-xxxxx"
subnet_ids        = ["subnet-xxxxx", "subnet-yyyyy"]
```

### 2. Deploy

```bash
cd terraform
terraform init
terraform apply
```

### 3. Set Initial Registration Tokens

After deployment, populate Secrets Manager secrets:

```bash
# Get runner group IDs
terraform output runner_group_ids

# Update token for each team
./scripts/update-ecs-runner-tokens.sh \
  --org your-org \
  --token ghp_xxxxx \
  --region us-east-1 \
  --team team-a \
  --secret-name github-runners-team-a-runner-token \
  --runner-group-id <GROUP_ID>
```

### 4. Set Up Token Rotation

Registration tokens expire after 1 hour. Set up a cron job:

```bash
# Add to crontab (runs every 30 minutes)
*/30 * * * * /path/to/scripts/update-ecs-runner-tokens.sh --org your-org --token ghp_xxxxx --region us-east-1 --team team-a --secret-name github-runners-team-a-runner-token --runner-group-id <GROUP_ID>
```

Or use AWS EventBridge/CloudWatch Events to trigger a Lambda function.

### 5. Verify

```bash
# Check services
./scripts/manage-ecs-runners.sh list \
  --cluster github-runners-github-runners \
  --region us-east-1

# Check status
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

## Important Notes

### Runner Image

The default uses `myoung34/github-runner:latest`. This image expects different environment variables than what we're providing. You have two options:

1. **Use Custom Image**: Build using `Dockerfile.runner` provided
2. **Use myoung34 Image**: Update task definition to use image's expected variables

See `docs/ecs-deployment.md` for details.

### Token Management

**Critical**: Registration tokens expire after 1 hour. You must:
- Set up automated token rotation (cron job or Lambda)
- Or manually update tokens regularly
- Or use GitHub Apps for long-lived tokens

### Auto-scaling

Auto-scaling is enabled by default:
- Scales based on CPU utilization (>70%)
- Min capacity: `runner_count` from team config
- Max capacity: `max_runners` from team config

### Cost Optimization

- Use Fargate Spot for up to 70% cost savings (`use_fargate_spot = true`)
- Right-size CPU/memory based on workload
- Set appropriate min/max runner counts

## Troubleshooting

### Runners Not Appearing

1. Check ECS service status
2. Check CloudWatch logs
3. Verify registration token is valid and recent
4. Check runner group ID matches

### Tasks Failing

1. Check IAM permissions
2. Verify Secrets Manager secret exists
3. Check security group allows HTTPS outbound
4. Verify subnets have internet access

See `docs/ecs-deployment.md` for detailed troubleshooting.

## Next Steps

1. Review [ECS Deployment Guide](docs/ecs-deployment.md)
2. Set up monitoring and alerts
3. Configure token rotation automation
4. Test team isolation
5. Optimize costs (Fargate Spot, right-sizing)

