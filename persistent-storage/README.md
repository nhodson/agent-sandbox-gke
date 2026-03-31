# Shared Configuration Storage Guide

This guide walks through creating a read-only shared configuration volume provisioned from a `VolumeSnapshot` in GKE. This pattern is useful for sharing static configuration or assets across multiple sandbox environments efficiently. Standard regional persistent disks do not support `ReadWriteMany` (RWX) natively without a file server. This snapshot method allows us to create `ReadOnlyMany` (ROX) volumes from a single golden image.

> [!IMPORTANT]
> The YAML manifests in this directory are configured for the `sandbox-ns` namespace. Ensure you are working in this context or adjust the `namespace` field in the manifests.

## Step-by-Step Guide

### 1. Create the RWO PVC and Data Writer Pod

Create a ReadWriteOnce (RWO) PVC and a temporary pod to write the data you want to share. We use RWO (ReadWriteOnce) here because we need a single writer to initialize the data on standard block storage.

```bash
kubectl apply -f shared-config-rwo-pvc.yaml
kubectl apply -f data-writer-pod.yaml
```

Wait for the `data-writer-pod` to be `Ready`:

```bash
kubectl wait --for=condition=ready pod/data-writer-pod -n sandbox-ns
```

### 2. Write Data to the Volume

Write your shared configuration data to the volume. This simulates pre-populating the volume with your shared configuration or assets.

```bash
kubectl exec data-writer-pod -n sandbox-ns -- sh -c 'echo "Shared Data" > /mnt/data/shared.txt'
```

Verify the data was written:

```bash
kubectl exec data-writer-pod -n sandbox-ns -- cat /mnt/data/shared.txt
```

### 3. Take a Volume Snapshot

Delete the data writer pod to ensure data is flushed, then take the snapshot. The `VolumeSnapshotClass` should already be pre-installed by the base environment manifests.

```bash
kubectl delete pod data-writer-pod -n sandbox-ns
kubectl apply -f shared-config-volume-snapshot.yaml
```

Verify that the `VolumeSnapshot` is ready to use:

```bash
kubectl get volumesnapshot shared-config-snapshot
```

### 4. Create the Read-Only Many (ROX) PVC

Create the `ReadOnlyMany` (ROX) PVC that sandboxes will use to read the shared data. This PVC uses the previously created `VolumeSnapshot` as its `dataSource`, allowing K8s to pre-populate the volume. Being `ReadOnlyMany`, multiple sandbox pods can mount it simultaneously.

```bash
kubectl apply -f shared-config-rox-pvc.yaml
```

### 5. Use the PVC in a Sandbox

Apply your sandbox definition which references `shared-config-rox-pvc` to verify it can read the shared data.

```bash
kubectl apply -f busybox-sandbox-user1.yaml
```

Verify the mount inside the sandbox:

```bash
kubectl wait --for=condition=ready sandbox/busybox-sandbox-user1 -n sandbox-ns
kubectl exec -it busybox-sandbox-user1 -n sandbox-ns -- cat /shared-config/shared.txt
```

## Verifying Persistence of Workspaces

While the shared configuration volume is read-only, each sandbox has its own persistent workspace for user data. To verify that data persists in the `/workspaces` volume after a sandbox restart (simulating re-provisioning or crashes), follow these steps:

### 1. Write Data to the Workspace

```bash
kubectl exec -it busybox-sandbox-user1 -n sandbox-ns -- sh -c 'echo "User Data" > /workspaces/user1.txt'
```

Verify the data was written:

```bash
kubectl exec -it busybox-sandbox-user1 -n sandbox-ns -- cat /workspaces/user1.txt
```

### 2. Restart the sandbox

Scale the sandbox down to 0 replicas to simulate a stop, and then back up to 1 to simulate a restart. This verifies that the persistent volume claim retains its data across pod recreation.
```bash
kubectl scale sandbox busybox-sandbox-user1 -n sandbox-ns --replicas=0
```

```bash
kubectl describe sandbox busybox-sandbox-user1 -n sandbox-ns
```

```bash
kubectl scale sandbox busybox-sandbox-user1 -n sandbox-ns --replicas=1
```

### 3. Verify Data Persists

Read the file from the recreated sandbox:

```bash
kubectl exec -it busybox-sandbox-user1 -n sandbox-ns -- cat /workspaces/user1.txt
```