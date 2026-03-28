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

output "project_id" {
  description = "The deployed Google Cloud Project ID"
  value       = module.agent_sandbox_project.project_id
}

output "region" {
  description = "The configured location for the Agent Sandbox cluster"
  value       = var.region
}

output "adk_agent_image" {
  description = "The built registry image path for the ADK agent"
  value       = local.adk_agent_image
}

output "python_runtime_sandbox_image" {
  description = "The built registry image path for the Python sandbox runtime"
  value       = local.python_runtime_sandbox_image
}

output "sandbox_router_image" {
  description = "The built registry image path for the sandbox router"
  value       = local.sandbox_router_image
}

resource "local_file" "tf_outputs_env" {
  filename = "${path.module}/manifests/tf-outputs.env"
  content  = <<EOF
GOOGLE_CLOUD_PROJECT=${module.agent_sandbox_project.project_id}
GOOGLE_CLOUD_LOCATION=${var.region}
ADK_AGENT_IMAGE=${local.adk_agent_image}
PYTHON_SANDBOX_IMAGE=${local.python_runtime_sandbox_image}
SANDBOX_ROUTER_IMAGE=${local.sandbox_router_image}
EOF
}
