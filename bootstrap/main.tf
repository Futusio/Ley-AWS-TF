terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    bucket       = "ley-tf-state-27857"
    key          = "ley-lab/bootstrap.tfstate" # separate state from infra/
    region       = "eu-north-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = "eu-north-1"

  default_tags {
    tags = {
      project    = "ley-lab"
      managed_by = "terraform-bootstrap"
    }
  }
}

locals {
  # GitHub puts immutable owner/repo IDs into the OIDC sub claim (owner@id/repo@id),
  # so a re-created repo with the same name cannot assume these roles
  repo = "Futusio@76515078/Ley-AWS-TF@1477974524"

  subjects = {
    plan  = ["repo:${local.repo}:pull_request"]
    apply = ["repo:${local.repo}:environment:prod"]
  }
}

data "aws_caller_identity" "me" {}


resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "trust" {
  for_each = local.subjects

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
      values   = each.value
    }
  }
}

resource "aws_iam_role" "ci" {
  for_each = local.subjects

  name                 = "ley-tf-ci-${each.key}"
  assume_role_policy   = data.aws_iam_policy_document.trust[each.key].json
  max_session_duration = 3600
}

# plan: read-only. CI runs plan with -lock=false, so no writes to the state bucket
resource "aws_iam_role_policy_attachment" "plan_read" {
  role       = aws_iam_role.ci["plan"].name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# apply: all services except IAM, plus IAM only for this stack's Lambda role
resource "aws_iam_role_policy_attachment" "apply_power" {
  role       = aws_iam_role.ci["apply"].name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

data "aws_iam_policy_document" "apply_iam" {
  statement {
    actions = [
      "iam:GetRole", "iam:CreateRole", "iam:DeleteRole",
      "iam:TagRole", "iam:UntagRole", "iam:UpdateAssumeRolePolicy", "iam:PassRole",
      "iam:GetRolePolicy", "iam:PutRolePolicy", "iam:DeleteRolePolicy",
      "iam:ListRolePolicies", "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole",
    ]
    resources = ["arn:aws:iam::${data.aws_caller_identity.me.account_id}:role/chunk-consumer-tf-*"]
  }
}

resource "aws_iam_role_policy" "apply_iam" {
  name   = "lambda-role-only"
  role   = aws_iam_role.ci["apply"].id
  policy = data.aws_iam_policy_document.apply_iam.json
}

output "plan_role_arn" {
  value = aws_iam_role.ci["plan"].arn
}

output "apply_role_arn" {
  value = aws_iam_role.ci["apply"].arn
}
