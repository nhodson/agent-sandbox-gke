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

resource "google_compute_network" "network" {
  project                 = module.agent_sandbox_project.project_id
  name                    = "gcp-vpc-network"
  auto_create_subnetworks = false
  routing_mode            = "GLOBAL"

}

locals {
  pods_subnet_range_name = "private-${var.region}-pods"
}

resource "google_compute_subnetwork" "subnetwork" {
  project                  = module.agent_sandbox_project.project_id
  name                     = "private-${var.region}"
  region                   = var.region
  network                  = google_compute_network.network.id
  purpose                  = "PRIVATE"
  private_ip_google_access = true

  ip_cidr_range = "10.50.0.0/24"

  secondary_ip_range {
    range_name    = local.pods_subnet_range_name
    ip_cidr_range = "10.60.0.0/20"
  }
}

resource "google_compute_router" "router" {
  project = module.agent_sandbox_project.project_id
  name    = "${var.region}-router"
  region  = var.region
  network = google_compute_network.network.id
}

resource "google_compute_router_nat" "nat" {
  project                            = module.agent_sandbox_project.project_id
  name                               = "${var.region}-nat"
  router                             = google_compute_router.router.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}

resource "google_compute_subnetwork" "proxy_only" {
  project       = module.agent_sandbox_project.project_id
  name          = "proxy-only-${var.region}"
  region        = var.region
  network       = google_compute_network.network.id
  ip_cidr_range = "10.129.0.0/23"
  purpose       = "REGIONAL_MANAGED_PROXY"
  role          = "ACTIVE"
}

resource "google_compute_firewall" "allow_iap" {
  project     = module.agent_sandbox_project.project_id
  name        = "allow-iap"
  network     = google_compute_network.network.name
  description = "Allows IAP to connect to resources in the network"

  allow {
    protocol = "tcp"
    ports    = ["22", "3389"]
  }

  source_ranges = ["35.235.240.0/20"]
}