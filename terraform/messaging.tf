# ---------------------------------------
# SAST Dead-Letter Queue
# ---------------------------------------
resource "aws_sqs_queue" "sast_dlq" {
  name = "${var.project_name}-sast-dlq"

  message_retention_seconds = 1209600 # 14 days
  sqs_managed_sse_enabled   = true

  tags = {
    Name = "${var.project_name}-sast-dlq"
  }
}

# ---------------------------------------
# SAST Main Queue
# ---------------------------------------
resource "aws_sqs_queue" "sast" {
  name = "${var.project_name}-sast-queue"

  visibility_timeout_seconds = 720
  message_retention_seconds  = 345600 # 4 days
  receive_wait_time_seconds  = 20
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.sast_dlq.arn
    maxReceiveCount     = 3
  })

  tags = {
    Name = "${var.project_name}-sast-queue"
  }
}

# ---------------------------------------
# PenTest Dead-Letter Queue
# ---------------------------------------
resource "aws_sqs_queue" "pentest_dlq" {
  name = "${var.project_name}-pentest-dlq"

  message_retention_seconds = 1209600 # 14 days
  sqs_managed_sse_enabled   = true

  tags = {
    Name = "${var.project_name}-pentest-dlq"
  }
}

# ---------------------------------------
# PenTest Main Queue
# ---------------------------------------
resource "aws_sqs_queue" "pentest" {
  name = "${var.project_name}-pentest-queue"

  visibility_timeout_seconds = 90
  message_retention_seconds  = 345600
  receive_wait_time_seconds  = 20
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.pentest_dlq.arn
    maxReceiveCount     = 3
  })

  tags = {
    Name = "${var.project_name}-pentest-queue"
  }
}

# ---------------------------------------
# SNS Scan Notifications
# ---------------------------------------

resource "aws_sns_topic" "findings" {
  name = local.resource_names.findings_sns
}

resource "aws_sns_topic" "ops" {
  name = local.resource_names.ops_sns
}

# Email subscriptions, one per address in var.alert_emails.
# Each address must confirm the AWS email before alerts arrive.
resource "aws_sns_topic_subscription" "findings_email" {
  for_each = toset(var.alert_emails)

  topic_arn = aws_sns_topic.findings.arn
  protocol  = "email"
  endpoint  = each.value
}

resource "aws_sns_topic_subscription" "ops_email" {
  for_each = toset(var.alert_emails)

  topic_arn = aws_sns_topic.ops.arn
  protocol  = "email"
  endpoint  = each.value
}

