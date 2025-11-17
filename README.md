# GitHub Enterprise Self-Hosted Runners

This repository contains infrastructure and configuration for setting up self-hosted GitHub Enterprise runners with team isolation.

## Architecture Overview

### Deployment Options

This repository supports two deployment models:

1. **ECS Deployment** (Recommended for AWS)
   - Runners deployed as ECS Fargate services
   - Auto-scaling based on CPU utilization
   - Serverless, no EC2 management
   - See [ECS Deployment Guide](docs/ecs-deployment.md)

2. **Traditional Deployment**
   - Runners installed on VMs or containers
   - Manual or scripted installation
   - See [Quick Start Guide](QUICKSTART.md)

### Why Not AWS CodeBuild?

**AWS CodeBuild is NOT a GitHub Actions runner replacement** - it's a separate CI/CD system. See [CodeBuild vs ECS Comparison](docs/codebuild-vs-ecs-comparison.md) for details.

**Key differences:**
- CodeBuild requires rewriting workflows (GitHub Actions → buildspec.yml)
- CodeBuild doesn't support GitHub Actions marketplace
- CodeBuild uses IAM for isolation (not GitHub runner groups)
- ECS runners work with existing GitHub Actions workflows

**Use ECS runners if:** You want to keep GitHub Actions and need team isolation via runner groups.

### Team Isolation Strategy

GitHub Enterprise provides several mechanisms for isolating runners between teams:

1. **Runner Groups** (Recommended for Enterprise)
   - Create separate runner groups for each team
   - Configure access controls at the organization level
   - Teams can only use runners in groups they have access to

2. **Runner Labels**
   - Use labels to further restrict which workflows can use which runners
   - Labels can be enforced via workflow configuration

3. **Organization-Level vs Repository-Level Runners**
   - Organization-level runners: Shared across repositories in an organization
   - Repository-level runners: Specific to individual repositories

### Recommended Setup

```
Organization (GitHub Enterprise)
├── Runner Group: team-a-runners
│   ├── Access: Team A only
│   └── Runners: team-a-runner-1, team-a-runner-2, ...
├── Runner Group: team-b-runners
│   ├── Access: Team B only
│   └── Runners: team-b-runner-1, team-b-runner-2, ...
└── Runner Group: shared-runners (optional)
    ├── Access: All teams
    └── Runners: shared-runner-1, ...
```

## Prerequisites

- GitHub Enterprise Server or GitHub Enterprise Cloud
- Organization admin access
- Infrastructure to host runners (AWS, Azure, GCP, or on-premises)
- Terraform (for infrastructure provisioning)
- GitHub Personal Access Token or GitHub App with appropriate permissions

## Quick Start

### Option A: ECS Deployment (AWS)

For deploying runners on AWS ECS, see the [ECS Deployment Guide](docs/ecs-deployment.md).

**Quick steps:**
1. Configure `terraform/terraform.tfvars` with AWS and GitHub settings
2. Run `terraform apply`
3. Set up token rotation (registration tokens expire after 1 hour)
4. Verify runners appear in GitHub

### Option B: Traditional Deployment

### 1. Configure GitHub Authentication

Create a GitHub Personal Access Token or GitHub App with the following permissions:
- `admin:org` - Full control of org members and teams
- `repo` - Full control of private repositories
- `admin:enterprise` - Enterprise administration (if using Enterprise Server)

Set the token as an environment variable:
```bash
export GITHUB_TOKEN="your-token-here"
```

### 2. Configure Teams and Runner Groups

Edit `terraform/variables.tf` to define your teams and runner groups:

```hcl
teams = {
  "team-a" = {
    runner_group_name = "team-a-runners"
    runner_count      = 2
    labels            = ["team-a", "linux"]
  }
  "team-b" = {
    runner_group_name = "team-b-runners"
    runner_count      = 2
    labels            = ["team-b", "linux"]
  }
}
```

### 3. Deploy Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

### 4. Verify Isolation

Run the verification script:
```bash
./scripts/verify-isolation.sh
```

## Directory Structure

```
.
├── README.md                 # This file
├── terraform/                # Infrastructure as Code
│   ├── main.tf              # Main Terraform configuration
│   ├── variables.tf         # Variable definitions
│   ├── outputs.tf           # Output values
│   └── modules/             # Reusable modules
│       └── runner/          # Runner module
├── scripts/                  # Utility scripts
│   ├── install-runner.sh    # Runner installation script
│   ├── verify-isolation.sh  # Isolation verification script
│   └── cleanup.sh           # Cleanup script
├── config/                   # Configuration files
│   └── runner-config.yml    # Runner configuration template
└── docs/                     # Additional documentation
    ├── security.md          # Security best practices
    └── troubleshooting.md  # Troubleshooting guide
```

## Security Considerations

See [docs/security.md](docs/security.md) for detailed security best practices.

Key points:
- Use runner groups with strict access controls
- Implement network isolation between runner groups
- Use secrets management (GitHub Secrets, AWS Secrets Manager, etc.)
- Regularly rotate runner tokens
- Monitor runner activity and logs
- Use least-privilege IAM roles for cloud runners

## Verification

To verify that teams cannot access each other's runners:

1. **Check Runner Group Access**
   ```bash
   ./scripts/verify-isolation.sh --check-access
   ```

2. **Test Workflow Execution**
   ```bash
   ./scripts/verify-isolation.sh --test-workflows
   ```

3. **Audit Runner Usage**
   ```bash
   ./scripts/verify-isolation.sh --audit
   ```

## Troubleshooting

See [docs/troubleshooting.md](docs/troubleshooting.md) for common issues and solutions.

## Contributing

When adding new teams or runner groups:
1. Update `terraform/variables.tf`
2. Run `terraform plan` to review changes
3. Apply changes with `terraform apply`
4. Run verification scripts

## License

[Your License Here]
