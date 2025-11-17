# Quick Start Guide

This guide will help you set up GitHub Enterprise self-hosted runners with team isolation in under 30 minutes.

## Prerequisites

- GitHub Enterprise organization admin access
- GitHub Personal Access Token with `admin:org` and `repo` permissions
- Terraform installed (>= 1.0)
- Infrastructure to host runners (VM, container, cloud instance)
- `jq` installed (for verification scripts)

## Step 1: Create GitHub Token

1. Go to GitHub → Settings → Developer settings → Personal access tokens → Tokens (classic)
2. Generate new token with these permissions:
   - `admin:org` - Full control of org members and teams
   - `repo` - Full control of private repositories
3. Copy the token (you won't see it again!)

## Step 2: Configure Terraform

1. Copy the example variables file:
   ```bash
   cd terraform
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Edit `terraform.tfvars` with your values:
   ```hcl
   github_token        = "ghp_your_token_here"
   github_organization = "your-org-name"
   
   teams = {
     "team-a" = {
       runner_group_name = "team-a-runners"
       runner_count      = 2
       labels            = ["team-a", "linux", "ubuntu-latest"]
     }
     "team-b" = {
       runner_group_name = "team-b-runners"
       runner_count      = 2
       labels            = ["team-b", "linux", "ubuntu-latest"]
     }
   }
   ```

## Step 3: Deploy Runner Groups

1. Initialize Terraform:
   ```bash
   terraform init
   ```

2. Review the plan:
   ```bash
   terraform plan
   ```

3. Apply the configuration:
   ```bash
   terraform apply
   ```

4. Save the output (you'll need runner group IDs):
   ```bash
   terraform output -json > ../runner-groups.json
   ```

## Step 4: Register Runners

For each team, you need to register runners. You'll need:
- Runner group ID (from Terraform output)
- Registration token (from GitHub)

### Option A: Get Registration Token via GitHub CLI

```bash
# Get registration token for a runner group
gh api \
  -X POST \
  orgs/YOUR_ORG/actions/runner-groups/GROUP_ID/registration-token \
  -f name="team-a-runner-1" \
  | jq -r '.token'
```

### Option B: Get Registration Token via GitHub UI

1. Go to your organization → Settings → Actions → Runner groups
2. Click on the runner group (e.g., "team-a-runners")
3. Click "New runner" → Copy the registration token

### Install Runner

On your runner machine (VM, container, etc.):

```bash
# Download and run the installation script
./scripts/install-runner.sh \
  --org your-org-name \
  --token REGISTRATION_TOKEN \
  --runner-group-id GROUP_ID \
  --labels "team-a,linux,ubuntu-latest" \
  --name team-a-runner-1
```

Repeat for each runner you want to register.

## Step 5: Verify Isolation

Run the verification script:

```bash
export GITHUB_TOKEN="your-token"
export GITHUB_ORG="your-org-name"

./scripts/verify-isolation.sh \
  --org $GITHUB_ORG \
  --token $GITHUB_TOKEN
```

Expected output:
- ✅ Runner groups created
- ✅ Teams have access only to their own runner groups
- ✅ Isolation verified successfully

## Step 6: Test with Workflows

1. Create a test repository for Team A
2. Copy `.github/workflows/test-team-a-isolation.yml.example` to `.github/workflows/test.yml`
3. Push to trigger the workflow
4. Verify it runs on Team A's runners only

5. Try the isolation violation test:
   - Copy `.github/workflows/test-isolation-violation.yml.example` to Team A's repo
   - This should **fail** (proving isolation works)

## Step 7: Configure Your Workflows

In your team repositories, update workflows to use team-specific runners:

```yaml
jobs:
  build:
    runs-on: [self-hosted, team-a, linux]  # Use your team's label
    steps:
      - uses: actions/checkout@v4
      # ... your steps
```

## Troubleshooting

### Runners not appearing

1. Check runner is online: `gh api orgs/YOUR_ORG/actions/runners`
2. Verify registration token is valid (expires after 1 hour)
3. Check runner logs: `tail -f ~/actions-runner/_diag/Runner_*.log`

### Isolation not working

1. Run verification script: `./scripts/verify-isolation.sh`
2. Check runner group access: `gh api orgs/YOUR_ORG/actions/runner-groups`
3. Verify team access: `gh api orgs/YOUR_ORG/teams/TEAM_ID/actions/runner-groups`

### Terraform errors

1. Verify token permissions
2. Check if resources already exist (may need to import)
3. Review Terraform provider version compatibility

See [docs/troubleshooting.md](docs/troubleshooting.md) for more help.

## Next Steps

- Review [docs/security.md](docs/security.md) for security best practices
- Set up monitoring and alerting
- Configure network isolation between runner groups
- Implement secret management
- Schedule regular isolation audits

## Useful Commands

```bash
# List all runner groups
gh api orgs/YOUR_ORG/actions/runner-groups

# List all runners
gh api orgs/YOUR_ORG/actions/runners

# Check team access
gh api orgs/YOUR_ORG/teams/TEAM_ID/actions/runner-groups

# Get runner group details
gh api orgs/YOUR_ORG/actions/runner-groups/GROUP_ID

# Remove a runner (if needed)
gh api -X DELETE orgs/YOUR_ORG/actions/runners/RUNNER_ID
```

## Support

- Documentation: See `docs/` directory
- Troubleshooting: See `docs/troubleshooting.md`
- Security: See `docs/security.md`

