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


resource "google_project_iam_member" "adk_agent_wi_aiplatform_user" {
  project = module.agent_sandbox_project.project_id
  role    = "roles/aiplatform.user"
  member  = "serviceAccount:${module.agent_sandbox_project.project_id}.svc.id.goog[adk-agent-ns/adk-agent-sa]"

  depends_on = [ google_container_cluster.agent_sandbox ]
}

resource "terraform_data" "adk_agent_image" {
  triggers_replace = {
    image = local.adk_agent_image
  }

  provisioner "local-exec" {
    command = <<EOT
set -e
gcloud auth configure-docker ${google_artifact_registry_repository.containers.location}-docker.pkg.dev --quiet
cd ${path.module}/adk-agent
docker build -t ${local.adk_agent_image} .
docker push ${local.adk_agent_image}
EOT
  }

  depends_on = [google_artifact_registry_repository.containers]
}


