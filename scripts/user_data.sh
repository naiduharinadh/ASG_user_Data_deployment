# scripts/user_data.sh
#!/bin/bash
set -e

#---------------------------
# Logging Setup
#---------------------------
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1
echo "=========================================="
echo "User Data Script Started: $(date)"
echo "=========================================="

#---------------------------
# Variables from Terraform
#---------------------------
export ENVIRONMENT="${environment}"
export AWS_REGION="${region}"
export PROJECT_NAME="${project_name}"
export APP_NAME="${app_name}"
export APP_PORT="${app_port}"
export APP_VERSION="${app_version}"
export DB_HOST="${db_host}"
export DB_NAME="${db_name}"
export S3_BUCKET="${s3_bucket}"
export LOG_LEVEL="${log_level}"
export AWS_ACCOUNT_ID="${account_id}"

echo "Environment: $ENVIRONMENT"
echo "Region: $AWS_REGION"
echo "App Name: $APP_NAME"
echo "App Port: $APP_PORT"

#---------------------------
# System Update
#---------------------------
echo "Updating system packages..."
dnf update -y

#---------------------------
# Install Required Packages
#---------------------------
echo "Installing required packages..."
dnf install -y \
    docker \
    git \
    jq \
    htop \
    wget \
    curl \
    unzip \
    amazon-cloudwatch-agent

#---------------------------
# Install AWS CLI v2
#---------------------------
echo "Installing AWS CLI v2..."
if ! command -v aws &> /dev/null; then
    curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
    unzip awscliv2.zip
    ./aws/install
    rm -rf aws awscliv2.zip
fi

#---------------------------
# Configure Environment File
#---------------------------
echo "Creating environment configuration..."
mkdir -p /etc/${app_name}

cat > /etc/${app_name}/environment <<EOF
ENVIRONMENT=${environment}
AWS_REGION=${region}
APP_NAME=${app_name}
APP_PORT=${app_port}
APP_VERSION=${app_version}
DB_HOST=${db_host}
DB_NAME=${db_name}
S3_BUCKET=${s3_bucket}
LOG_LEVEL=${log_level}
EOF

chmod 644 /etc/${app_name}/environment

#---------------------------
# Configure Application Config
#---------------------------
echo "Creating application configuration..."
cat > /etc/${app_name}/config.json <<EOF
{
  "environment": "${environment}",
  "application": {
    "name": "${app_name}",
    "port": ${app_port},
    "version": "${app_version}"
  },
  "database": {
    "host": "${db_host}",
    "name": "${db_name}"
  },
  "aws": {
    "region": "${region}",
    "s3_bucket": "${s3_bucket}"
  },
  "logging": {
    "level": "${log_level}"
  }
}
EOF

chmod 644 /etc/${app_name}/config.json

#---------------------------
# Start and Enable Docker
#---------------------------
echo "Starting Docker service..."
systemctl start docker
systemctl enable docker

# Add ec2-user to docker group
usermod -aG docker ec2-user

#---------------------------
# Configure CloudWatch Agent
#---------------------------
echo "Configuring CloudWatch Agent..."
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json <<EOF
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "root"
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/messages",
            "log_group_name": "/${project_name}/${environment}/system",
            "log_stream_name": "{instance_id}/messages"
          },
          {
            "file_path": "/var/log/user-data.log",
            "log_group_name": "/${project_name}/${environment}/user-data",
            "log_stream_name": "{instance_id}/user-data"
          },
          {
            "file_path": "/var/log/${app_name}/*.log",
            "log_group_name": "/${project_name}/${environment}/application",
            "log_stream_name": "{instance_id}/app"
          }
        ]
      }
    }
  },
  "metrics": {
    "namespace": "${project_name}/${environment}",
    "metrics_collected": {
      "cpu": {
        "measurement": ["cpu_usage_idle", "cpu_usage_user", "cpu_usage_system"],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": ["used_percent"],
        "metrics_collection_interval": 60,
        "resources": ["*"]
      },
      "mem": {
        "measurement": ["mem_used_percent"],
        "metrics_collection_interval": 60
      }
    }
  }
}
EOF

# Start CloudWatch Agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config \
    -m ec2 \
    -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json \
    -s

#---------------------------
# Install Application (Example: Nginx)
#---------------------------
echo "Installing and configuring Nginx..."
dnf install -y nginx

# Configure Nginx
cat > /etc/nginx/conf.d/${app_name}.conf <<EOF
server {
    listen ${app_port};
    server_name _;

    location / {
        root /var/www/${app_name};
        index index.html;
    }

    location /health {
        access_log off;
        return 200 'healthy';
        add_header Content-Type text/plain;
    }

    location /status {
        stub_status on;
        access_log off;
    }
}
EOF

# Create web root
mkdir -p /var/www/${app_name}

# Create index page with instance info
INSTANCE_ID=$(curl -s http://169.254.169.254/latest/meta-data/instance-id)
PRIVATE_IP=$(curl -s http://169.254.169.254/latest/meta-data/local-ipv4)
AZ=$(curl -s http://169.254.169.254/latest/meta-data/placement/availability-zone)

cat > /var/www/${app_name}/index.html <<EOF
<!DOCTYPE html>
<html>
<head>
    <title>${app_name} - ${environment}</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 40px; background: #f5f5f5; }
        .container { background: white; padding: 30px; border-radius: 10px; box-shadow: 0 2px 5px rgba(0,0,0,0.1); }
        h1 { color: #333; }
        .info { background: #e7f3ff; padding: 15px; border-radius: 5px; margin: 10px 0; }
        .label { font-weight: bold; color: #666; }
    </style>
</head>
<body>
    <div class="container">
        <h1>🚀 ${app_name}</h1>
        <div class="info">
            <p><span class="label">Environment:</span> ${environment}</p>
            <p><span class="label">Version:</span> ${app_version}</p>
            <p><span class="label">Instance ID:</span> $INSTANCE_ID</p>
            <p><span class="label">Private IP:</span> $PRIVATE_IP</p>
            <p><span class="label">Availability Zone:</span> $AZ</p>
            <p><span class="label">Region:</span> ${region}</p>
        </div>
        <p>Deployed at: $(date)</p>
    </div>
</body>
</html>
EOF

# Start Nginx
systemctl start nginx
systemctl enable nginx

#---------------------------
# Download Application from S3 (Optional)
#---------------------------
%{ if s3_bucket != "" }
echo "Downloading application from S3..."
aws s3 cp s3://${s3_bucket}/releases/${app_version}/ /opt/${app_name}/ --recursive || true
%{ endif }

#---------------------------
# Signal Success (for CloudFormation/ASG)
#---------------------------
echo "=========================================="
echo "User Data Script Completed: $(date)"
echo "=========================================="

# Optional: Send signal to CloudFormation
# /opt/aws/bin/cfn-signal -e $? --stack ${project_name}-${environment} --resource AutoScalingGroup --region ${region}
