# OPA Gatekeeper admission policies
# Author: Vignesh V

package k8s.admission

# Support both Kubernetes admission review and standalone manifest inputs.
containers[c] {
  c := pod_containers[_]
}

containers[c] {
  c := deployment_containers[_]
}

pod_containers[container] {
  pod := input.request.object
  input.request.kind.kind == "Pod"
  container := pod.spec.containers[_]
}

pod_containers[container] {
  pod := input
  input.kind == "Pod"
  container := pod.spec.containers[_]
}

deployment_containers[container] {
  deploy := input.request.object
  input.request.kind.kind == "Deployment"
  container := deploy.spec.template.spec.containers[_]
}

deployment_containers[container] {
  deploy := input
  input.kind == "Deployment"
  container := deploy.spec.template.spec.containers[_]
}

# Deny privileged containers
deny[msg] {
  container := containers[_]
  container.securityContext.privileged == true
  msg := sprintf("Privileged container not allowed: %v", [container.name])
}

# Deny containers without resource limits
deny[msg] {
  container := containers[_]
  not container.resources.limits.cpu
  msg := sprintf("Container %v missing CPU limit", [container.name])
}

deny[msg] {
  container := containers[_]
  not container.resources.limits.memory
  msg := sprintf("Container %v missing memory limit", [container.name])
}

# Deny images from unverified registries
allowed_registries := {
  "123456789.dkr.ecr.ap-south-1.amazonaws.com",
  "gcr.io/your-project"
}

deny[msg] {
  container := containers[_]
  image := container.image
  not any_allowed_registry(image)
  msg := sprintf("Image %v is from an unverified registry", [image])
}

any_allowed_registry(image) {
  registry := allowed_registries[_]
  startswith(image, registry)
}

# Deny containers running as root
deny[msg] {
  container := containers[_]
  container.securityContext.runAsUser == 0
  msg := sprintf("Container %v must not run as root (UID 0)", [container.name])
}
