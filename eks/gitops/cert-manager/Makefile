• PHONY: help

export DEPLOY_ENV ?= dev
KUBECTL := kubectl
KUSTOMIZE ?= kustomize
GITOPS_OVERLAYS := kustomize/overlays/$(DEPLOY_ENV)

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}'
	@echo
	@echo 'DEPLOY_ENV: $(DEPLOY_ENV)'

# Variables
KEY_PATH = kustomize/base/resources/cert/ca.key
CRT_PATH = kustomize/base/resources/cert/ca.crt
DAYS = 3650
RSA_BITS = 2048
SUBJECT = "/C=KR/ST=Seoul/L=Seoul/O=CB/OU=CD/CN=RootCA"

root_ca: ## Create self-signed certificate
	mkdir -p kustomize/base/resources/cert
	openssl genpkey -algorithm RSA -out $(KEY_PATH) -pkeyopt rsa_keygen_bits:$(RSA_BITS) 
	openssl req -x509 -new -nodes -key $(KEY_PATH) -sha256 -days $(DAYS) -out $(CRT_PATH) -subj $(SUBJECT)

pull: # pull helm chart
	rm -rf kustomize/base/helm/cert-manager
	helm repo add jetstack https://charts.jetstack.io --force-update
	helm repo update
	helm pull jetstack/cert-manager \
	    --version v1.16.2 \
		--untar \
		--destination kustomize/base/helm

delete:
	helm delete cert-manager --namespace security || /bin/true

apply: ## Apply cert-manager via helm
	helm upgrade --install cert-manager kustomize/base/helm/cert-manager \
		--namespace security \
		--create-namespace \
		--version v1.16.2 \
		--set installCRDs=true \
		-f kustomize/base/helm/values.yaml

preview: ## Preview cert-manager manifests via helm template
	helm template cert-manager kustomize/base/helm/cert-manager \
		--namespace security \
		--set installCRDs=true \
		-f kustomize/base/helm/values.yaml
