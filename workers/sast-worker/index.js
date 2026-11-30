// SAST worker: a Lambda function triggered by the SAST SQS queue.
//
// A message is one of:
//   { "scanId": "...", "code": "..." }    scan a pasted code snippet
//   { "scanId": "...", "s3Key": "..." }   scan an uploaded zip (uploads/{scanId}.zip)
//
// For each scan request it:
//   1. marks the job RUNNING
//   2. runs the provided SAST scanner on the code (or the unzipped files)
//   3. saves the report to S3
//   4. marks the job COMPLETE
//
// Bad input (no code, missing or unsafe zip) is marked FAILED right away.
// Anything unexpected throws an error, so SQS sends the message again later.
// After 3 tries, SQS moves it to the dead-letter queue (DLQ).

const fs = require("fs");
const os = require("os");
const path = require("path");
const AdmZip = require("adm-zip");
const { S3Client, GetObjectCommand } = require("@aws-sdk/client-s3");
const { markRunning, markComplete, markFailed, saveReport } = require("./shared/jobs");
const { scanCode, scanDirectory, countSeverities } = require("./scan-adapter");

const s3 = new S3Client({});
const MAX_UNZIPPED_MB = Number(process.env.MAX_UNZIPPED_MB || 50);

// Lambda calls this with messages from SQS. The queue trigger is set to
// batch size 1, so there is one message each time.
exports.handler = async (event) => {
  for (const record of event.Records) {
    const message = JSON.parse(record.body);
    await runScan(message);
  }
};

async function runScan({ scanId, code, s3Key }) {
  console.log(`Scan ${scanId}: received (${s3Key ? "zip " + s3Key : "code snippet"})`);

  // 1. QUEUED -> RUNNING. If this doesn't work, the job is already
  //    finished or doesn't exist, so there is nothing to do.
  const started = await markRunning(scanId);
  if (!started) {
    console.log(`Scan ${scanId}: skipped (already finished or not found)`);
    return;
  }

  // 2. Scan the zip or the snippet.
  let result;
  if (s3Key) {
    result = await scanZip(scanId, s3Key);
  } else if (typeof code === "string" && code.trim() !== "") {
    result = await scanCode(code);
  } else {
    // Bad input: retrying would fail the same way, so mark FAILED now.
    await markFailed(scanId, "No code or zip was provided");
    console.log(`Scan ${scanId}: FAILED (no code or zip)`);
    return;
  }
  if (result === null) return; // scanZip already marked the job FAILED

  // 3-4. Save the report, mark COMPLETE.
  const reportKey = await saveReport(scanId, "SAST", result);
  const counts = countSeverities(result);
  await markComplete(scanId, counts, reportKey);
  console.log(`Scan ${scanId}: COMPLETE`, JSON.stringify(counts));
}

// Downloads the zip from S3, unzips it into a temporary folder, and scans it.
// Returns null (after marking the job FAILED) if the zip is missing or unsafe.
async function scanZip(scanId, s3Key) {
  let zip;
  try {
    const obj = await s3.send(new GetObjectCommand({ Bucket: process.env.BUCKET_NAME, Key: s3Key }));
    zip = new AdmZip(Buffer.from(await obj.Body.transformToByteArray()));
  } catch (err) {
    if (err.name !== "NoSuchKey") throw err; // other S3 errors: let SQS retry
    await markFailed(scanId, `Upload not found: ${s3Key}`);
    return null;
  }

  const folder = fs.mkdtempSync(path.join(os.tmpdir(), `scan-${scanId}-`));
  try {
    // Safety checks before unzipping anything:
    //  - total size, so a "zip bomb" can't fill up the Lambda's disk
    //  - file paths, so "../../something" can't escape the folder
    let totalBytes = 0;
    for (const entry of zip.getEntries()) {
      totalBytes += entry.header.size;
      const destination = path.resolve(folder, entry.entryName);
      if (!destination.startsWith(folder + path.sep)) {
        await markFailed(scanId, `Unsafe file path in zip: ${entry.entryName}`);
        return null;
      }
    }
    if (totalBytes > MAX_UNZIPPED_MB * 1024 * 1024) {
      await markFailed(scanId, `Zip is larger than ${MAX_UNZIPPED_MB} MB once unzipped`);
      return null;
    }

    zip.extractAllTo(folder, true);
    const findings = await scanDirectory(folder);

    // Show file paths relative to the zip (e.g. "src/app.js"), not the temp folder.
    for (const finding of findings) {
      if (finding.file) finding.file = path.relative(folder, finding.file);
    }
    return findings;
  } finally {
    fs.rmSync(folder, { recursive: true, force: true }); // clean up /tmp
  }
}
