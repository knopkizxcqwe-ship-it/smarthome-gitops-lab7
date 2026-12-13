terraform {
  required_version = ">= 1.8.0, < 2.0.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.38.0"
    }
  }
}

variable "kubeconfig_path" {
  description = "Path to the kubeconfig containing the lab context."
  type        = string
  default     = "~/.kube/config"
}

provider "kubernetes" {
  config_path    = pathexpand(var.kubeconfig_path)
  config_context = "kind-gitops-lab"
}

locals {
  namespace = "gitops14"
  app       = "readings"
  labels = {
    "org.bstu.course"  = "RSIOT"
    "org.bstu.variant" = "14"
    "org.bstu.slug"    = "230250-v14"
  }
}

resource "kubernetes_namespace_v1" "gitops" {
  metadata {
    name   = local.namespace
    labels = local.labels
  }
}

resource "kubernetes_config_map_v1" "readings" {
  metadata {
    name      = "${local.app}-config"
    namespace = kubernetes_namespace_v1.gitops.metadata[0].name
    labels    = local.labels
  }

  data = {
    APP               = local.app
    NAMESPACE         = local.namespace
    PORT              = "8094"
    REPLICAS          = "2"
    TOOL              = "opentofu"
    ALERT_THRESHOLD_C = "90"
  }
}
