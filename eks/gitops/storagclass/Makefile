.PHONY: preview apply delete help

KUBECTL := kubectl

delete: ## Delete workload
	$(KUBECTL) delete -f .

apply: ## Deploy workload
	$(KUBECTL) apply -f .

preview: ## Preview manifests
	cat ./storageclass.yaml

help: ## Show available targets and descriptions
	@echo "Usage: make <target>"
	@echo ""
	@echo "Targets:"
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| sort \
		| awk -F ':.*?## ' '{printf "  %-20s %s\n", $$1, $$2}'