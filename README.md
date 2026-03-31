# Agent Sandbox GKE

This repository provisions a Google Kubernetes Engine (GKE) cluster equipped with the [Agent Sandbox](https://github.com/kubernetes-sigs/agent-sandbox) and its related infrastructure. The deployment is split into a robust two-step process: Google Cloud infrastructure handled by Terraform, and Kubernetes workloads managed by Kustomize/kubectl.

Check out the [Shared Configuration Storage Guide](persistent-storage/README.md) for instructions on provisioning read-only shared volumes from snapshots.

## Prerequisites

Before deploying the components, ensure you have the following installed:
- [Terraform](https://developer.hashicorp.com/terraform/downloads) (v1.14+)
- [Google Cloud CLI (`gcloud`)](https://cloud.google.com/sdk/docs/install)
- `kubectl` tool (`gcloud components install kubectl`)
- Docker (for building the agent images locally)

You also must be authenticated against Google Cloud:
```bash
gcloud auth login
gcloud auth application-default login
```

## Deployment Instructions

### 1. Configuration
Create a `terraform.tfvars` file in the root of the project to specify your environment variables:

```hcl
org_id                    = "YOUR_ORGANIZATION_ID"
billing_account_id        = "YOUR_BILLING_ACCOUNT_ID"
project_prefix            = "YOUR_PROJECT_PREFIX"
terraform_service_account = "YOUR_TERRAFORM_SERVICE_ACCOUNT_EMAIL"

# Optional overrides:
# region                = "us-central1"
# agent_sandbox_version = "v0.2.1"
```

### 2. Infrastructure Deployment (Terraform)
Initialize and apply the Terraform working directory. This provisions the GCP platform components, builds the core Docker images to Artifact Registry, and natively exports the outputs directly into `manifests/tf-outputs.env` needed for Kubernetes.

```bash
terraform init
terraform plan
terraform apply
```

### 3. Kubernetes Deployment (Kustomize)
Once Terraform successfully executes, your cluster is active and required image dependencies are built. You can now automatically inject those Terraform settings into standard pure Kubernetes manifests via Kustomize:

Export the provisioned Project ID so you can securely reference it:
```bash
export PROJECT_ID=$(terraform output -raw project_id)
```

Get credentials for your newly created cluster:
```bash
gcloud container clusters get-credentials agent-sandbox --region us-central1 --project $PROJECT_ID
```

Apply the manifests mapping via standard Kubernetes tools:
```bash
# First apply the Agent Sandbox CRDs downloaded by Terraform
kubectl apply -f manifests/vendor/crds-manifest.yaml
kubectl apply -f manifests/vendor/crds-extensions.yaml

# Then deploy the mapped payloads
kubectl apply -k manifests/
```

This ensures explicit demarcation between cloud infrastructure bindings and dynamic YAML workload administration logic.

### 4. Testing the Agent

> [!NOTE]
> The internal HTTP Gateway restricts traffic to the provisioned VPC network. To communicate with the ADK agent, you must be on the same network. One option is to create a Google Compute Engine (GCE) VM on the same custom network and SSH into it to run the tests below.

To spin up a secure VM for testing, you can use the service account automatically provisioned by the `project-factory` module (`project-service-account@...`):

```bash
# Provision a Debian test VM inside the private subnet
gcloud compute instances create test-client-vm \
    --project=$PROJECT_ID \
    --zone=us-central1-a \
    --machine-type=e2-standard-2 \
    --network=gcp-vpc-network \
    --subnet=private-us-central1 \
    --service-account=project-service-account@${PROJECT_ID}.iam.gserviceaccount.com \
    --scopes=https://www.googleapis.com/auth/cloud-platform \
    --shielded-secure-boot \
    --no-address

# Get the internal IP of the ADK agent service to use inside the VM
echo "APP_URL=$(kubectl get svc adk-agent -n adk-agent-ns -o jsonpath='{.status.loadBalancer.ingress[0].ip}')"

# Connect securely using IAP
gcloud compute ssh test-client-vm \
    --project=$PROJECT_ID \
    --zone=us-central1-a \
    --tunnel-through-iap
```

Once connected to the VM, you can verify your deployed ADK agent using `curl` commands.

First, export the `APP_URL` using the IP address you echoed before SSHing:
```bash
export APP_URL="<IP_FROM_ABOVE>"
```

List the registered agent applications to verify connectivity:
```bash
curl -X GET $APP_URL/list-apps
```

Create a new session block for the python-sandbox application:
```bash
curl -X POST \
    $APP_URL/apps/python_sandbox_on_adk/users/user_123/sessions/session_abc \
    -H "Content-Type: application/json" \
    -d '{}'
```

Prompt the agent securely (e.g. executing python code) to ensure sandbox bindings are verified:
```bash
curl -X POST $APP_URL/run_sse \
    -H "Content-Type: application/json" \
    -d '{
    "app_name": "python_sandbox_on_adk",
    "user_id": "user_123",
    "session_id": "session_abc",
    "new_message": {
        "role": "user",
        "parts": [{
        "text": "Generate a python script to calculate the sum of the first 50 prime numbers."
        }]
    },
    "streaming": false
    }'
```

### 5. Cleanup
To stop your applications and cleanly tear down all provisioned GCP infrastructure (including the clusters and networks), you can run:
```bash
# Delete the test VM
gcloud compute instances delete test-client-vm \
    --project=$PROJECT_ID \
    --zone=us-central1-a \
    --quiet

# Delete the Kubernetes payloads first to ensure safe detachment
kubectl delete -k manifests/

# Destroy all GCP resources
terraform destroy
```
