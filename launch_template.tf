# launch_template.tf
#---------------------------
# Launch Template
#---------------------------
resource "aws_launch_template" "main" {
  name        = "${var.project_name}-${var.environment}-lt"
  description = "Launch template for ${var.project_name} ${var.environment} environment"

  # AMI and Instance Type
  image_id      = var.ami_id != "" ? var.ami_id : data.aws_ami.amazon_linux_2023.id
  instance_type = var.instance_type

  # Key Pair (optional)
  key_name = var.key_name != "" ? var.key_name : null

  # IAM Instance Profile
  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  # Network Configuration
  vpc_security_group_ids = [aws_security_group.ec2.id]

  # Monitoring
  monitoring {
    enabled = var.enable_monitoring
  }

  # Block Device Mappings
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = var.root_volume_size
      volume_type           = var.root_volume_type
      delete_on_termination = true
      encrypted             = true
    }
  }

  # Metadata Options (IMDSv2)
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
    instance_metadata_tags      = "enabled"
  }

  # User Data - Using templatefile for dynamic content
  user_data = filebase64("${path.module}/scripts/user_data.sh") /*, {
    # Environment variables
    environment   = var.environment
    region        = var.aws_region
    project_name  = var.project_name
    
    # Application configuration
    app_name      = var.app_name
    app_port      = var.app_port
    app_version   = var.app_version
    
    # Database configuration
    db_host       = var.db_host
    db_name       = var.db_name
    
    # S3 configuration
    s3_bucket     = var.s3_bucket
    
    # Logging
    log_level     = var.log_level
    
    # Account info
    account_id    = data.aws_caller_identity.current.account_id
  })
*/
  # Tag Specifications
  tag_specifications {
    resource_type = "instance"
    tags = {
      Name        = "${var.project_name}-${var.environment}-instance"
      Environment = var.environment
      Project     = var.project_name
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags = {
      Name        = "${var.project_name}-${var.environment}-volume"
      Environment = var.environment
      Project     = var.project_name
    }
  }

  # Update default version when template changes
  update_default_version = true

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name = "${var.project_name}-${var.environment}-lt"
  }
}
