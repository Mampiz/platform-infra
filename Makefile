# Checks every Terraform directory in the repo. Run `make check` before handing a change over.
TF_DIRS := $(shell find . -name '*.tf' -not -path '*/.terraform/*' -not -path './.tf-check/*' -exec dirname {} \; | sort -u)

# Providers are cached once, so validating each directory does not download them again.
export TF_PLUGIN_CACHE_DIR ?= $(HOME)/.terraform.d/plugin-cache
$(shell mkdir -p $(TF_PLUGIN_CACHE_DIR))

.PHONY: check fmt validate lint scan secrets

check: fmt validate lint scan secrets

fmt:
	terraform fmt -check -recursive

# Each directory is validated with its own TF_DATA_DIR under .tf-check/ (ignored by Git),
# so a backend initialised for real work in that directory cannot interfere with the check.
validate:
	@mkdir -p $(TF_PLUGIN_CACHE_DIR)
	@for d in $(TF_DIRS); do \
		echo "validate $$d"; \
		export TF_DATA_DIR=$(CURDIR)/.tf-check/$$(echo $$d | tr / _); \
		mkdir -p $$TF_DATA_DIR; \
		(cd $$d && terraform init -backend=false -input=false >/dev/null && terraform validate -no-color) || exit 1; \
	done

lint:
	tflint --init >/dev/null
	tflint --recursive

scan:
	trivy config --exit-code 1 --severity HIGH,CRITICAL --quiet .

# Fails if something that looks like a credential is in the repository.
secrets:
	trivy fs --scanners secret --exit-code 1 --quiet --skip-dirs .terraform --skip-dirs .tf-check --skip-dirs .ai --skip-dirs .git .
