# IAM Role for ECS Tasks (GitHub Runners)
resource "aws_iam_role" "ecs_task_role" {
  name = "${var.cluster_name_prefix}-github-runner-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })

  tags = var.tags
}

# IAM Role for ECS Task Execution
resource "aws_iam_role" "ecs_execution_role" {
  name = "${var.cluster_name_prefix}-github-runner-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })

  tags = var.tags
}

# Attach AWS managed policy for ECS task execution
resource "aws_iam_role_policy_attachment" "ecs_execution_role_policy" {
  role       = aws_iam_role.ecs_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Additional policy for CloudWatch Logs
resource "aws_iam_role_policy" "ecs_execution_logs" {
  name = "${var.cluster_name_prefix}-ecs-execution-logs"
  role = aws_iam_role.ecs_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "${aws_cloudwatch_log_group.runner_logs.arn}:*"
      }
    ]
  })
}

# Policy for Secrets Manager access
resource "aws_iam_role_policy" "ecs_execution_secrets" {
  name = "${var.cluster_name_prefix}-ecs-execution-secrets"
  role = aws_iam_role.ecs_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = [
          for team_name, team_config in var.teams :
          aws_secretsmanager_secret.runner_token[team_name].arn
        ]
      }
    ]
  })
}

# Task definition for each team's runners
resource "aws_ecs_task_definition" "runner" {
  for_each = var.teams

  family                   = "${var.cluster_name_prefix}-${each.key}-runner"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.runner_cpu
  memory                   = var.runner_memory
  execution_role_arn       = aws_iam_role.ecs_execution_role.arn
  task_role_arn           = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name  = "github-runner"
      image = var.runner_image

      essential = true

      environment = [
        {
          name  = "RUNNER_NAME_PREFIX"
          value = "${each.key}-runner"
        },
        {
          name  = "RUNNER_LABELS"
          value = join(",", each.value.labels)
        },
        {
          name  = "RUNNER_GROUP_ID"
          value = github_actions_runner_group.team_runners[each.key].id
        },
        {
          name  = "GITHUB_ORG"
          value = var.github_organization
        },
        {
          name  = "RUNNER_WORK_DIR"
          value = "/home/runner/work"
        }
      ]

      secrets = [
        {
          name      = "GITHUB_TOKEN"
          valueFrom = aws_secretsmanager_secret.runner_token[each.key].arn
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.runner_logs.name
          "awslogs-region"        = data.aws_region.current.name
          "awslogs-stream-prefix" = "${each.key}-runner"
        }
      }

      # Health check to ensure runner stays healthy
      healthCheck = {
        command     = ["CMD-SHELL", "ps aux | grep -v grep | grep Runner.Listener || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }
    }
  ])

  tags = merge(
    var.tags,
    {
      Name      = "${var.cluster_name_prefix}-${each.key}-runner"
      Team      = each.key
      ManagedBy = "Terraform"
    }
  )
}

# Secrets Manager secret for GitHub registration token
resource "aws_secretsmanager_secret" "runner_token" {
  for_each = var.teams

  name        = "${var.cluster_name_prefix}-${each.key}-runner-token"
  description = "GitHub registration token for ${each.key} runners"

  tags = merge(
    var.tags,
    {
      Team      = each.key
      ManagedBy = "Terraform"
    }
  )
}

# Get current AWS region
data "aws_region" "current" {}

