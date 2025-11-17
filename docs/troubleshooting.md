# Troubleshooting Guide

Common issues and solutions for GitHub Enterprise self-hosted runners with team isolation.

## Runner Registration Issues

### Issue: Runner fails to register

**Symptoms**:
- Registration script fails with authentication error
- Runner doesn't appear in GitHub UI

**Solutions**:
1. Verify GitHub token has correct permissions:
   - `admin:org` for organization-level operations
   - `repo` for repository access
2. Check token expiration
3. Verify organization name is correct
4. Ensure runner group ID is valid

### Issue: Runner registered but not visible to team

**Symptoms**:
- Runner appears in GitHub but team can't use it
- Workflows fail with "No runners available" error

**Solutions**:
1. Verify team has access to runner group:
   ```bash
   ./scripts/verify-isolation.sh --org your-org --token your-token --check-access
   ```
2. Check runner group visibility settings
3. Verify runner labels match workflow requirements
4. Check if runner is online and idle

## Isolation Issues

### Issue: Team A can access Team B's runners

**Symptoms**:
- Workflows from Team A execute on Team B's runners
- Verification script reports isolation violations

**Solutions**:
1. Review runner group access controls:
   ```bash
   gh api orgs/YOUR_ORG/actions/runner-groups --jq '.[] | {name: .name, visibility: .visibility}'
   ```
2. Remove incorrect team access:
   ```bash
   gh api -X DELETE orgs/YOUR_ORG/actions/runner-groups/GROUP_ID/teams/TEAM_ID
   ```
3. Re-run Terraform to ensure correct configuration
4. Verify runner group visibility is set to `selected`

### Issue: Runner appears in multiple groups

**Symptoms**:
- Runner shows up in unexpected runner groups
- Confusion about which team owns the runner

**Solutions**:
1. Check runner registration - runners can only belong to one group
2. Verify runner was registered with correct group ID
3. Re-register runner if needed
4. Use labels to identify team ownership

## Workflow Execution Issues

### Issue: Workflow can't find runners

**Symptoms**:
- Workflow fails with "No runners available"
- Workflow waits indefinitely

**Solutions**:
1. Verify runner labels match workflow requirements:
   ```yaml
   runs-on: [self-hosted, team-a, linux]
   ```
2. Check runner is online:
   ```bash
   gh api orgs/YOUR_ORG/actions/runners --jq '.[] | {name: .name, status: .status}'
   ```
3. Verify team has access to runner group
4. Check runner has required labels

### Issue: Workflow uses wrong runner

**Symptoms**:
- Workflow executes on unexpected runner
- Wrong team's runner is used

**Solutions**:
1. Be more specific with labels:
   ```yaml
   runs-on: [self-hosted, team-a]  # More specific
   ```
2. Remove ambiguous labels from runners
3. Verify runner group access controls
4. Check if shared runners are interfering

## Terraform Issues

### Issue: Terraform fails to create runner groups

**Symptoms**:
- `terraform apply` fails
- Error about permissions or resources

**Solutions**:
1. Verify GitHub token permissions
2. Check if runner groups already exist:
   ```bash
   gh api orgs/YOUR_ORG/actions/runner-groups
   ```
3. Import existing resources if needed:
   ```bash
   terraform import github_actions_runner_group.team_runners["team-a"] GROUP_ID
   ```
4. Check Terraform provider version compatibility

### Issue: Teams already exist

**Symptoms**:
- Terraform tries to create teams that already exist
- Error: "Team already exists"

**Solutions**:
1. Import existing teams:
   ```bash
   terraform import github_team.team["team-a"] TEAM_ID
   ```
2. Or modify Terraform to use data source instead:
   ```hcl
   data "github_team" "team" {
     slug = "team-a"
   }
   ```

## Runner Performance Issues

### Issue: Runners are slow

**Symptoms**:
- Workflows take longer than expected
- Runners appear overloaded

**Solutions**:
1. Check runner resource usage (CPU, memory, disk)
2. Reduce concurrent jobs per runner
3. Add more runners to the group
4. Optimize workflow steps
5. Check network connectivity

### Issue: Runners become unresponsive

**Symptoms**:
- Runners show as "offline" in GitHub
- Workflows timeout waiting for runners

**Solutions**:
1. Check runner service status:
   ```bash
   sudo systemctl status actions.runner.*
   ```
2. Restart runner service:
   ```bash
   sudo ./svc.sh restart
   ```
3. Check runner logs:
   ```bash
   tail -f _diag/Runner_*.log
   ```
4. Verify network connectivity to GitHub
5. Check disk space

## Verification Script Issues

### Issue: Verification script fails

**Symptoms**:
- Script exits with errors
- Can't connect to GitHub API

**Solutions**:
1. Verify GitHub token is valid and has correct permissions
2. Check organization name is correct
3. Install required dependencies (jq):
   ```bash
   brew install jq  # macOS
   apt-get install jq  # Linux
   ```
4. Check network connectivity
5. Verify GitHub API rate limits aren't exceeded

## Common Error Messages

### "Resource not accessible by integration"

**Cause**: GitHub token doesn't have required permissions

**Solution**: Regenerate token with `admin:org` and `repo` permissions

### "Runner group not found"

**Cause**: Runner group ID is incorrect or group doesn't exist

**Solution**: Verify runner group exists and use correct ID

### "Team already has access"

**Cause**: Team already has access to runner group

**Solution**: This is usually fine, but verify it's intentional

### "No runners available"

**Cause**: No runners match the workflow's label requirements

**Solution**: 
1. Check runner labels match workflow requirements
2. Verify runners are online
3. Check team has access to runner group

## Getting Help

1. Check GitHub Actions logs in your repository
2. Review runner logs: `_diag/Runner_*.log`
3. Run verification script: `./scripts/verify-isolation.sh`
4. Check GitHub API directly: `gh api orgs/YOUR_ORG/actions/runner-groups`
5. Review Terraform state: `terraform show`

## Useful Commands

```bash
# List all runner groups
gh api orgs/YOUR_ORG/actions/runner-groups

# List all runners
gh api orgs/YOUR_ORG/actions/runners

# Get team access to runner groups
gh api orgs/YOUR_ORG/teams/TEAM_ID/actions/runner-groups

# Remove team access (if needed)
gh api -X DELETE orgs/YOUR_ORG/actions/runner-groups/GROUP_ID/teams/TEAM_ID

# Check runner status
gh api orgs/YOUR_ORG/actions/runners --jq '.[] | {name: .name, status: .status, group: .runner_group_id}'
```

