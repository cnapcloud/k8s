.PHONY: preview apply delete help

export DEPLOY_ENV ?= dev
KUBECTL := kubectl
KUSTOMIZE ?= kustomize
GITOPS_OVERLAYS := kustomize/overlays/$(DEPLOY_ENV)

namespace:  ## Create Kubernetes namespace 'eks-infra'
	kubectl create namespace eks-infra || true

pull: # Pull helm chart
	rm -rf kustomize/base/helm/karpenter*
	aws ecr-public get-login-password \
	--region us-east-1 \
	| helm registry login public.ecr.aws \
	--username AWS \
	--password-stdin
	helm pull oci://public.ecr.aws/karpenter/karpenter \
	    --version 1.6.0 \
		--untar \
		--destination kustomize/base/helm

    # Patch servicemonitor to remove api version check
	find "kustomize/base/helm/karpenter/templates" -type f -path "*/servicemonitor.yaml" | while read file; do \
		sed -i.bak 's/(\.Capabilities.APIVersions.Has "monitoring.coreos.com\/v1")//g' "$$file"; \
	done

delete: ## Delete workload
	-$(KUSTOMIZE) build --enable-alpha-plugins $(GITOPS_OVERLAYS) | $(KUBECTL) delete -f -

apply: ## Deploy workload
	$(KUSTOMIZE) build --enable-alpha-plugins $(GITOPS_OVERLAYS) | $(KUBECTL) apply -f -

preview: ## Preview generated manifests
	$(KUSTOMIZE) build --enable-alpha-plugins $(GITOPS_OVERLAYS)

help: ## Show available targets and descriptions
	@echo "Usage: make <target>"
	@echo ""
	@echo "Targets:"
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| sort \
		| awk -F ':.*?## ' '{printf "  %-20s %s\n", $$1, $$2}'