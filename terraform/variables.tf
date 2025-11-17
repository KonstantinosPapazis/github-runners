variable "github_token" {
  description = "GitHub Personal Access Token or GitHub App token"
  type        = string
  sensitive   = true
}

variable "github_organization" {
  description = "GitHub organization name"
  type        = string
}

variable "teams" {
  description = "Map of teams and their runner group configurations"
  type = map(object({
    runner_group_name = string
    runner_count      = number
    max_runners       = optional(number, 10)
    labels            = list(string)
  }))
  default = {
    "team-a" = {
      runner_group_name = "team-a-runners"
      runner_count      = 2
      max_runners       = 10
      labels            = ["team-a", "linux"]
    }
    "team-b" = {
      runner_group_name = "team-b-runners"
      runner_count      = 2
      max_runners       = 10
      labels            = ["team-b", "linux"]
    }
  }
}

variable "create_shared_runner_group" {
  description = "Whether to create a shared runner group accessible by all teams"
  type        = bool
  default     = false
}

variable "shared_runner_group_name" {
  description = "Name of the shared runner group"
  type        = string
  default     = "shared-runners"
}

variable "runner_os" {
  description = "Operating system for runners (linux, windows, macos)"
  type        = string
  default     = "linux"
}

variable "runner_architecture" {
  description = "Architecture for runners (x64, arm64)"
  type        = string
  default     = "x64"
}

# ECS Configuration
variable "cluster_name_prefix" {
  description = "Prefix for ECS cluster and resource names"
  type        = string
  default     = "github-runners"
}

variable "vpc_id" {
  description = "VPC ID where ECS tasks will run"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for ECS tasks"
  type        = list(string)
}

variable "assign_public_ip" {
  description = "Whether to assign public IP to ECS tasks"
  type        = bool
  default     = false
}

variable "runner_image" {
  description = "Docker image for GitHub runner"
  type        = string
  default     = "myoung34/github-runner:latest"
}

variable "runner_cpu" {
  description = "CPU units for runner tasks (1024 = 1 vCPU)"
  type        = number
  default     = 1024
}

variable "runner_memory" {
  description = "Memory for runner tasks in MB"
  type        = number
  default     = 2048
}

variable "enable_auto_scaling" {
  description = "Enable auto-scaling for ECS services"
  type        = bool
  default     = true
}

variable "use_fargate_spot" {
  description = "Use Fargate Spot for cost savings"
  type        = bool
  default     = false
}

variable "enable_container_insights" {
  description = "Enable CloudWatch Container Insights"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 7
}

variable "enable_service_discovery" {
  description = "Enable ECS service discovery"
  type        = bool
  default     = false
}

variable "autoscaling_target_cpu" {
  description = "Target CPU utilization for auto-scaling"
  type        = number
  default     = 70
}

variable "autoscaling_scale_in_cooldown" {
  description = "Cooldown period for scale-in in seconds"
  type        = number
  default     = 300
}

variable "autoscaling_scale_out_cooldown" {
  description = "Cooldown period for scale-out in seconds"
  type        = number
  default     = 60
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "aws_region" {
  description = "AWS region for ECS resources"
  type        = string
  default     = "us-east-1"
}

