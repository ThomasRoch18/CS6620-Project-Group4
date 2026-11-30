// Reconciler: marks a job FAILED when something went wrong that the worker
// couldn't report itself. It is triggered in two ways:
//
//  1. The SAST and pentest dead-letter queues (DLQs): a message that
//     failed 3 times ends up there.
//  2. EventBridge "ECS Task State Change" events: a pentest task stopped
//     with an error, or never started.
//
// markFailed only changes jobs that are still QUEUED or RUNNING, so a job
// that already finished is never overwritten.

const { markFailed } = require("../shared/jobs");

const CONTAINER_NAME = process.env.CONTAINER_NAME || "pentest-worker";

exports.handler = async (event) => {
  if (event.Records) {
    // Messages from a dead-letter queue
    for (const record of event.Records) {
      await handleDeadLetter(record);
    }
  } else if (event["detail-type"] === "ECS Task State Change") {
    await handleStoppedTask(event.detail);
  } else {
    console.log("Ignoring unknown event:", JSON.stringify(event));
  }
};

async function handleDeadLetter(record) {
  let scanId;
  try {
    scanId = JSON.parse(record.body).scanId;
  } catch {
    // not valid JSON
  }
  if (!scanId) {
    console.log(`Dead letter has no scanId, nothing to mark: ${record.body}`);
    return;
  }
  const changed = await markFailed(scanId, "Failed after 3 attempts (moved to the dead-letter queue)");
  console.log(`Scan ${scanId}: ${changed ? "marked FAILED" : "already finished, left as is"} (dead letter)`);
}

async function handleStoppedTask(detail) {
  // The dispatcher sets startedBy to the scan ID when it starts the task.
  const scanId = detail.startedBy;
  if (!scanId) return;

  const container = (detail.containers || []).find((c) => c.name === CONTAINER_NAME);
  const exitCode = container ? container.exitCode : undefined;

  // Exit code 0 means the worker finished normally (it already saved its result).
  if (exitCode === 0) {
    console.log(`Scan ${scanId}: task finished normally`);
    return;
  }

  const reason =
    `Pentest task stopped: ${detail.stoppedReason || "unknown reason"}` +
    (exitCode !== undefined ? ` (exit code ${exitCode})` : "");
  const changed = await markFailed(scanId, reason);
  console.log(`Scan ${scanId}: ${changed ? "marked FAILED" : "already finished, left as is"} (${reason})`);
}
