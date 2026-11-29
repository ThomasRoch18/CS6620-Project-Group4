variable "aws_region" {
  description = "AWS region for project resources"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "CC6620-Project"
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
    artifacts_bucket   = optional(string)
    jobs_table         = optional(string)

    sast_ecr           = optional(string)
    pentest_ecr        = optional(string)

    sast_queue         = optional(string)
    pentest_queue      = optional(string)

    dispatcher_lambda  = optional(string)
    reconciler_lambda  = optional(string)
    notifier_lambda    = optional(string)

    notifications_sns  = optional(string)
  })

  default = {}
}
