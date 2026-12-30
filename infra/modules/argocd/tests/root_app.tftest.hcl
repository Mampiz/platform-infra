mock_provider "helm" {}

variables {
  environment     = "eks"
  revision        = "abc123"
  platform_values = { externalSecrets = { roleArn = "arn:aws:iam::123456789012:role/x" } }
}

run "root_application_follows_the_requested_revision" {
  command = plan

  assert {
    condition     = yamldecode(helm_release.root.values[0]).applications.platform.source.targetRevision == "abc123"
    error_message = "The root Application must follow var.revision."
  }

  assert {
    condition     = yamldecode(helm_release.root.values[0]).applications.platform.source.helm.valueFiles == ["values.yaml", "values-eks.yaml"]
    error_message = "The environment must select its values file."
  }

  assert {
    condition     = yamldecode(helm_release.root.values[0]).applications.platform.source.helm.valuesObject.externalSecrets.roleArn == "arn:aws:iam::123456789012:role/x"
    error_message = "Values from Terraform must reach the platform chart."
  }

  assert {
    condition     = yamldecode(helm_release.root.values[0]).applications.platform.syncPolicy.automated.selfHeal
    error_message = "Self-heal is what makes Git the only way to change the cluster."
  }
}

run "an_environment_can_override_the_chart" {
  command = plan

  variables {
    chart_values = { redis = { image = { repository = "example.com/redis" } } }
  }

  assert {
    condition     = yamldecode(helm_release.argocd.values[1]).redis.image.repository == "example.com/redis"
    error_message = "Values of one environment must come after the shared ones."
  }
}

run "refuses_an_unknown_environment" {
  command = plan

  variables {
    environment = "production"
  }

  expect_failures = [var.environment]
}
