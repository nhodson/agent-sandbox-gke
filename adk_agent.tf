# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

locals {
  adk_agent_image = "${google_artifact_registry_repository.containers.location}-docker.pkg.dev/${google_artifact_registry_repository.containers.project}/${google_artifact_registry_repository.containers.name}/adk-agent:latest"
}

resource "kubernetes_service_account_v1" "adk_agent_sa" {
  metadata {
    name      = "adk-agent-sa"
    namespace = "default"
  }
}

resource "google_project_iam_member" "adk_agent_wi_aiplatform_user" {
  project = module.agent_sandbox_project.project_id
  role    = "roles/aiplatform.user"
  member  = "serviceAccount:${module.agent_sandbox_project.project_id}.svc.id.goog[default/adk-agent-sa]"
}

resource "terraform_data" "adk_agent_image" {
  triggers_replace = {
    image = local.adk_agent_image
  }

  provisioner "local-exec" {
    command = <<EOT
set -e
gcloud auth configure-docker ${google_artifact_registry_repository.containers.location}-docker.pkg.dev --quiet
cd ${path.module}/examples/adk-agent
docker build -t ${local.adk_agent_image} .
docker push ${local.adk_agent_image}
EOT
  }

  depends_on = [google_artifact_registry_repository.containers]
}

resource "kubernetes_deployment_v1" "adk_agent" {
  metadata {
    name      = "adk-agent"
    namespace = "default"
  }
  spec {
    replicas = 1
    selector {
      match_labels = {
        app = "adk-agent"
      }
    }
    template {
      metadata {
        labels = {
          app = "adk-agent"
        }
      }
      spec {
        service_account_name = kubernetes_service_account_v1.adk_agent_sa.metadata[0].name
        container {
          name              = "adk-agent"
          image             = local.adk_agent_image
          image_pull_policy = "Always"

          resources {
            limits = {
              "cpu"               = "500m"
              "memory"            = "128Mi"
              "ephemeral-storage" = "128Mi"
            }
            requests = {
              "cpu"               = "500m"
              "memory"            = "128Mi"
              "ephemeral-storage" = "128Mi"
            }
          }

          port {
            container_port = 8080
          }

          env {
            name  = "PORT"
            value = "8080"
          }
          env {
            name  = "GOOGLE_CLOUD_PROJECT"
            value = module.agent_sandbox_project.project_id
          }
          env {
            name  = "GOOGLE_CLOUD_LOCATION"
            value = var.region
          }
          env {
            name  = "GOOGLE_GENAI_USE_VERTEXAI"
            value = "true"
          }
        }
      }
    }
  }

  depends_on = [
    terraform_data.adk_agent_image
  ]
}

resource "kubernetes_service_v1" "adk_agent" {
  metadata {
    name      = "adk-agent"
    namespace = "default"
    annotations = {
      "networking.gke.io/load-balancer-type" = "Internal"
    }
  }
  spec {
    type = "LoadBalancer"
    port {
      port        = 80
      target_port = 8080
    }
    selector = {
      app = "adk-agent"
    }
  }

  depends_on = [
    kubernetes_deployment_v1.adk_agent
  ]
}

#TODO - Validate what permissions are actually required by the client
resource "kubernetes_role_v1" "adk_agent_sandboxclaims" {
  metadata {
    name      = "adk-agent-sandboxclaims"
    namespace = kubernetes_namespace.sandbox_ns.metadata[0].name
  }

  rule {
    api_groups = ["extensions.agents.x-k8s.io"]
    resources  = ["sandboxclaims"]
    verbs      = ["watch", "create","delete"]
  }

  rule {
    api_groups = ["agents.x-k8s.io"]
    resources  = ["sandboxes"]
    verbs      = ["watch"]
  }
}

resource "kubernetes_role_binding_v1" "adk_agent_sandboxclaims" {
  metadata {
    name      = "adk-agent-sandboxclaims-binding"
    namespace = kubernetes_namespace.sandbox_ns.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role_v1.adk_agent_sandboxclaims.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account_v1.adk_agent_sa.metadata[0].name
    namespace = kubernetes_service_account_v1.adk_agent_sa.metadata[0].namespace
  }
}
