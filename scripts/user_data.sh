
#!/bin/bash

set -Eeuo pipefail

LOG_FILE="/var/log/n8n-bootstrap.log"
exec > >(tee -a "$LOG_FILE") 2>&1

echo "Starting n8n server bootstrap..."

# 1. Update Amazon Linux
dnf update -y

# 2. Install required packages
dnf install -y docker amazon-cloudwatch-agent xfsprogs curl awscli-2

# 3. Start Docker
systemctl enable --now docker

# 4. Install Docker Compose plugin
mkdir -p /usr/local/lib/docker/cli-plugins

curl -fSL \
  "https://github.com/docker/compose/releases/latest/download/docker-compose-linux-$(uname -m)" \
  -o /usr/local/lib/docker/cli-plugins/docker-compose

chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

# 5. Start AWS Systems Manager Agent
systemctl enable --now amazon-ssm-agent

# 6. Identify the root disk
ROOT_SOURCE=$(findmnt -n -o SOURCE /)
ROOT_DISK="/dev/$(lsblk -no PKNAME "$ROOT_SOURCE" | head -n 1)"

# 7. Wait for the additional EBS volume
DATA_DEVICE=""

for attempt in $(seq 1 60); do
  for disk in $(lsblk -dnpo NAME,TYPE | awk '$2 == "disk" {print $1}'); do
    if [ "$disk" != "$ROOT_DISK" ]; then
      DATA_DEVICE="$disk"
      break
    fi
  done

  if [ -n "$DATA_DEVICE" ]; then
    break
  fi

  echo "Waiting for the EBS data volume..."
  sleep 5
done

if [ -z "$DATA_DEVICE" ]; then
  echo "ERROR: EBS data volume was not detected."
  exit 1
fi

echo "Found EBS volume: $DATA_DEVICE"

# 8. Format the volume only if it has no filesystem
if ! blkid "$DATA_DEVICE" >/dev/null 2>&1; then
  echo "Creating XFS filesystem..."
  mkfs.xfs "$DATA_DEVICE"
fi

# 9. Mount the EBS volume using its UUID
DATA_UUID=$(blkid -s UUID -o value "$DATA_DEVICE")

mkdir -p /mnt/n8n-data

if ! grep -q "$DATA_UUID" /etc/fstab; then
  echo "UUID=$DATA_UUID /mnt/n8n-data xfs defaults,nofail 0 2" >> /etc/fstab
fi

mount -a

# 10. Create application data directories
mkdir -p /mnt/n8n-data/postgres
mkdir -p /mnt/n8n-data/n8n

chown -R 999:999 /mnt/n8n-data/postgres
chown -R 1000:1000 /mnt/n8n-data/n8n

# 11. Configure CloudWatch
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<'EOF'
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/messages",
            "log_group_name": "/${project_name}/server",
            "log_stream_name": "{instance_id}/system"
          },
          {
            "file_path": "/var/log/cloud-init-output.log",
           "log_group_name": "/${project_name}/server",
            "log_stream_name": "{instance_id}/startup"
          },
          {
            "file_path": "/var/log/n8n-bootstrap.log",
           "log_group_name": "/${project_name}/server",
            "log_stream_name": "{instance_id}/bootstrap"
          }
        ]
      }
    }
  }
}
EOF

# 12. Start CloudWatch Agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json \
  -s

echo "Server bootstrap completed successfully."
