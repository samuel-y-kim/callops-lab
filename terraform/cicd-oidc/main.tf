# Toolkit credentials: GitHub Actions gets short-lived AWS credentials through OIDC, so no access keys
# are stored in GitHub. Two roles:
#   plan   - read-only + state read, trusted for pull requests of this repo
#   deploy - may change customer resources, trusted only for jobs running in the dev/staging/prod
#            GitHub environments (which require approval for staging and prod)
# After apply: set repo variables AWS_PLAN_ROLE_ARN and AWS_DEPLOY_ROLE_ARN to the outputs.

terraform {
  required_version = ">= 1.10"
  backend "s3" {
    bucket       = "callops-tfstate-774683226011"
    key          = "cicd-oidc/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = { Project = "callops-toolkit", ManagedBy = "terraform" }
  }
}

variable "github_repo" {
  type    = string
  default = "samuel-y-kim/callops-lab"
}

variable "state_bucket" {
  type    = string
  default = "callops-tfstate-774683226011"
}

data "aws_caller_identity" "this" {}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

locals {
  sub_pr   = "repo:${var.github_repo}:pull_request"
  sub_envs = [for e in ["dev", "staging", "prod"] : "repo:${var.github_repo}:environment:${e}"]
}

data "aws_iam_policy_document" "trust_plan" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.sub_pr]
    }
  }
}

data "aws_iam_policy_document" "trust_deploy" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = local.sub_envs
    }
  }
}

resource "aws_iam_role" "plan" {
  name                 = "callops-gha-plan"
  assume_role_policy   = data.aws_iam_policy_document.trust_plan.json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "plan_readonly" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role" "deploy" {
  name                 = "callops-gha-deploy"
  assume_role_policy   = data.aws_iam_policy_document.trust_deploy.json
  max_session_duration = 3600
}

# Deploy rights limited to what terraform/customer creates; IAM changes only on "<customer>-<env>-*" names.
data "aws_iam_policy_document" "deploy" {
  statement {
    sid       = "CustomerInfra"
    actions   = ["ec2:*", "logs:*", "ssm:SendCommand", "ssm:GetCommandInvocation", "ssm:GetParameter", "ssm:GetParameters"]
    resources = ["*"]
  }
  statement {
    sid       = "KmsForLogs"
    actions   = ["kms:CreateKey", "kms:DescribeKey", "kms:GetKeyPolicy", "kms:GetKeyRotationStatus", "kms:EnableKeyRotation", "kms:PutKeyPolicy", "kms:ScheduleKeyDeletion", "kms:ListResourceTags", "kms:TagResource"]
    resources = ["*"]
  }
  statement {
    sid     = "ScopedIam"
    actions = ["iam:CreateRole", "iam:DeleteRole", "iam:GetRole", "iam:TagRole", "iam:PassRole", "iam:PutRolePolicy", "iam:GetRolePolicy", "iam:DeleteRolePolicy", "iam:AttachRolePolicy", "iam:DetachRolePolicy", "iam:ListRolePolicies", "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole", "iam:CreateInstanceProfile", "iam:DeleteInstanceProfile", "iam:GetInstanceProfile", "iam:AddRoleToInstanceProfile", "iam:RemoveRoleFromInstanceProfile", "iam:TagInstanceProfile"]
    resources = [
      "arn:aws:iam::${data.aws_caller_identity.this.account_id}:role/*-dev-*",
      "arn:aws:iam::${data.aws_caller_identity.this.account_id}:role/*-staging-*",
      "arn:aws:iam::${data.aws_caller_identity.this.account_id}:role/*-prod-*",
      "arn:aws:iam::${data.aws_caller_identity.this.account_id}:instance-profile/*-dev-*",
      "arn:aws:iam::${data.aws_caller_identity.this.account_id}:instance-profile/*-staging-*",
      "arn:aws:iam::${data.aws_caller_identity.this.account_id}:instance-profile/*-prod-*",
    ]
  }
  statement {
    sid       = "State"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["arn:aws:s3:::${var.state_bucket}/customers/*"]
  }
  statement {
    sid       = "StateList"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::${var.state_bucket}"]
  }
}

resource "aws_iam_role_policy" "deploy" {
  #checkov:skip=CKV_AWS_290:R26 ec2/logs write on "*" is needed to create new customer VPCs whose ARNs are not known in advance
  #checkov:skip=CKV_AWS_355:R26 same: resource-level ARNs do not exist before the first apply
  #checkov:skip=CKV_AWS_289:R26 KMS key creation cannot be scoped to a key ARN that does not exist yet
  name   = "customer-deploy"
  role   = aws_iam_role.deploy.id
  policy = data.aws_iam_policy_document.deploy.json
}

output "plan_role_arn" {
  value = aws_iam_role.plan.arn
}

output "deploy_role_arn" {
  value = aws_iam_role.deploy.arn
}
