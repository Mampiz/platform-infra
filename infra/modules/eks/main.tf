# --- Encryption of Kubernetes Secrets ---------------------------------------
# Secrets are stored in etcd, which AWS runs. Envelope encryption with our own
# key means a copy of that data is useless without this key.
resource "aws_kms_key" "secrets" {
  description             = "${var.name} Kubernetes secrets"
  enable_key_rotation     = true
  deletion_window_in_days = 7
}

resource "aws_kms_alias" "secrets" {
  name          = "alias/${var.name}-secrets"
  target_key_id = aws_kms_key.secrets.key_id
}

# --- Cluster role ------------------------------------------------------------
# TRUST: only the EKS service can assume this role.
resource "aws_iam_role" "cluster" {
  name = "${var.name}-cluster"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "eks.amazonaws.com" }
    }]
  })
}

# PERMISSIONS: the managed policy EKS needs to operate the cluster.
resource "aws_iam_role_policy_attachment" "cluster" {
  role       = aws_iam_role.cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

# PERMISSIONS, least privilege: use this one key and nothing else.
resource "aws_iam_role_policy" "cluster_kms" {
  name = "use-secrets-key"
  role = aws_iam_role.cluster.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["kms:Encrypt", "kms:Decrypt", "kms:ListGrants", "kms:DescribeKey"]
      Resource = aws_kms_key.secrets.arn
    }]
  })
}

# --- Control plane logs --------------------------------------------------------
# EKS creates this group by itself if it does not exist, and then nobody deletes
# it. Declaring it first puts a retention on it and makes destroy remove it.
# Trivy AWS-0017 asks for a customer managed key; these logs hold no secrets.
#trivy:ignore:AVD-AWS-0017
resource "aws_cloudwatch_log_group" "cluster" {
  name              = "/aws/eks/${var.name}/cluster"
  retention_in_days = var.log_retention_days
}

# --- Cluster -----------------------------------------------------------------
# The API endpoint has to be reachable from outside for kubectl and CI, so it is
# public but limited to the ranges in public_access_cidrs. Trivy AWS-0040 flags
# any public endpoint; this one is restricted on purpose.
#trivy:ignore:AVD-AWS-0040
resource "aws_eks_cluster" "this" {
  name     = var.name
  role_arn = aws_iam_role.cluster.arn
  version  = var.cluster_version

  # Access entries (API) instead of the old aws-auth ConfigMap.
  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true
  }

  vpc_config {
    subnet_ids              = var.subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.public_access_cidrs
  }

  encryption_config {
    resources = ["secrets"]

    provider {
      key_arn = aws_kms_key.secrets.arn
    }
  }

  enabled_cluster_log_types = ["api", "audit", "authenticator"]

  depends_on = [
    aws_iam_role_policy_attachment.cluster,
    aws_iam_role_policy.cluster_kms,
    aws_cloudwatch_log_group.cluster,
  ]
}

# --- Node role ---------------------------------------------------------------
# TRUST: only EC2 instances can assume this role.
resource "aws_iam_role" "node" {
  name = "${var.name}-node"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

# PERMISSIONS: join the cluster, configure pod networking, pull images from ECR.
resource "aws_iam_role_policy_attachment" "node" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly",
  ])

  role       = aws_iam_role.node.name
  policy_arn = each.value
}

# --- Worker nodes ------------------------------------------------------------
resource "aws_eks_node_group" "this" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.name}-default"
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = var.subnet_ids

  instance_types = var.node_instance_types
  capacity_type  = var.node_capacity_type

  scaling_config {
    min_size     = var.node_min_size
    desired_size = var.node_desired_size
    max_size     = var.node_max_size
  }

  update_config {
    max_unavailable = 1
  }

  # The role must already have its permissions when the nodes start.
  depends_on = [aws_iam_role_policy_attachment.node]
}

# --- OIDC identity provider (IAM roles for service accounts) ------------------
# The cluster signs a token for every pod. Registering the cluster's issuer in
# IAM lets IAM verify those tokens, so a pod can assume a role with no static keys.
resource "aws_iam_openid_connect_provider" "this" {
  url            = aws_eks_cluster.this.identity[0].oidc[0].issuer
  client_id_list = ["sts.amazonaws.com"]

  tags = { Name = "${var.name}-oidc" }
}
