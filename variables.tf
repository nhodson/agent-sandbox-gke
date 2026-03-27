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

variable "billing_account_id" {
  description = "The ID of the GCP billing account to associate this project with."
  type        = string
}

variable "org_id" {
  description = "The GCP organization ID."
  type        = string
}

variable "project_prefix" {
  description = "Prefix to assign to project ID. Project will be {project_prefix}-wip-{random_string}"
  type        = string
}

variable "terraform_service_account" {
  description = "Service account for Terraform to impersonate for authentication."
  type        = string
}

variable "region" {
  description = "The GCP region to deploy the resources in."
  type        = string
  default     = "us-central1"
}

variable "agent_sandbox_version" {
  description = "The version (GitHub tag) of agent-sandbox to install."
  type        = string
  default     = "v0.2.1"
}