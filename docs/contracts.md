# Contracts: Unified Security Hub

Shared formats every component must follow. Changing anything here needs agreement from the whole team.

---

## 1. SQS messages

### SAST queue (`ush-sast-queue`)

```json
{
  "scanId": "uuid",
  "type": "SAST",
  "mode": "snippet | zip",
  "code": "const password = \"admin123\";",
  "s3Key": "uploads/{scanId}.zip",
  "teamId": "team-a"
}
```

- `mode = snippet` sends `code`, and `s3Key` is omitted.
- `mode = zip` sends `s3Key`, and `code` is omitted.

### Pentest queue (`ush-pentest-queue`)

```json
{
  "scanId": "uuid",
  "type": "PENTEST",
  "targetUrl": "https://example.com/api/users",
  "teamId": "team-a"
}
```

### Queue settings

- `ush-sast-queue`: `VisibilityTimeout` = 720 seconds (6x the SAST Lambda's 120-second timeout, as AWS
  recommends for Lambda SQS triggers).
- `ush-pentest-queue`: `VisibilityTimeout` = 90 seconds (the dispatcher only starts the Fargate task).
- Dead-letter queues `ush-sast-dlq` and `ush-pentest-dlq`, `maxReceiveCount` = 3.

---

## 2. DynamoDB item (`ush-scans`)

| Field | Type | Notes |
|---|---|---|
| `scanId` | string | Partition key (UUID) |
| `teamId` | string | GSI1 partition key |
| `createdAt` | string | ISO 8601 UTC with milliseconds, GSI1 sort key |
| `type` | string | `SAST` or `PENTEST` |
| `target` | string | Snippet preview, S3 key, or URL |
| `status` | string | `QUEUED`, `RUNNING`, `COMPLETE` or `FAILED` |
| `activeStatus` | string | GSI2 partition key. `QUEUED` when created, `RUNNING` when a worker starts; removed on `COMPLETE` / `FAILED` |
| `updatedAt` | string | ISO 8601 UTC with milliseconds, GSI2 sort key |
| `severityCounts` | map | SAST: `{ "HIGH": 2, "MEDIUM": 3, "LOW": 1 }`. PENTEST: `{ "PASS": 4, "FAIL": 1, "WARNING": 1, "HIGH": 1 }` |
| `s3ReportKey` | string | `reports/{scanId}.json` |
| `errorMessage` | string | Only when `FAILED` |
| `attempts` | number | Incremented each time a worker starts the job |
| `ttl` | number | Epoch seconds for auto-expiry (DynamoDB TTL is enabled on this attribute) |

### Indexes

| Index | Partition key | Sort key | Projection | Used for |
|---|---|---|---|---|
| Table | `scanId` | none | n/a | Get one scan |
| GSI1 | `teamId` | `createdAt` | `ALL` | A team's scans, newest first |
| GSI2 (sparse) | `activeStatus` | `updatedAt` | `KEYS_ONLY` | Sweeper finds stuck jobs (then reads the item by `scanId`) |

### Timestamps

All timestamps (`createdAt`, `updatedAt`, report `scannedAt`) are ISO 8601 in UTC with
milliseconds and a `Z` suffix, for example `2026-11-29T19:57:01.709Z`. In Python:
`datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")`; in Node,
`new Date().toISOString()`.

### Who writes which status

| Writer | Transition | Condition | `activeStatus` |
|---|---|---|---|
| Dashboard | creates `QUEUED` | item must not already exist | set to `QUEUED` |
| Worker | `QUEUED` → `RUNNING` | status is `QUEUED` | set to `RUNNING` |
| Worker | `RUNNING` → `COMPLETE` | status is `RUNNING` | removed |
| Reconciler / sweeper | `QUEUED` or `RUNNING` → `FAILED` | status is `QUEUED` or `RUNNING` | removed |

All writes are conditional, so retries and races never overwrite a finished job.

---

## 3. S3 paths (`ush-reports-{accountId}`)

| Path | Written by | Contents |
|---|---|---|
| `uploads/{scanId}.zip` | Browser (presigned URL) | Repo zip for SAST |
| `reports/{scanId}.json` | Worker | Full report (format below) |

---

## 4. Report JSON (both scan types)

Written by `saveReport()` in `workers/shared/jobs.js`:

```json
{
  "scanId": "uuid",
  "type": "SAST | PENTEST",
  "scannedAt": "2026-11-16T15:00:04.512Z",
  "result": []
}
```

- `result` is the raw output of `scanner.js` (SAST: list of findings) or `tester.js` (pentest: list of
  test results), unchanged.
- The report has no summary. The dashboard and the notifier take counts from `severityCounts` in
  DynamoDB: SAST `HIGH` / `MEDIUM` / `LOW`, PENTEST `PASS` / `FAIL` / `WARNING` / `HIGH`
  (HIGH = failed tests with high severity).
- The notifier emails the findings topic on the transition into `COMPLETE` when `HIGH` > 0 (either type).

---

## 5. Pentest task (ECS RunTask)

- `startedBy` = `scanId`. The reconciler uses this to map ECS stopped events back to the job.
- Environment overrides: `SCAN_ID`, `TARGET_URL`, `TEAM_ID`.

---

## 6. Naming and tags

- **Resource names:** `ush-{resource}`, with no environment in the name: `ush-scans`, `ush-sast-queue`,
  `ush-pentest-queue`, `ush-sast-dlq`, `ush-pentest-dlq`, `ush-reports-{accountId}`, `ush-findings`,
  `ush-ops`, `ush-notifier`, `ush-dashboard` (EC2 `Name` tag), `ush-dashboard-sg`.
- **Tags on every resource** (Terraform `default_tags` in `terraform/providers.tf`):
  - `Project = ush`
  - `Environment = dev`
  - `ManagedBy = Terraform`
- The `setup/` scripts are for own-account testing only and tag `ManagedBy = manual`.

---

## 7. Environment variables

| Variable | Used by |
|---|---|
| `TABLE_NAME` | All |
| `BUCKET_NAME` | Dashboard, workers |
| `SAST_QUEUE_URL` | Dashboard |
| `PENTEST_QUEUE_URL` | Dashboard |
| `CLUSTER`, `TASK_DEFINITION`, `SUBNETS`, `SECURITY_GROUPS`, `ASSIGN_PUBLIC_IP`, `ALLOWED_TARGETS`, `CONTAINER_NAME` | Dispatcher |
| `FINDINGS_TOPIC_ARN` | Notifier |
| `DASHBOARD_URL` | Notifier (link in alert emails; `http://<ALB DNS>`) |

No hardcoded names or ARNs in code.
