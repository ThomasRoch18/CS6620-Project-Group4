// Dispatcher: a Lambda triggered by the pentest SQS queue.
// For each scan request, it starts one pentest worker task on Fargate.
// (This is the same "run-task" call you used to run by hand.)
//
// Message format: { "scanId": "...", "targetUrl": "http://..." }
//
// If ECS can't start the task, the error makes Lambda report a failure,
// so SQS tries again. After 3 tries the message goes to the DLQ.

const { ECSClient, RunTaskCommand } = require("@aws-sdk/client-ecs");

const ecs = new ECSClient({});
const CONTAINER_NAME = process.env.CONTAINER_NAME || "pentest-worker";

exports.handler = async (event) => {
  // The queue trigger uses batch size 1, so there is one message each time.
  for (const record of event.Records) {
    const { scanId, targetUrl } = JSON.parse(record.body);
    console.log(`Scan ${scanId}: starting pentest task for ${targetUrl}`);

    const result = await ecs.send(
      new RunTaskCommand({
        cluster: process.env.CLUSTER,
        taskDefinition: process.env.TASK_DEFINITION,
        launchType: "FARGATE",
        startedBy: scanId, // lets the reconciler match a stopped task to its job
        networkConfiguration: {
          awsvpcConfiguration: {
            subnets: process.env.SUBNETS.split(","),
            securityGroups: process.env.SECURITY_GROUPS.split(","),
            assignPublicIp: process.env.ASSIGN_PUBLIC_IP || "DISABLED",
          },
        },
        overrides: {
          containerOverrides: [
            {
              name: CONTAINER_NAME,
              environment: [
                { name: "SCAN_ID", value: scanId },
                { name: "TARGET_URL", value: targetUrl },
                // internal targets the SSRF guard should still allow (our test target)
                { name: "ALLOWED_TARGETS", value: process.env.ALLOWED_TARGETS || "" },
              ],
            },
          ],
        },
      })
    );

    // RunTask can "succeed" but still report that no task was started.
    if (result.failures && result.failures.length > 0) {
      throw new Error(`Could not start task for ${scanId}: ${JSON.stringify(result.failures)}`);
    }
    console.log(`Scan ${scanId}: task started ${result.tasks[0].taskArn}`);
  }
};
