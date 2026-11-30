"""Stand-in for the real workers (Person 2) so the dashboard and alerts can be demoed now.

Usage:
  python scripts/fake_complete.py <scanId>                      # type-aware default counts
  python scripts/fake_complete.py <sastScanId> --high 2 --medium 3 --low 1
  python scripts/fake_complete.py <pentestScanId> --pass 4 --fail 1 --warning 1 --high 1
  python scripts/fake_complete.py <scanId> --error "Blocked: internal address"   # ends FAILED

It moves the job QUEUED -> RUNNING -> COMPLETE (or FAILED) using the same conditional
writes as contracts.md, and uploads a sample report to S3.
"""
import argparse
import json
import os
import time
from datetime import datetime, timezone

import boto3

REGION = os.environ.get("AWS_REGION", "us-east-1")
table = boto3.resource("dynamodb", region_name=REGION).Table(os.environ["TABLE_NAME"])
s3 = boto3.client("s3", region_name=REGION)
bucket = os.environ["BUCKET_NAME"]

# Count flags and their defaults per scan type (contracts.md, severityCounts).
DEFAULT_COUNTS = {
    "SAST": {"HIGH": 2, "MEDIUM": 3, "LOW": 1},
    "PENTEST": {"PASS": 4, "FAIL": 1, "WARNING": 1, "HIGH": 1},
}


def now():
    """ISO 8601 UTC with milliseconds, e.g. 2026-11-29T19:57:01.709Z."""
    return datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def transition(scan_id, frm, to, extra_set="", values=None, remove_active=False):
    values = dict(values or {})
    values.update({":from": frm, ":to": to, ":u": now()})
    expr = "SET #s = :to, updatedAt = :u" + extra_set + (" REMOVE activeStatus" if remove_active else "")
    table.update_item(Key={"scanId": scan_id}, UpdateExpression=expr,
                      ConditionExpression="#s = :from", ExpressionAttributeNames={"#s": "status"},
                      ExpressionAttributeValues=values)
    print(f"{scan_id}: {frm} -> {to}")


def build_counts(ap, args, scan_type):
    defaults = DEFAULT_COUNTS.get(scan_type)
    if defaults is None:
        ap.error(f"unknown scan type {scan_type!r}")
    flags = {"HIGH": args.high, "MEDIUM": args.medium, "LOW": args.low,
             "PASS": args.pass_, "FAIL": args.fail, "WARNING": args.warning}
    wrong = [f"--{lvl.lower()}" for lvl, v in flags.items() if v is not None and lvl not in defaults]
    if wrong:
        ap.error(f"{', '.join(wrong)} not valid for a {scan_type} scan; use "
                 + " ".join(f"--{lvl.lower()}" for lvl in defaults))
    return {lvl: flags[lvl] if flags[lvl] is not None else d for lvl, d in defaults.items()}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("scan_id")
    sast = ap.add_argument_group("SAST counts (default 2 high, 3 medium, 1 low)")
    sast.add_argument("--high", type=int, help="HIGH count (SAST and PENTEST)")
    sast.add_argument("--medium", type=int)
    sast.add_argument("--low", type=int)
    pen = ap.add_argument_group("PENTEST counts (default 4 pass, 1 fail, 1 warning, 1 high)")
    pen.add_argument("--pass", dest="pass_", type=int)
    pen.add_argument("--fail", type=int)
    pen.add_argument("--warning", type=int)
    ap.add_argument("--error", metavar="MESSAGE", help="end the scan as FAILED with this errorMessage")
    a = ap.parse_args()

    item = table.get_item(Key={"scanId": a.scan_id})["Item"]
    counts = None if a.error else build_counts(ap, a, item["type"])
    started = now()
    transition(a.scan_id, "QUEUED", "RUNNING", ", attempts = attempts + :one, activeStatus = :run",
               {":one": 1, ":run": "RUNNING"})
    time.sleep(2)
    if a.error:
        transition(a.scan_id, "RUNNING", "FAILED", ", errorMessage = :m", {":m": a.error}, remove_active=True)
        return
    key = f"reports/{a.scan_id}.json"
    report = {"scanId": a.scan_id, "type": item["type"], "target": item["target"], "startedAt": started,
              "completedAt": now(), "summary": counts,
              "results": {"note": "Sample report from fake_complete.py; real workers put scanner output here."}}
    s3.put_object(Bucket=bucket, Key=key, Body=json.dumps(report, indent=2), ContentType="application/json")
    transition(a.scan_id, "RUNNING", "COMPLETE", ", severityCounts = :c, s3ReportKey = :k",
               {":c": counts, ":k": key}, remove_active=True)


if __name__ == "__main__":
    main()
