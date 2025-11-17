terraform {
  required_version = ">= 1.0"

  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 5.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "github" {
  token = var.github_token
  owner = var.github_organization
}

provider "aws" {
  region = var.aws_region
}

# Create runner groups for each team
resource "github_actions_runner_group" "team_runners" {
  for_each = var.teams

  name                    = each.value.runner_group_name
  visibility              = "selected" # Only selected teams can access
  allows_public_repositories = false   # Only private repos can use these runners
  restricted_to_workflows = false      # Set to true to restrict to specific workflows

  depends_on = [github_team.team]
}

# Create teams (if they don't exist)
resource "github_team" "team" {
  for_each = var.teams

  name        = each.key
  description = "Team ${each.key} - GitHub Actions Runner Access"
  privacy     = "closed"
}

# Grant team access to their respective runner groups
# Note: This resource may need to be created manually if teams already exist
# Use: terraform import github_actions_runner_group_team.team_access["team-a"] GROUP_ID:TEAM_ID
resource "github_actions_runner_group_team" "team_access" {
  for_each = var.teams

  runner_group_id = github_actions_runner_group.team_runners[each.key].id
  team_id         = github_team.team[each.key].id
}

# Optional: Create a default runner group for shared runners
resource "github_actions_runner_group" "shared_runners" {
  count = var.create_shared_runner_group ? 1 : 0

  name                    = var.shared_runner_group_name
  visibility              = "all" # All teams can access
  allows_public_repositories = false
  restricted_to_workflows = false
}

# Output runner group IDs for use in runner registration
output "runner_group_ids" {
  description = "Map of team names to runner group IDs"
  value = {
    for team_name, team_config in var.teams :
    team_name => github_actions_runner_group.team_runners[team_name].id
  }
}

output "runner_group_names" {
  description = "Map of team names to runner group names"
  value = {
    for team_name, team_config in var.teams :
    team_name => github_actions_runner_group.team_runners[team_name].name
  }
}

output "team_ids" {
  description = "Map of team names to team IDs"
  value = {
    for team_name, team_config in var.teams :
    team_name => github_team.team[team_name].id
  }
}

output "shared_runner_group_id" {
  description = "ID of the shared runner group (if created)"
  value       = var.create_shared_runner_group ? github_actions_runner_group.shared_runners[0].id : null
}

