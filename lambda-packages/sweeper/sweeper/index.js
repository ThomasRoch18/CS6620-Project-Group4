// Sweeper: runs every 5 minutes on an EventBridge schedule. Any job that has
// been QUEUED or RUNNING for too long is marked FAILED, so nothing stays
// stuck on the dashboard. It is the safety net if every other check misses.
//
// It uses the GSI2 index (activeStatus + updatedAt). Only jobs that are still
// in progress have activeStatus, so this index stays small and fast.

const { DynamoDBClient } = require("@aws-sdk/client-dynamodb");
const { DynamoDBDocumentClient, QueryCommand } = require("@aws-sdk/lib-dynamodb");
const { markFailed } = require("../shared/jobs");

const db = DynamoDBDocumentClient.from(new DynamoDBClient({}));
const INDEX_NAME = process.env.INDEX_NAME || "GSI2";
const MAX_MINUTES = Number(process.env.MAX_MINUTES || 10);

exports.handler = async () => {
  // Anything last updated before this time counts as stuck.
  const cutoff = new Date(Date.now() - MAX_MINUTES * 60 * 1000).toISOString();
  let count = 0;

  for (const status of ["QUEUED", "RUNNING"]) {
    const stuckJobs = await findStuckJobs(status, cutoff);
    for (const job of stuckJobs) {
      const changed = await markFailed(job.scanId, `Timed out: still ${status} after ${MAX_MINUTES} minutes`);
      if (changed) {
        count += 1;
        console.log(`Scan ${job.scanId}: marked FAILED (stuck ${status})`);
      }
    }
  }

  console.log(`Sweep done: ${count} stuck job(s) marked FAILED`);
  return { markedFailed: count };
};

// Returns every job with this activeStatus that was last updated before the cutoff.
async function findStuckJobs(status, cutoff) {
  const jobs = [];
  let startKey;
  do {
    const params = {
      TableName: process.env.TABLE_NAME,
      IndexName: INDEX_NAME,
      KeyConditionExpression: "activeStatus = :status AND updatedAt < :cutoff",
      ExpressionAttributeValues: { ":status": status, ":cutoff": cutoff },
    };
    if (startKey) params.ExclusiveStartKey = startKey; // next page of results
    const page = await db.send(new QueryCommand(params));
    jobs.push(...page.Items);
    startKey = page.LastEvaluatedKey;
  } while (startKey);
  return jobs;
}
