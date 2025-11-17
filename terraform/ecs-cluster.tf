# ECS Cluster for GitHub Actions Runners
resource "aws_ecs_cluster" "github_runners" {
  name = "${var.cluster_name_prefix}-github-runners"

  setting {
    name  = "containerInsights"
    value = var.enable_container_insights ? "enabled" : "disabled"
  }

  tags = merge(
    var.tags,
    {
      Name        = "${var.cluster_name_prefix}-github-runners"
      Purpose     = "GitHub Actions Runners"
      ManagedBy   = "Terraform"
    }
  )
}

# CloudWatch Log Group for ECS tasks
resource "aws_cloudwatch_log_group" "runner_logs" {
  name              = "/ecs/${var.cluster_name_prefix}-github-runners"
  retention_in_days = var.log_retention_days

  tags = var.tags
}

