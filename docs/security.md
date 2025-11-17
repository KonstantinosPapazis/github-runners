# Security Best Practices for GitHub Enterprise Runners

This document outlines security best practices for managing self-hosted GitHub Actions runners with team isolation.

## Runner Group Access Control

### Principle of Least Privilege

- **Team-Specific Runner Groups**: Each team should have their own runner group with restricted access
- **Visibility Settings**: Set runner group visibility to `selected` (not `all`) to restrict access
- **Team Access**: Only grant access to teams that actually need to use the runners
- **Regular Audits**: Periodically review team access to runner groups

### Configuration Checklist

- [ ] Runner groups use `visibility: selected`
- [ ] Each team has access only to their own runner group
- [ ] `allows_public_repositories: false` to prevent public repos from using private runners
- [ ] `restricted_to_workflows: true` if you want to restrict to specific workflows (optional)

## Runner Security

### Runner Registration

- **Registration Tokens**: Use short-lived registration tokens (expire after 1 hour)
- **Token Rotation**: Regularly rotate registration tokens
- **Secure Storage**: Store tokens in secrets management systems (GitHub Secrets, AWS Secrets Manager, etc.)
- **Never Commit Tokens**: Never commit tokens to version control

### Runner Isolation

- **Network Isolation**: Use network policies/firewalls to isolate runners between teams
- **Resource Limits**: Set CPU and memory limits for runners
- **File System Isolation**: Use separate working directories for each team's runners
- **Container Isolation**: Consider using Docker containers or VMs for additional isolation

### Runner Configuration

- **Labels**: Use descriptive labels to identify team ownership (e.g., `team-a`, `team-b`)
- **Ephemeral Runners**: Consider using ephemeral runners that are destroyed after each job
- **Cleanup**: Ensure runners clean up workspace directories between jobs
- **Logging**: Enable comprehensive logging and monitoring

## Secrets Management

### GitHub Secrets

- Use GitHub Secrets for sensitive data (API keys, passwords, etc.)
- Use organization-level secrets for shared credentials
- Use repository-level secrets for repository-specific credentials
- Use environment secrets for environment-specific credentials

### Runner Secrets

- **Never Hardcode Secrets**: Never hardcode secrets in runner configuration files
- **Use Secret Managers**: Integrate with AWS Secrets Manager, Azure Key Vault, or HashiCorp Vault
- **Secret Rotation**: Implement automatic secret rotation
- **Access Logging**: Log all secret access attempts

## Network Security

### Firewall Rules

- Restrict outbound network access from runners
- Only allow connections to necessary services
- Block access to internal services that teams shouldn't access
- Use network policies to isolate runner groups

### VPN/Tunneling

- Consider using VPN or secure tunnels for runners in private networks
- Use GitHub's runner communication protocol securely
- Encrypt traffic between runners and GitHub

## Monitoring and Auditing

### Activity Monitoring

- Monitor runner activity and usage patterns
- Set up alerts for unusual activity
- Track which teams are using which runners
- Monitor runner health and performance

### Audit Logs

- Enable GitHub audit logs
- Review runner group access changes
- Monitor runner registration and removal
- Track workflow execution on runners

### Compliance

- Maintain audit trails for compliance requirements
- Document access controls and changes
- Regular security reviews
- Incident response procedures

## Best Practices Summary

1. **Isolation**: Use runner groups with strict access controls
2. **Least Privilege**: Grant minimum necessary access
3. **Token Management**: Rotate tokens regularly, store securely
4. **Network Security**: Isolate runners at the network level
5. **Monitoring**: Monitor and audit runner activity
6. **Documentation**: Document security policies and procedures
7. **Regular Reviews**: Conduct regular security reviews
8. **Incident Response**: Have procedures for security incidents

## Common Security Risks

### Risk: Cross-Team Access

**Mitigation**: 
- Use runner groups with `visibility: selected`
- Regularly audit team access to runner groups
- Use verification scripts to check isolation

### Risk: Token Exposure

**Mitigation**:
- Use short-lived registration tokens
- Store tokens in secrets management systems
- Never commit tokens to version control
- Rotate tokens regularly

### Risk: Unauthorized Workflow Execution

**Mitigation**:
- Use `restricted_to_workflows: true` if needed
- Review workflow files before merging
- Use branch protection rules
- Monitor workflow execution

### Risk: Data Leakage

**Mitigation**:
- Clean up workspace directories between jobs
- Use ephemeral runners when possible
- Implement network isolation
- Monitor file system access

## Additional Resources

- [GitHub Actions Security Hardening](https://docs.github.com/en/actions/security-guides/security-hardening-for-github-actions)
- [GitHub Enterprise Security](https://docs.github.com/en/enterprise-server/admin/overview/about-github-enterprise-server)
- [Self-Hosted Runner Security](https://docs.github.com/en/actions/hosting-your-own-runners/about-self-hosted-runners)

