output "runner_group_ids" {
  description = "Map of team names to runner group IDs"
  value       = github_actions_runner_group.team_runners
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
  value       = github_team.team
}

output "registration_instructions" {
  description = "Instructions for registering runners to each group"
  value = {
    for team_name, team_config in var.teams :
    team_name => {
      runner_group_id = github_actions_runner_group.team_runners[team_name].id
      runner_group_name = github_actions_runner_group.team_runners[team_name].name
      registration_url = "https://github.com/${var.github_organization}"
      labels = team_config.labels
    }
  }
}

