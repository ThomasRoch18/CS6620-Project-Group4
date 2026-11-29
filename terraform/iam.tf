# ---------------------------------------
# AWS Academy Learner Lab IAM
# ---------------------------------------

# Read the current AWS account and partition.
data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

# Reference the existing LabRole.
# Do not create custom IAM roles or policies.

locals {
  lab_role_arn = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:role/${var.lab_role_name}"
}
