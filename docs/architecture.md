# n8n AWS Architecture

The diagram shows the AWS infrastructure, application components and deployment workflow for this project.

```mermaid
flowchart TB
    subgraph GITHUB["GitHub"]
        REPO["n8n-devops Repository"]
        TF["Terraform Checks Workflow"]
        DEPLOY["Manual Deployment Workflow"]
        REPO --> TF
        REPO --> DEPLOY
    end

    subgraph AWS["AWS — us-east-1"]
        OIDC["GitHub OIDC Provider"]
        IAM_GH["GitHub Actions IAM Role"]
        IAM_EC2["EC2 IAM Role / Instance Profile"]
        S3["Amazon S3<br/>Deployment Artifacts"]
        SSM["AWS Systems Manager<br/>Run Command"]
        PARAM["SSM Parameter Store<br/>SecureString Secrets"]
        CW["Amazon CloudWatch<br/>Log Group"]

        subgraph VPC["n8n VPC — 10.0.0.0/16"]
            IGW["Internet Gateway"]
            RT["Public Route Table"]
            SG["EC2 Security Group<br/>No inbound rules"]

            subgraph SUBNET["Public Subnet — 10.0.1.0/24"]
                subgraph EC2_HOST["Amazon EC2 — Amazon Linux 2023"]

                subgraph DOCKER["Docker Compose"]
                    N8N["n8n<br/>Port 5678 — localhost only"]
                    PG["PostgreSQL 16<br/>Database: n8n"]
                    N8N -->|"Database connection"| PG
                end

                    EBS["Encrypted EBS Volume<br/>/mnt/n8n-data"]
                    AGENT["CloudWatch Agent<br/>SSM Agent"]
                end
            end
        end
    end

    DEPLOY -->|"OIDC authentication"| OIDC
    OIDC --> IAM_GH
    IAM_GH -->|"Upload deployment archive"| S3
    IAM_GH -->|"Send deployment command"| SSM
    SSM -->|"Execute deployment on instance"| EC2_HOST

    S3 -->|"Download deployment archive"| EC2_HOST
    EC2_HOST -->|"Uses instance profile"| IAM_EC2
    IAM_EC2 -->|"Retrieve application secrets"| PARAM
    EC2_HOST -->|"Write persistent application data"| EBS
    EC2_HOST --> AGENT
    AGENT -->|"Publish instance logs"| CW

    RT -->|"Default route: 0.0.0.0/0"| IGW
    RT --- SUBNET
    SG --- EC2_HOST

```

## Architecture Overview

### Infrastructure
Terraform defines the VPC, public subnet, Internet Gateway, route table, EC2 instance, security group, encrypted EBS volume, IAM roles, S3 bucket and CloudWatch log group.

### Application
Docker Compose runs n8n and PostgreSQL on the EC2 instance. PostgreSQL stores workflow-related database information, while the EBS volume provides persistent storage for both services.

### Deployment
GitHub Actions uses OpenID Connect to assume an AWS IAM role. It uploads a deployment archive to S3 and uses Systems Manager Run Command to execute the deployment script on EC2.

### Security and Operations
The EC2 security group has no inbound rules. Systems Manager provides instance management, Parameter Store holds application secrets, and CloudWatch collects instance and bootstrap logs.

Terraform defines the infrastructure, while the GitHub Actions workflows separately validate Terraform configuration and deploy the application.
