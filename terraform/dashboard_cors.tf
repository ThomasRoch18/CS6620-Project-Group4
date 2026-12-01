# ---------------------------------------
# S3 CORS for dashboard zip uploads
# ---------------------------------------
# The browser PUTs project zips straight to S3 with a presigned URL from the dashboard.

resource "aws_s3_bucket_cors_configuration" "artifacts" {
  bucket = local.resource_names.artifacts_bucket

  cors_rule {
    allowed_methods = ["PUT"]
    allowed_origins = ["http://${aws_lb.dashboard.dns_name}"]
    allowed_headers = ["*"]
    max_age_seconds = 3000
  }
}

