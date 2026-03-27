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

resource "terraform_data" "agent_sandbox_crds" {
  triggers_replace = {
    version = var.agent_sandbox_version
    cluster = google_container_cluster.agent_sandbox.id
  }

  provisioner "local-exec" {
    command = <<EOT
gcloud container clusters get-credentials ${google_container_cluster.agent_sandbox.name} \
  --region ${google_container_cluster.agent_sandbox.location} \
  --project ${google_container_cluster.agent_sandbox.project}

kubectl apply -f https://github.com/kubernetes-sigs/agent-sandbox/releases/download/${var.agent_sandbox_version}/manifest.yaml
kubectl apply -f https://github.com/kubernetes-sigs/agent-sandbox/releases/download/${var.agent_sandbox_version}/extensions.yaml
EOT
  }
}
