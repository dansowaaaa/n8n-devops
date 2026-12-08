output "ec2_public_ip" {
  description = "Public IP address of the n8n server"
  value       = aws_instance.n8n.public_ip
}

output "ec2_instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.n8n.id
}

output "vpc_id" {
  description = "ID of the project VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.public.id
}
output "artifact_bucket_name" {
  description = "S3 bucket used to store deployment artifacts"
  value       = aws_s3_bucket.artifacts.bucket
}
output "github_actions_role_arn" {
  description = "IAM role assumed by GitHub Actions"
  value       = aws_iam_role.github_actions.arn
}