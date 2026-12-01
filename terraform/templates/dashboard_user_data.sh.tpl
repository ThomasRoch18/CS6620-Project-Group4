#!/bin/bash
# Dashboard bootstrap (Amazon Linux 2023). Rendered by templatefile() in dashboard.tf.
# Clones the repo, installs the Flask app and runs it with gunicorn on port 5000 behind the ALB.
set -euxo pipefail

dnf install -y git python3-pip

rm -rf /opt/ush
git clone --depth 1 --branch ${repo_branch} ${repo_url} /opt/ush
pip3 install -r /opt/ush/dashboard/requirements.txt

cat > /etc/ush-dashboard.env <<'ENV'
AWS_REGION=${aws_region}
TABLE_NAME=${table_name}
BUCKET_NAME=${bucket_name}
SAST_QUEUE_URL=${sast_queue_url}
PENTEST_QUEUE_URL=${pentest_queue_url}
DEFAULT_TEAM=team-a
ENV

cat > /etc/systemd/system/ush-dashboard.service <<'UNIT'
[Unit]
Description=Unified Security Hub dashboard
After=network-online.target
Wants=network-online.target

[Service]
WorkingDirectory=/opt/ush/dashboard
EnvironmentFile=/etc/ush-dashboard.env
ExecStart=/usr/local/bin/gunicorn -w 2 -b 0.0.0.0:5000 app:app
Restart=always

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable --now ush-dashboard
