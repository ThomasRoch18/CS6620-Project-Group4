
locals {
  name_prefix = var.project_name

  resource_names = {
    jobs_table       = "${local.name_prefix}-scans"
    artifacts_bucket = "${local.name_prefix}-reports-${data.aws_caller_identity.current.account_id}"

    sast_queue    = "${local.name_prefix}-sast-queue"
    pentest_queue = "${local.name_prefix}-pentest-queue"
    sast_dlq      = "${local.name_prefix}-sast-dlq"
    pentest_dlq   = "${local.name_prefix}-pentest-dlq"

    findings_sns = "${local.name_prefix}-findings"
    ops_sns      = "${local.name_prefix}-ops"

    sast_ecr        = "${local.name_prefix}-sast-worker"
    pentest_ecr     = "${local.name_prefix}-pentest-worker"
    test_target_ecr = "${local.name_prefix}-test-target"

    ecs_cluster = "${local.name_prefix}-cluster"

    sast_lambda       = "${local.name_prefix}-sast-worker"
    dispatcher_lambda = "${local.name_prefix}-dispatcher"
    reconciler_lambda = "${local.name_prefix}-reconciler"
    sweeper_lambda    = "${local.name_prefix}-sweeper"
    notifier_lambda   = "${local.name_prefix}-notifier"
  }
}
