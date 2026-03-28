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

module "agent_sandbox_project" {
  source  = "terraform-google-modules/project-factory/google"
  version = "~> 18.0"

  name              = "${var.project_prefix}-agent-sandbox"
  random_project_id = true
  org_id            = var.org_id
  billing_account   = var.billing_account_id

  activate_apis = [
    "aiplatform.googleapis.com",
    "artifactregistry.googleapis.com",
    "cloudtrace.googleapis.com",
    "container.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "telemetry.googleapis.com",
  ]
}

resource "google_service_account" "gke_node_sa" {
  project      = module.agent_sandbox_project.project_id
  account_id   = "gke-node-sa"
  display_name = "GKE node SA"
}

resource "google_project_iam_member" "gke_node_sa" {
  project = module.agent_sandbox_project.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = "serviceAccount:${google_service_account.gke_node_sa.email}"
}

resource "google_container_cluster" "agent_sandbox" {
  project  = module.agent_sandbox_project.project_id
  name     = "agent-sandbox"
  location = var.region

  enable_autopilot = true

  network         = google_compute_network.network.id
  subnetwork      = google_compute_subnetwork.subnetwork.id
  networking_mode = "VPC_NATIVE"

  ip_allocation_policy {
    cluster_secondary_range_name = local.pods_subnet_range_name
  }

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = true
  }

  cluster_autoscaling {
    auto_provisioning_defaults {
      service_account = google_service_account.gke_node_sa.email
    }
  }

  control_plane_endpoints_config {
    dns_endpoint_config {
      allow_external_traffic = true
    }
    ip_endpoints_config {
      enabled = false
    }
  }

  release_channel {
    channel = "REGULAR"
  }

  maintenance_policy {
    recurring_window {
      start_time = "2026-01-01T02:00:00Z"
      end_time   = "2026-01-01T08:00:00Z"
      recurrence = "FREQ=WEEKLY;BYDAY=SU,MO"
    }
  }

  deletion_protection = false
}

resource "google_artifact_registry_repository" "containers" {
  project       = module.agent_sandbox_project.project_id
  location      = var.region
  repository_id = "containers"
  description   = "Docker repository for agent sandbox"
  format        = "DOCKER"

  depends_on = [module.agent_sandbox_project]
}

resource "google_artifact_registry_repository_iam_member" "gke_node_sa_reader" {
  project    = google_artifact_registry_repository.containers.project
  location   = google_artifact_registry_repository.containers.location
  repository = google_artifact_registry_repository.containers.name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${google_service_account.gke_node_sa.email}"
}