# Security Group for ECS Tasks
resource "aws_security_group" "runner_tasks" {
  name        = "${var.cluster_name_prefix}-github-runner-tasks"
  description = "Security group for GitHub runner ECS tasks"
  vpc_id      = var.vpc_id

  # Outbound HTTPS for GitHub API
  egress {
    description = "HTTPS to GitHub"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Outbound HTTP (if needed for some operations)
  egress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow outbound for DNS
  egress {
    description = "DNS"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name      = "${var.cluster_name_prefix}-github-runner-tasks"
      ManagedBy = "Terraform"
    }
  )
}

# ECS Service for each team's runners
resource "aws_ecs_service" "runner" {
  for_each = var.teams

  name            = "${var.cluster_name_prefix}-${each.key}-runner"
  cluster         = aws_ecs_cluster.github_runners.id
  task_definition = aws_ecs_task_definition.runner[each.key].arn
  desired_count   = each.value.runner_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.runner_tasks.id]
    assign_public_ip = var.assign_public_ip
  }

  # Enable service discovery if configured
  dynamic "service_registries" {
    for_each = var.enable_service_discovery ? [1] : []
    content {
      registry_arn = aws_service_discovery_service.runner[each.key].arn
    }
  }

  # Note: Capacity provider strategy removed - Fargate handles scaling automatically
  # Auto-scaling is handled via AppAutoScaling resources below

  # Prevent tasks from being stopped during updates
  deployment_configuration {
    maximum_percent         = 200
    minimum_healthy_percent = 100
  }

  # Health check grace period
  health_check_grace_period_seconds = 60

  tags = merge(
    var.tags,
    {
      Name      = "${var.cluster_name_prefix}-${each.key}-runner"
      Team      = each.key
      ManagedBy = "Terraform"
    }
  )

  depends_on = [
    aws_iam_role.ecs_execution_role,
    aws_iam_role.ecs_task_role
  ]
}

# Auto-scaling target for each service
resource "aws_appautoscaling_target" "runner" {
  for_each = var.enable_auto_scaling ? var.teams : {}

  max_capacity       = each.value.max_runners
  min_capacity       = each.value.runner_count
  resource_id        = "service/${aws_ecs_cluster.github_runners.name}/${aws_ecs_service.runner[each.key].name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

# Auto-scaling policy
resource "aws_appautoscaling_policy" "runner" {
  for_each = var.enable_auto_scaling ? var.teams : {}

  name               = "${var.cluster_name_prefix}-${each.key}-runner-scaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.runner[each.key].resource_id
  scalable_dimension = aws_appautoscaling_target.runner[each.key].scalable_dimension
  service_namespace  = aws_appautoscaling_target.runner[each.key].service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = var.autoscaling_target_cpu
    scale_in_cooldown  = var.autoscaling_scale_in_cooldown
    scale_out_cooldown = var.autoscaling_scale_out_cooldown
  }
}

# Note: Fargate Spot can be enabled via capacity provider strategy in the service
# For now, we use standard Fargate. To use Spot, add capacity_provider_strategy
# to the ECS service configuration.

# Service discovery (optional)
resource "aws_service_discovery_private_dns_namespace" "runner" {
  count = var.enable_service_discovery ? 1 : 0

  name        = "${var.cluster_name_prefix}-runners.local"
  description = "Service discovery for GitHub runners"
  vpc_id      = var.vpc_id

  tags = var.tags
}

resource "aws_service_discovery_service" "runner" {
  for_each = var.enable_service_discovery ? var.teams : {}

  name = "${each.key}-runner"

  dns_config {
    namespace_id = aws_service_discovery_private_dns_namespace.runner[0].id

    dns_records {
      ttl  = 10
      type = "A"
    }
  }

  health_check_grace_period_seconds = 30

  tags = merge(
    var.tags,
    {
      Team = each.key
    }
  )
}

