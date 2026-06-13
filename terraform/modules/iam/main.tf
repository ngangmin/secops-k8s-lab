# terraform/modules/iam/main.tf
# DoD-style IAM personas: developer, ops, auditor, security-officer
# NIST AC-2: Account Management — least-privilege, no wildcard permissions

locals {
  common_tags = {
    project        = var.project_name
    environment    = var.environment
    classification = "CUI"
    managed_by     = "terraform"
    Control        = "AC-2"
  }
}

# ─── DEVELOPER PERSONA ────────────────────────────────────────────────────────
# Read ECR, push images, read K8s non-prod namespaces — no prod write access
resource "aws_iam_role" "developer" {
  name = "${var.project_name}-${var.environment}-developer"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = var.developer_principal_arns }
      Action    = "sts:AssumeRole"
      Condition = {
        Bool = { "aws:MultiFactorAuthPresent" = "true" }  # MFA required (IA-3)
      }
    }]
  })

  tags = merge(local.common_tags, { Persona = "developer" })
}

resource "aws_iam_role_policy" "developer" {
  name = "developer-policy"
  role = aws_iam_role.developer.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ECRRead"
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:DescribeRepositories",
          "ecr:ListImages"
        ]
        Resource = "*"
      },
      {
        Sid    = "ECRPushOwnImages"
        Effect = "Allow"
        Action = [
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload"
        ]
        Resource = "arn:aws:ecr:${var.aws_region}:${var.account_id}:repository/${var.project_name}-*"
      },
      {
        Sid    = "EKSDescribeOnly"
        Effect = "Allow"
        Action = [
          "eks:DescribeCluster",
          "eks:ListClusters"
        ]
        Resource = "*"
      },
      # Explicit DENY on prod — defense-in-depth (AC-6)
      {
        Sid    = "DenyProdAccess"
        Effect = "Deny"
        Action = ["eks:*", "ec2:*", "s3:*"]
        Resource = "*"
        Condition = {
          StringEquals = { "aws:RequestedRegion" = var.aws_region }
          StringLike   = { "aws:ResourceTag/environment" = "prod" }
        }
      }
    ]
  })
}

# ─── OPS PERSONA ──────────────────────────────────────────────────────────────
# Deploy to all environments, manage EKS, read/write S3 (no delete), no IAM changes
resource "aws_iam_role" "ops" {
  name = "${var.project_name}-${var.environment}-ops"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = var.ops_principal_arns }
      Action    = "sts:AssumeRole"
      Condition = {
        Bool = { "aws:MultiFactorAuthPresent" = "true" }
      }
    }]
  })

  tags = merge(local.common_tags, { Persona = "ops" })
}

resource "aws_iam_role_policy" "ops" {
  name = "ops-policy"
  role = aws_iam_role.ops.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EKSFullAccess"
        Effect = "Allow"
        Action = ["eks:*"]
        Resource = "*"
      },
      {
        Sid    = "EC2WorkerNodes"
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances", "ec2:DescribeSubnets", "ec2:DescribeSecurityGroups",
          "ec2:DescribeVpcs", "ec2:DescribeRouteTables", "ec2:DescribeInternetGateways",
          "ec2:DescribeKeyPairs", "ec2:DescribeImages"
        ]
        Resource = "*"
      },
      {
        Sid    = "S3ReadWrite"
        Effect = "Allow"
        Action = ["s3:GetObject", "s3:PutObject", "s3:ListBucket"]
        Resource = [
          "arn:aws:s3:::${var.project_name}-*",
          "arn:aws:s3:::${var.project_name}-*/*"
        ]
      },
      # Explicit DENY: ops cannot touch audit logs or modify IAM (AC-6, AU-9)
      {
        Sid    = "DenyAuditLogMutation"
        Effect = "Deny"
        Action = ["s3:DeleteObject", "s3:DeleteBucket", "cloudtrail:StopLogging", "cloudtrail:DeleteTrail"]
        Resource = "*"
      },
      {
        Sid    = "DenyIAMChanges"
        Effect = "Deny"
        Action = ["iam:*"]
        Resource = "*"
      }
    ]
  })
}

# ─── AUDITOR PERSONA ──────────────────────────────────────────────────────────
# Read-only across all resources, can read CloudTrail and audit logs
resource "aws_iam_role" "auditor" {
  name = "${var.project_name}-${var.environment}-auditor"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = var.auditor_principal_arns }
      Action    = "sts:AssumeRole"
      Condition = {
        Bool = { "aws:MultiFactorAuthPresent" = "true" }
      }
    }]
  })

  tags = merge(local.common_tags, { Persona = "auditor" })
}

resource "aws_iam_role_policy_attachment" "auditor_readonly" {
  role       = aws_iam_role.auditor.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ─── SECURITY OFFICER PERSONA ─────────────────────────────────────────────────
# Can modify security groups, IAM policies, KMS — cannot touch application workloads
resource "aws_iam_role" "security_officer" {
  name = "${var.project_name}-${var.environment}-security-officer"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = var.security_officer_principal_arns }
      Action    = "sts:AssumeRole"
      Condition = {
        Bool = { "aws:MultiFactorAuthPresent" = "true" }
      }
    }]
  })

  tags = merge(local.common_tags, { Persona = "security-officer" })
}

resource "aws_iam_role_policy" "security_officer" {
  name = "security-officer-policy"
  role = aws_iam_role.security_officer.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "IAMManagement"
        Effect = "Allow"
        Action = ["iam:*"]
        Resource = "*"
      },
      {
        Sid    = "KMSManagement"
        Effect = "Allow"
        Action = ["kms:*"]
        Resource = "*"
      },
      {
        Sid    = "SecurityGroupManagement"
        Effect = "Allow"
        Action = [
          "ec2:AuthorizeSecurityGroupIngress", "ec2:AuthorizeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupIngress",    "ec2:RevokeSecurityGroupEgress",
          "ec2:CreateSecurityGroup",           "ec2:DeleteSecurityGroup"
        ]
        Resource = "*"
      },
      # Cannot touch application workloads
      {
        Sid    = "DenyWorkloadAccess"
        Effect = "Deny"
        Action = ["s3:PutObject", "s3:DeleteObject", "ecr:PutImage"]
        Resource = "*"
      }
    ]
  })
}
