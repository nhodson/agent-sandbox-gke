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
  python_runtime_sandbox_image = "${google_artifact_registry_repository.containers.location}-docker.pkg.dev/${google_artifact_registry_repository.containers.project}/${google_artifact_registry_repository.containers.name}/python-runtime-sandbox:${var.agent_sandbox_version}"
}

resource "terraform_data" "python_runtime_sandbox_image" {
  triggers_replace = {
    image = local.python_runtime_sandbox_image
  }

  provisioner "local-exec" {
    command = <<EOT
set -e
gcloud auth configure-docker ${google_artifact_registry_repository.containers.location}-docker.pkg.dev --quiet
temp_dir=$(mktemp -d)
git clone --depth 1 --branch ${var.agent_sandbox_version} https://github.com/kubernetes-sigs/agent-sandbox.git $temp_dir/agent-sandbox
cd $temp_dir/agent-sandbox/examples/python-runtime-sandbox
docker build -t ${local.python_runtime_sandbox_image} .
docker push ${local.python_runtime_sandbox_image}
rm -rf $temp_dir
EOT
  }

  depends_on = [google_artifact_registry_repository.containers]
}



