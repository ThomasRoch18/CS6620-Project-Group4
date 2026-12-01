# SQS Queue URLs

output "sast_queue_url" {
  value = aws_sqs_queue.sast.url
}

output "pentest_queue_url" {
  value = aws_sqs_queue.pentest.url
}

# SQS Queue ARNs

output "sast_queue_arn" {
  value = aws_sqs_queue.sast.arn
}

output "pentest_queue_arn" {
  value = aws_sqs_queue.pentest.arn
}

# SNS Topic ARNs

output "findings_topic_arn" {
  description = "SNS topic for HIGH-severity security findings"
  value       = aws_sns_topic.findings.arn
}

output "ops_topic_arn" {
  description = "SNS topic for operational CloudWatch alarms"
  value       = aws_sns_topic.ops.arn
}

# ECR Repository URLs

output "sast_ecr_repository_url" {
  value = aws_ecr_repository.sast.repository_url
}

output "pentest_ecr_repository_url" {
  value = aws_ecr_repository.pentest.repository_url
}

# ECS Cluster

output "pentest_ecs_cluster_arn" {
  value = aws_ecs_cluster.pentest.arn
}

# VPC Endpoint Outputs

output "s3_vpc_endpoint_id" {
  description = "S3 gateway endpoint ID"
  value       = aws_vpc_endpoint.s3.id
}

output "dynamodb_vpc_endpoint_id" {
  description = "DynamoDB gateway endpoint ID"
  value       = aws_vpc_endpoint.dynamodb.id
}

# Dashboard Outputs

output "dashboard_alb_dns" {
  description = "Public DNS address of dashboard ALB"
  value       = aws_lb.dashboard.dns_name
}

output "dashboard_target_group_arn" {
  description = "Dashboard target group ARN"
  value       = aws_lb_target_group.dashboard.arn
}

output "dashboard_asg_name" {
  description = "Dashboard Auto Scaling group name"
  value       = aws_autoscaling_group.dashboard.name
}

output "dashboard_url" {
  description = "Dashboard URL through the ALB"
  value       = "http://${aws_lb.dashboard.dns_name}"
}

# Storage Outputs

output "jobs_table_name" {
  description = "DynamoDB jobs table name (TABLE_NAME)"
  value       = aws_dynamodb_table.jobs.name
}

output "artifacts_bucket_name" {
  description = "S3 artifacts bucket name (BUCKET_NAME)"
  value       = local.resource_names.artifacts_bucket
}


# ---------------------------------------
# Existing AWS Academy IAM References
# ---------------------------------------

output "dashboard_instance_profile_name" {
  description = "Existing EC2 instance profile"
  value       = var.dashboard_instance_profile_name
}

output "ecs_execution_role_arn" {
  description = "ECS execution role (LabRole)"
  value       = local.lab_role_arn
}

output "pentest_task_role_arn" {
  description = "ECS task role (LabRole)"
  value       = local.lab_role_arn
}

output "lambda_role_arns" {
  description = "IAM role used by Lambda functions"
  value = {
    for role in ["sast", "dispatcher", "reconciler", "notifier"] :
    role => local.lab_role_arn
  }
}

# ---------------------------------------
# Lambda Outputs
# ---------------------------------------

output "sast_lambda_arn" {
  value = aws_lambda_function.sast.arn
}

output "worker_lambda_arns" {
  description = "ARNs of the Node.js worker management Lambdas"

  value = {
    dispatcher = aws_lambda_function.dispatcher.arn
    reconciler = aws_lambda_function.reconciler.arn
    sweeper    = aws_lambda_function.sweeper.arn
  }
}

output "notifier_lambda_arn" {
  value = aws_lambda_function.notifier.arn
}

# ---------------------------------------
# ECS Task Definition
# ---------------------------------------

output "pentest_task_definition_arn" {
  description = "ARN of the PenTest Fargate task definition"
  value       = aws_ecs_task_definition.pentest.arn
}

