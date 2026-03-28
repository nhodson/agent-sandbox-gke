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

resource "terraform_data" "sandbox_router_manifest" {
  triggers_replace = {
    version = var.agent_sandbox_version
  }

  depends_on = [
    terraform_data.sandbox_router_image
  ]

  provisioner "local-exec" {
    command = <<EOT
mkdir -p ${abspath(path.module)}/manifests/vendor
curl -sL https://raw.githubusercontent.com/kubernetes-sigs/agent-sandbox/${var.agent_sandbox_version}/clients/python/agentic-sandbox-client/sandbox-router/sandbox_router.yaml -o ${abspath(path.module)}/manifests/vendor/sandbox-router-app.yaml
sed -i "s|IMAGE_PLACEHOLDER|SANDBOX_ROUTER_IMAGE_PLACEHOLDER|g" ${abspath(path.module)}/manifests/vendor/sandbox-router-app.yaml
EOT
  }
}

