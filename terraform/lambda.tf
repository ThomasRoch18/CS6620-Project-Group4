# ---------------------------------------
# Placeholder Python Lambda Packages
# ---------------------------------------

locals {
  # The notifier now has its own function below (real code from lambdas/notifier).
  python_lambda_names = toset([])
}

data "archive_file" "lambda_placeholder" {
  for_each = local.python_lambda_names

  type        = "zip"
  output_path = "${path.module}/${each.key}-placeholder.zip"

  source_content_filename = "handler.py"

  source_content = <<-PYTHON
import json
import logging
import os

logger = logging.getLogger()
logger.setLevel(logging.INFO)

def lambda_handler(event, context):
    component = os.environ.get("COMPONENT", "unknown")

    logger.info(
        "Placeholder invoked for %s",
        component
    )

    return {
        "statusCode": 200,
        "body": json.dumps({
            "component": component,
            "status": "NOT_IMPLEMENTED"
        })
    }
PYTHON
}

# ---------------------------------------
# Python Lambda Functions
# ---------------------------------------

resource "aws_lambda_function" "python" {
  for_each = local.python_lambda_names

  function_name = "${var.project_name}-${each.key}"

  role    = local.lab_role_arn
  handler = "handler.lambda_handler"
  runtime = "python3.12"

  filename = data.archive_file.lambda_placeholder[each.key].output_path

  source_code_hash = data.archive_file.lambda_placeholder[each.key].output_base64sha256

  timeout     = each.key == "dispatcher" ? 20 : 30
  memory_size = 256

  environment {
    variables = {
      CLUSTER          = aws_ecs_cluster.pentest.arn
      TASK_DEFINITION  = aws_ecs_task_definition.pentest.arn
      SUBNETS          = join(",", aws_subnet.private[*].id)
      SECURITY_GROUPS  = aws_security_group.pentest.id
      ASSIGN_PUBLIC_IP = "DISABLED"
    }
  }

  tags = {
    Name = "${var.project_name}-${each.key}"
  }
}

# ---------------------------------------
# Notifier Lambda (DynamoDB stream -> SNS findings email)
# ---------------------------------------

data "archive_file" "notifier" {
  type        = "zip"
  source_file = "${path.module}/../lambdas/notifier/handler.py"
  output_path = "${path.module}/notifier.zip"
}

resource "aws_lambda_function" "notifier" {
  function_name = local.resource_names.notifier_lambda

  role    = local.lab_role_arn
  runtime = "python3.12"
  handler = "handler.handler"

  filename         = data.archive_file.notifier.output_path
  source_code_hash = data.archive_file.notifier.output_base64sha256

  timeout     = 30
  memory_size = 128

  environment {
    variables = {
      FINDINGS_TOPIC_ARN = aws_sns_topic.findings.arn
      DASHBOARD_URL      = "http://${aws_lb.dashboard.dns_name}"
    }
  }

  tags = {
    Name = local.resource_names.notifier_lambda
  }
}

# ---------------------------------------
# Dispatcher Lambda
# ---------------------------------------

data "archive_file" "dispatcher" {
  type        = "zip"
  source_dir  = "${path.module}/../lambda-packages/dispatcher"
  output_path = "${path.module}/dispatcher.zip"
}

resource "aws_lambda_function" "dispatcher" {
  function_name = "${var.project_name}-dispatcher"

  role    = local.lab_role_arn
  runtime = "nodejs22.x"
  handler = "dispatcher/index.handler"

  filename         = data.archive_file.dispatcher.output_path
  source_code_hash = data.archive_file.dispatcher.output_base64sha256

  timeout     = 30
  memory_size = 256

  environment {
    variables = {
      CLUSTER          = aws_ecs_cluster.pentest.arn
      TASK_DEFINITION  = aws_ecs_task_definition.pentest.arn
      SUBNETS          = join(",", aws_subnet.private[*].id)
      SECURITY_GROUPS  = aws_security_group.pentest.id
      ASSIGN_PUBLIC_IP = "DISABLED"
      CONTAINER_NAME   = "pentest-worker"
      ALLOWED_TARGETS  = "${aws_lb.test_target.dns_name}:4000"
    }
  }

  tags = {
    Name = "${var.project_name}-dispatcher"
  }
}

# ---------------------------------------
# Reconciler Lambda
# ---------------------------------------

data "archive_file" "reconciler" {
  type        = "zip"
  source_dir  = "${path.module}/../lambda-packages/reconciler"
  output_path = "${path.module}/reconciler.zip"
}

resource "aws_lambda_function" "reconciler" {
  function_name = "${var.project_name}-reconciler"

  role    = local.lab_role_arn
  runtime = "nodejs22.x"
  handler = "reconciler/index.handler"

  filename         = data.archive_file.reconciler.output_path
  source_code_hash = data.archive_file.reconciler.output_base64sha256

  timeout     = 30
  memory_size = 256

  environment {
    variables = {
      TABLE_NAME     = aws_dynamodb_table.jobs.name
      BUCKET_NAME    = local.resource_names.artifacts_bucket
      CONTAINER_NAME = "pentest-worker"
    }
  }

  tags = {
    Name = "${var.project_name}-reconciler"
  }
}


# ---------------------------------------
# SAST Lambda - ECR Container Image
# ---------------------------------------

resource "aws_lambda_function" "sast" {
  function_name = "${var.project_name}-sast-worker"

  role         = local.lab_role_arn
  package_type = "Image"

  image_uri = "${aws_ecr_repository.sast.repository_url}:latest"

  architectures = ["x86_64"]

  timeout     = 120
  memory_size = 1024


  environment {
    variables = {
      TABLE_NAME  = aws_dynamodb_table.jobs.name
      BUCKET_NAME = local.resource_names.artifacts_bucket
    }
  }


  tags = {
    Name = "${var.project_name}-sast-worker"
  }
}

# ---------------------------------------
# SAST Queue -> Lambda
# ---------------------------------------

resource "aws_lambda_event_source_mapping" "sast" {
  event_source_arn = aws_sqs_queue.sast.arn
  function_name    = aws_lambda_function.sast.arn

  batch_size = 1
  enabled    = false

  function_response_types = [
    "ReportBatchItemFailures"
  ]
}

# ---------------------------------------
# PenTest Queue -> Dispatcher
# ---------------------------------------

resource "aws_lambda_event_source_mapping" "pentest" {
  event_source_arn = aws_sqs_queue.pentest.arn
  function_name    = aws_lambda_function.dispatcher.arn

  batch_size = 1
  enabled    = false

  function_response_types = [
    "ReportBatchItemFailures"
  ]
}

# ---------------------------------------
# DynamoDB Streams -> Notifier
# ---------------------------------------

resource "aws_lambda_event_source_mapping" "notifier" {
  event_source_arn = aws_dynamodb_table.jobs.stream_arn
  function_name    = aws_lambda_function.notifier.arn

  starting_position = "LATEST"
  batch_size        = 10
  enabled           = true

  # Bounded retries; split a failing batch to isolate the bad record.
  maximum_retry_attempts         = 3
  bisect_batch_on_function_error = true

  # Only invoke for records whose new status is COMPLETE.
  filter_criteria {
    filter {
      pattern = jsonencode({
        dynamodb = {
          NewImage = {
            status = { S = ["COMPLETE"] }
          }
        }
      })
    }
  }
}

