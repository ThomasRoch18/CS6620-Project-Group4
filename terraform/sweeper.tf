# ---------------------------------------
# Sweeper Lambda Deployment Package
# ---------------------------------------

data "archive_file" "sweeper" {
  type        = "zip"
  source_dir  = "${path.module}/../lambda-packages/sweeper"
  output_path = "${path.module}/sweeper.zip"
}

# ---------------------------------------
# Sweeper Lambda Function
# ---------------------------------------

resource "aws_lambda_function" "sweeper" {
  function_name = local.resource_names.sweeper_lambda

  role    = local.lab_role_arn
  runtime = "nodejs22.x"
  handler = "sweeper/index.handler"

  filename         = data.archive_file.sweeper.output_path
  source_code_hash = data.archive_file.sweeper.output_base64sha256

  timeout     = 30
  memory_size = 256

  environment {
    variables = {
      TABLE_NAME  = aws_dynamodb_table.jobs.name
      INDEX_NAME  = "GSI2"
      MAX_MINUTES = "10"
      BUCKET_NAME = local.resource_names.artifacts_bucket
    }
  }

  tags = {
    Name = local.resource_names.sweeper_lambda
  }
}

