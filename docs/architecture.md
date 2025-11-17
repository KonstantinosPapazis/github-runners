# Architecture Overview

This document explains how team isolation works in GitHub Enterprise self-hosted runners.

## Components

### 1. Runner Groups

Runner groups are the primary mechanism for isolating runners between teams in GitHub Enterprise.

**Key Properties:**
- `visibility`: Controls who can see and use the runner group
  - `all`: All teams can access (not recommended for isolation)
  - `selected`: Only explicitly granted teams can access (recommended)
- `allows_public_repositories`: Whether public repos can use these runners
- `restricted_to_workflows`: Whether to restrict to specific workflows

**Isolation Strategy:**
```
Team A → Runner Group A (visibility: selected) → Only Team A has access
Team B → Runner Group B (visibility: selected) → Only Team B has access
```

### 2. Teams

GitHub teams are used to grant access to runner groups.

**Access Control:**
- Teams are granted access to specific runner groups
- Only team members can use runners in groups their team has access to
- Repository permissions determine which teams can trigger workflows

### 3. Runners

Runners are the actual compute resources that execute workflows.

**Registration:**
- Runners are registered to a specific runner group
- Runners can have labels for additional filtering
- Runners can only belong to one group at a time

**Labels:**
- Used to further filter which workflows can use which runners
- Example: `[self-hosted, team-a, linux]` requires all three labels

## Isolation Flow

### Workflow Execution

1. **Workflow Triggered**
   ```
   Team A developer pushes code → Workflow triggered
   ```

2. **Runner Selection**
   ```
   Workflow specifies: runs-on: [self-hosted, team-a, linux]
   GitHub checks:
     - Does Team A have access to any runner groups?
     - Do those groups have runners with matching labels?
     - Are those runners online and available?
   ```

3. **Access Control Check**
   ```
   GitHub verifies:
     - Repository belongs to Team A (or Team A has access)
     - Team A has access to runner group containing matching runners
     - Runner labels match workflow requirements
   ```

4. **Execution**
   ```
   If all checks pass → Workflow executes on Team A's runner
   If checks fail → Workflow fails with "No runners available"
   ```

### Isolation Enforcement Points

1. **Runner Group Visibility**
   - Teams can only see runner groups they have access to
   - Workflows can only use runners from accessible groups

2. **Team Access Control**
   - Teams must be explicitly granted access to runner groups
   - Access is managed via `github_actions_runner_group_team` resource

3. **Repository Permissions**
   - Only team members can trigger workflows in team repositories
   - Prevents unauthorized workflow execution

4. **Label Matching**
   - Workflows must specify labels that match runner labels
   - Provides additional filtering layer

## Verification Mechanisms

### 1. Access Control Verification

The verification script checks:
- Runner groups have correct visibility settings
- Teams only have access to their own runner groups
- No cross-team access violations

### 2. Workflow Testing

Test workflows verify:
- Team A workflows can only use Team A runners
- Team B workflows can only use Team B runners
- Cross-team workflow execution fails

### 3. API Auditing

Regular API audits check:
- Runner group membership
- Team access to runner groups
- Runner assignments

## Security Layers

### Layer 1: Runner Group Visibility
- Prevents teams from seeing other teams' runner groups
- First line of defense

### Layer 2: Team Access Control
- Explicit access grants required
- Prevents unauthorized access

### Layer 3: Repository Permissions
- Only team members can trigger workflows
- Prevents external access

### Layer 4: Label Matching
- Additional filtering based on labels
- Fine-grained control

### Layer 5: Network Isolation (Optional)
- Network policies isolate runners
- Prevents cross-team network access

## Example Scenarios

### Scenario 1: Normal Execution (Team A)

```
1. Team A developer pushes to team-a-repo
2. Workflow triggers with runs-on: [self-hosted, team-a]
3. GitHub checks: Team A has access to team-a-runners group ✓
4. Runner available with label "team-a" ✓
5. Workflow executes successfully ✓
```

### Scenario 2: Isolation Violation Attempt (Team A → Team B)

```
1. Team A developer tries to use Team B's runner
2. Workflow specifies: runs-on: [self-hosted, team-b]
3. GitHub checks: Team A has access to team-b-runners group ✗
4. Access denied → Workflow fails with "No runners available" ✓
```

### Scenario 3: Label Mismatch

```
1. Team A workflow specifies: runs-on: [self-hosted, team-a, windows]
2. Team A's runners only have labels: [team-a, linux]
3. Label mismatch → Workflow fails ✓
```

## Best Practices

1. **Use Selected Visibility**
   - Always set `visibility: selected` for team-specific groups
   - Never use `visibility: all` for isolated groups

2. **Explicit Access Grants**
   - Only grant access to teams that need it
   - Regularly audit access grants

3. **Descriptive Labels**
   - Use team names in labels (e.g., `team-a`, `team-b`)
   - Use consistent label naming conventions

4. **Regular Audits**
   - Run verification scripts regularly
   - Monitor runner usage patterns
   - Review access grants periodically

5. **Network Isolation**
   - Use network policies to isolate runners
   - Prevent cross-team network access
   - Monitor network traffic

## Troubleshooting Isolation Issues

### Issue: Team A can use Team B's runners

**Check:**
1. Runner group visibility (should be `selected`)
2. Team access grants (Team A shouldn't have access to Team B's group)
3. Runner labels (workflows should specify team-specific labels)

**Fix:**
1. Remove incorrect team access
2. Verify runner group visibility
3. Update workflow labels

### Issue: Workflows fail with "No runners available"

**Check:**
1. Team has access to runner group
2. Runners are online
3. Labels match between workflow and runner
4. Runner group visibility is correct

**Fix:**
1. Grant team access to runner group
2. Ensure runners are online
3. Match labels between workflow and runner

## Additional Resources

- [GitHub Actions Runner Groups Documentation](https://docs.github.com/en/actions/hosting-your-own-runners/managing-access-to-self-hosted-runners-using-groups)
- [GitHub Enterprise Security](https://docs.github.com/en/enterprise-server/admin/overview/about-github-enterprise-server)
- [Self-Hosted Runner Security](https://docs.github.com/en/actions/security-guides/security-hardening-for-github-actions)

