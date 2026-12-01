variable "aws_region" {
  description = "AWS region for project resources"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "ush"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "lab_role_name" {
  description = "Existing IAM role supplied by AWS Academy"
  type        = string
  default     = "LabRole"
}

variable "dashboard_instance_profile_name" {
  description = "Existing EC2 instance profile supplied by AWS Academy"
  type        = string
  default     = "LabInstanceProfile"
}

# ---------------------------------------
# Shared AWS Resource Names
# ---------------------------------------

variable "resource_name_overrides" {
  description = "Optional names for existing team resources"
  type = object({
    artifacts_bucket = optional(string)
    jobs_table       = optional(string)

    sast_ecr    = optional(string)
    pentest_ecr = optional(string)

    sast_queue    = optional(string)
    pentest_queue = optional(string)

    dispatcher_lambda = optional(string)
    reconciler_lambda = optional(string)
    notifier_lambda   = optional(string)

    notifications_sns = optional(string)
  })

  default = {}
}

# ---------------------------------------
# Dashboard and Alerting
# ---------------------------------------

variable "dashboard_repo_url" {
  description = "Git repository cloned by the dashboard instances"
  type        = string
  default     = "https://github.com/ThomasRoch18/CS6620-Project-Group4.git"
}

variable "dashboard_repo_branch" {
  description = "Git branch the dashboard instances deploy"
  type        = string
  default     = "main"
}

variable "alert_email" {
  description = "Email address subscribed to the findings and ops SNS topics (no default: pass it at apply)"
  type        = string
}
