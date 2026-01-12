# terraform.tfvars
aws_region   = "us-east-1"
project_name = "myapp"
environment  = "dev"

# Network
vpc_id             = "vpc-0d3e202728ca523a9"
private_subnet_ids = ["subnet-0f725e177bec9f5c0", "subnet-08a68e304be964d76"]
public_subnet_ids  = ["subnet-0ce900676dc0a3787", "subnet-03ba14f886e220a91"]

# EC2 Configuration
instance_type     = "t3.small"
key_name          = "test"
root_volume_size  = 30
enable_monitoring = true

# ASG Configuration
asg_min_size         = 1
asg_max_size         = 5
asg_desired_capacity = 2

# Application Configuration
app_name    = "webapp"
app_port    = 80
app_version = "v1.0.0"
db_host     = "mydb.xxxxx.us-east-1.rds.amazonaws.com"
db_name     = "appdb"
s3_bucket   = "arangodb-metrics-configs"
log_level   = "INFO"

# SSL Configuration
enable_ssl          = false
ssl_certificate_arn = ""
