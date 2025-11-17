output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.github_runners.name
}

output "ecs_cluster_arn" {
  description = "ARN of the ECS cluster"
  value       = aws_ecs_cluster.github_runners.arn
}

output "ecs_service_names" {
  description = "Map of team names to ECS service names"
  value = {
    for team_name, team_config in var.teams :
    team_name => aws_ecs_service.runner[team_name].name
  }
}

output "ecs_service_arns" {
  description = "Map of team names to ECS service ARNs"
  value = {
    for team_name, team_config in var.teams :
    team_name => aws_ecs_service.runner[team_name].id
  }
}

output "task_definition_arns" {
  description = "Map of team names to task definition ARNs"
  value = {
    for team_name, team_config in var.teams :
    team_name => aws_ecs_task_definition.runner[team_name].arn
  }
}

output "secrets_manager_secrets" {
  description = "Map of team names to Secrets Manager secret ARNs for registration tokens"
  value = {
    for team_name, team_config in var.teams :
    team_name => aws_secretsmanager_secret.runner_token[team_name].arn
  }
}

output "cloudwatch_log_group" {
  description = "CloudWatch log group for runner logs"
  value       = aws_cloudwatch_log_group.runner_logs.name
}

