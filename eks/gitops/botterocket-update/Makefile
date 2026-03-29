.PHONY: pull preview apply delete help

export DEPLOY_ENV ?= dev
KUBECTL := kubectl
KUSTOMIZE ?= kustomize
GITOPS_OVERLAYS := kustomize/overlays/$(DEPLOY_ENV)

pull: # Pull helm chart
	helm repo add brupop https://bottlerocket-os.github.io/bottlerocket-update-operator/
	helm repo update
	rm -rf kustomize/base/helm/bottlerocket-*
	helm pull brupop/bottlerocket-shadow \
	    --version 1.0.0 \
		--untar \
		--destination kustomize/base/helm
	helm pull brupop/bottlerocket-update-operator \
	    --version 1.6.0 \
		--untar \
		--destination kustomize/base/helm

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