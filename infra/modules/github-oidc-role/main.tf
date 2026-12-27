locals {
  # Repositories created after July 2026 get an immutable subject: the numeric
  # owner and repository IDs are part of it. A repository deleted and created
  # again under the same name gets another ID, so it cannot assume this role.
  # Check yours with:
  #   gh api repos/OWNER/REPO/actions/oidc/customization/sub
  subject_prefix = "repo:${var.owner}@${var.owner_id}/${var.repository}@${var.repository_id}"
}

# TRUST: only workflows of this repository, and only for the listed events.
# StringEquals, not StringLike: a wildcard here is how a branch nobody reviewed
# ends up with cloud credentials.
resource "aws_iam_role" "this" {
  name                 = var.name
  max_session_duration = 3600

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = var.oidc_provider_arn }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = [for s in var.allowed_subjects : "${local.subject_prefix}:${s}"]
        }
      }
    }]
  })
}

# PERMISSIONS: inline, so the role and what it can do are read in one place.
resource "aws_iam_role_policy" "this" {
  name   = "permissions"
  role   = aws_iam_role.this.id
  policy = var.policy_json
}
