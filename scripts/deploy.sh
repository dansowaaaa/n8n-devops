
#!/bin/bash

set -Eeuo pipefail

APP_DIR="/opt/n8n"
PROJECT_NAME="n8n-devops"
PARAMETER_PREFIX="/${PROJECT_NAME}"

echo "Starting n8n deployment..."

# 1. Move into the application directory
cd "$APP_DIR"

# 2. Check required deployment files
if [ ! -f compose.yaml ]; then
    echo "ERROR: compose.yaml is missing."
    exit 1
fi

# 3. Confirm the EBS data volume is mounted
if ! mountpoint -q /mnt/n8n-data; then
    echo "ERROR: EBS data volume is not mounted."
    exit 1
fi

# 4. Check required tools
for tool in aws docker curl; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: Required tool $tool is not installed."
        exit 1
    fi
done

# 5. Retrieve the AWS region using EC2 instance metadata
TOKEN=$(curl -fsS -X PUT \
    "http://169.254.169.254/latest/api/token" \
    -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")

AWS_REGION=$(curl -fsS \
    -H "X-aws-ec2-metadata-token: $TOKEN" \
    "http://169.254.169.254/latest/meta-data/placement/region")

export AWS_DEFAULT_REGION="$AWS_REGION"

# 6. Retrieve secrets from Systems Manager Parameter Store
echo "Retrieving application secrets..."

POSTGRES_PASSWORD=$(aws ssm get-parameter \
    --name "${PARAMETER_PREFIX}/POSTGRES_PASSWORD" \
    --with-decryption \
    --query "Parameter.Value" \
    --output text)

N8N_ENCRYPTION_KEY=$(aws ssm get-parameter \
    --name "${PARAMETER_PREFIX}/N8N_ENCRYPTION_KEY" \
    --with-decryption \
    --query "Parameter.Value" \
    --output text)

# 7. Create a protected environment file
umask 077

TEMP_ENV=$(mktemp "${APP_DIR}/.env.XXXXXX")

printf 'POSTGRES_PASSWORD=%s\nN8N_ENCRYPTION_KEY=%s\n' \
    "$POSTGRES_PASSWORD" \
    "$N8N_ENCRYPTION_KEY" > "$TEMP_ENV"

chmod 600 "$TEMP_ENV"
mv "$TEMP_ENV" "${APP_DIR}/.env"

unset POSTGRES_PASSWORD N8N_ENCRYPTION_KEY TOKEN

# 8. Validate Docker Compose configuration
echo "Validating Docker Compose configuration..."
docker compose config --quiet

# 9. Download application images
echo "Pulling application images..."
docker compose pull

# 10. Start or update the application
echo "Starting application containers..."
docker compose up -d --remove-orphans

# 11. Display container status
docker compose ps

echo "n8n deployment completed."
