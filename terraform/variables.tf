variable "aws_region" {
  description = "AWS region where the n8n infrastructure will be deployed"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "EC2 instance type for the n8n server"
  type        = string
  default     = "t3.small"
}

variable "project_name" {
  description = "Name used to identify project resources"
  type        = string
  default     = "n8n-devops"
}