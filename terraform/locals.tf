locals {
  name_prefix = "${var.project_name}-${var.environment}"

  resource_names = {
    artifacts_bucket = coalesce(
      var.resource_name_overrides.artifacts_bucket,
      "${local.name_prefix}-artifacts"
    )

    jobs_table = coalesce(
      var.resource_name_overrides.jobs_table,
      "${local.name_prefix}-jobs"
    )

    sast_ecr = coalesce(
      var.resource_name_overrides.sast_ecr,
      "${local.name_prefix}-sast"
    )

    pentest_ecr = coalesce(
      var.resource_name_overrides.pentest_ecr,
      "${local.name_prefix}-pentest"
    )

    sast_queue = coalesce(
      var.resource_name_overrides.sast_queue,
      "${local.name_prefix}-sast-queue"
    )

    pentest_queue = coalesce(
      var.resource_name_overrides.pentest_queue,
      "${local.name_prefix}-pentest-queue"
    )

    dispatcher_lambda = coalesce(
      var.resource_name_overrides.dispatcher_lambda,
      "${local.name_prefix}-dispatcher"
    )

    reconciler_lambda = coalesce(
      var.resource_name_overrides.reconciler_lambda,
      "${local.name_prefix}-reconciler"
    )

    notifier_lambda = coalesce(
      var.resource_name_overrides.notifier_lambda,
      "${local.name_prefix}-notifier"
    )

    notifications_sns = coalesce(
      var.resource_name_overrides.notifications_sns,
      "${local.name_prefix}-notifications"
    )
  }
}
