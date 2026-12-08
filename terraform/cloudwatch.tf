resource "aws_cloudwatch_log_group" "n8n" {
  name              = "/${var.project_name}/server"
  retention_in_days = 14

  tags = {
    Name    = "${var.project_name}-logs"
    Project = var.project_name
  }
}