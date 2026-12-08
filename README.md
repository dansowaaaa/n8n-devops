# n8n DevOps Project

## Overview

This project demonstrates the deployment and management of a self-hosted n8n automation platform on AWS.

The infrastructure is defined using Terraform, while Docker Compose runs n8n alongside PostgreSQL on an Amazon EC2 instance. GitHub Actions handles Terraform validation and provides a separate, manually triggered application deployment workflow.

The project focuses on infrastructure as code, containerisation, CI/CD, secure access management, persistent storage and monitoring.

## Architecture

The architecture diagram illustrates the AWS infrastructure, application components and deployment workflow.

[View the AWS Architecture Diagram](docs/architecture.md)

## Technology Stack

- **Cloud:** AWS
- **Infrastructure as Code:** Terraform
- **Compute:** Amazon EC2
- **Containers:** Docker and Docker Compose
- **Application:** n8n
- **Database:** PostgreSQL 16
- **CI/CD:** GitHub Actions
- **Authentication:** GitHub Actions OIDC and AWS IAM
- **Remote Management:** AWS Systems Manager
- **Secrets Management:** AWS Systems Manager Parameter Store
- **Artifact Storage:** Amazon S3
- **Monitoring:** Amazon CloudWatch
- **Operating System:** Amazon Linux 2023

## Infrastructure

Terraform defines the AWS environment, including:

- A VPC with a public subnet.
- An Internet Gateway and public route table.
- An EC2 instance running Amazon Linux 2023.
- A security group with no inbound rules.
- An encrypted EBS volume for persistent application data.
- IAM roles and policies for the EC2 instance and GitHub Actions.
- A private S3 bucket for deployment artifacts.
- A CloudWatch log group with a 14-day retention period.

The EC2 instance is managed through Systems Manager rather than direct SSH access.

## Application Architecture

Docker Compose runs two services on the EC2 instance:

**n8n**

The workflow automation platform runs in a Docker container and connects to PostgreSQL for database operations. Its port is bound to `127.0.0.1:5678`, keeping it from being directly exposed through the instance's public network interface.

**PostgreSQL**

PostgreSQL 16 provides the database for n8n. The database and n8n application data are stored on a separate EBS volume mounted at `/mnt/n8n-data`, allowing application data to persist independently of the container lifecycle.

## CI/CD and Deployment

The project uses two separate GitHub Actions workflows.

**Terraform Checks**

Triggered by pushes and pull requests targeting the `main` branch. The workflow checks Terraform formatting, initializes the configuration without a backend and validates the Terraform configuration.

This workflow validates infrastructure code; it does not provision AWS resources.

**Manual Application Deployment**

Triggered manually through GitHub Actions. The workflow uses OpenID Connect to authenticate with AWS without storing long-lived AWS access keys in GitHub.

It packages the deployment files, uploads the archive to S3 and uses AWS Systems Manager Run Command to execute the deployment script on the EC2 instance.

The deployment script retrieves application secrets from Parameter Store and manages the Docker Compose services.

## Security

Security decisions implemented in this project include:

- No inbound security group rules on the EC2 instance.
- Systems Manager for remote instance management.
- GitHub Actions authentication through OIDC.
- IAM permissions scoped to the resources and actions required by each role.
- Application secrets stored as SecureString parameters in Parameter Store.
- Encrypted EBS storage.
- S3 Block Public Access and server-side encryption.
- IMDSv2 required for EC2 instance metadata access.

## Monitoring and Logging

The CloudWatch Agent collects selected instance and bootstrap logs, including system messages and cloud-init output.

Logs are sent to a dedicated CloudWatch log group with a 14-day retention period.

## Repository Structure

```text
n8n-devops/
├── .github/
│   └── workflows/
│       ├── terraform.yml
│       └── deploy.yml
├── docs/
│   └── architecture.md
├── scripts/
│   ├── compose.yaml
│   ├── deploy.sh
│   ├── user_data.sh
│   └── .env.example
└── terraform/
    ├── artifacts.tf
    ├── cloudwatch.tf
    ├── ec2.tf
    ├── ebs.tf
    ├── github_oidc.tf
    ├── iam.tf
    ├── internet_gateway.tf
    ├── network.tf
    ├── outputs.tf
    ├── provider.tf
    ├── route_table.tf
    ├── security_group.tf
    ├── subnet.tf
    ├── variables.tf
    └── versions.tf
```
