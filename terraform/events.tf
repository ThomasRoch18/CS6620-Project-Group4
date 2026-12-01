# ---------------------------------------
# ECS Task State Changes
# ---------------------------------------

resource "aws_cloudwatch_event_rule" "ecs_task_stopped" {
  name        = "${var.project_name}-ecs-task-stopped"
  description = "Detect stopped PenTest ECS tasks"
  state       = "DISABLED"

  event_pattern = jsonencode({
    source        = ["aws.ecs"]
    "detail-type" = ["ECS Task State Change"]


    detail = {
      clusterArn = [aws_ecs_cluster.pentest.arn]
      lastStatus = ["STOPPED"]
      group      = ["family:${aws_ecs_task_definition.pentest.family}"]
    }

  })
}

resource "aws_cloudwatch_event_target" "ecs_task_stopped" {
  rule      = aws_cloudwatch_event_rule.ecs_task_stopped.name
  target_id = "pentest-reconciler"
  arn       = aws_lambda_function.reconciler.arn
}

resource "aws_lambda_permission" "ecs_eventbridge" {
  statement_id  = "AllowEventBridgeEcsTasks"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.reconciler.function_name

  principal  = "events.amazonaws.com"
  source_arn = aws_cloudwatch_event_rule.ecs_task_stopped.arn
}

# ---------------------------------------
# Scheduled Job Reconciliation
# ---------------------------------------

resource "aws_cloudwatch_event_rule" "reconcile_schedule" {
  name                = "${var.project_name}-reconcile-schedule"
  description         = "Check for stale scanning jobs every five minutes"
  schedule_expression = "rate(5 minutes)"
  state               = "DISABLED"
}

resource "aws_cloudwatch_event_target" "reconcile_schedule" {
  rule      = aws_cloudwatch_event_rule.reconcile_schedule.name
  target_id = "scheduled-sweeper"
  arn       = aws_lambda_function.sweeper.arn
}

resource "aws_lambda_permission" "scheduled_sweeper" {
  statement_id  = "AllowScheduledSweeper"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.sweeper.function_name

  principal  = "events.amazonaws.com"
  source_arn = aws_cloudwatch_event_rule.reconcile_schedule.arn
}

# ---------------------------------------
# SAST DLQ -> Reconciler
# ---------------------------------------

resource "aws_lambda_event_source_mapping" "sast_dlq" {
  event_source_arn = aws_sqs_queue.sast_dlq.arn
  function_name    = aws_lambda_function.reconciler.arn

  batch_size = 1
  enabled    = false
}

# ---------------------------------------
# PenTest DLQ -> Reconciler
# ---------------------------------------

resource "aws_lambda_event_source_mapping" "pentest_dlq" {
  event_source_arn = aws_sqs_queue.pentest_dlq.arn
  function_name    = aws_lambda_function.reconciler.arn

  batch_size = 1
  enabled    = false
}
