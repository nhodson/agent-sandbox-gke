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
  sandbox_router_image = "${google_artifact_registry_repository.containers.location}-docker.pkg.dev/${google_artifact_registry_repository.containers.project}/${google_artifact_registry_repository.containers.name}/sandbox-router:${var.agent_sandbox_version}"
}

resource "terraform_data" "sandbox_router_image" {
  triggers_replace = {
    image = local.sandbox_router_image
  }

  provisioner "local-exec" {
    command = <<EOT
set -e
gcloud auth configure-docker ${google_artifact_registry_repository.containers.location}-docker.pkg.dev --quiet
temp_dir=$(mktemp -d)
git clone --depth 1 --branch ${var.agent_sandbox_version} https://github.com/kubernetes-sigs/agent-sandbox.git $temp_dir/agent-sandbox
cd $temp_dir/agent-sandbox/clients/python/agentic-sandbox-client/sandbox-router
docker build -t ${local.sandbox_router_image} .
docker push ${local.sandbox_router_image}
rm -rf $temp_dir
EOT
  }

  depends_on = [google_artifact_registry_repository.containers]
}

resource "terraform_data" "sandbox_router_deployment" {
  triggers_replace = {
    image        = local.sandbox_router_image
    gateway_hash = filemd5("${path.module}/gateway.yaml")
  }

  depends_on = [
    terraform_data.sandbox_router_image,
    terraform_data.agent_sandbox_crds,
    kubernetes_namespace.sandbox_router_ns
  ]

  provisioner "local-exec" {
    command = <<EOT
set -e
gcloud container clusters get-credentials ${google_container_cluster.agent_sandbox.name} \
  --region ${google_container_cluster.agent_sandbox.location} \
  --project ${google_container_cluster.agent_sandbox.project}

temp_dir=$(mktemp -d)
cd $temp_dir

curl -sL https://raw.githubusercontent.com/kubernetes-sigs/agent-sandbox/${var.agent_sandbox_version}/clients/python/agentic-sandbox-client/sandbox-router/sandbox_router.yaml -o sandbox_router.yaml
cp ${abspath(path.module)}/gateway.yaml .

sed -i "s|IMAGE_PLACEHOLDER|${local.sandbox_router_image}|g" sandbox_router.yaml

kubectl apply -n sandbox-router -f sandbox_router.yaml
kubectl apply -f gateway.yaml

rm -rf $temp_dir
EOT
  }
}

resource "kubernetes_namespace" "sandbox_router_ns" {
  metadata {
    name = "sandbox-router"
  }
}

resource "kubernetes_network_policy_v1" "allow_router_ingress" {
  metadata {
    name      = "allow-router-ingress"
    namespace = "sandbox-ns"
  }

  spec {
    pod_selector {}

    ingress {
      from {
        namespace_selector {
          match_labels = {
            "kubernetes.io/metadata.name" = "sandbox-router"
          }
        }
      }
    }

    policy_types = ["Ingress"]
  }
}
