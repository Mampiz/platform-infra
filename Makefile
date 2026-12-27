# Run `make -j check` before handing a change over.
TF_DIRS := $(shell find infra -name '*.tf' -not -path '*/.terraform/*' -exec dirname {} \; | sort -u)
TEST_DIRS := $(shell find infra -name '*.tftest.hcl' -not -path '*/.terraform/*' -exec dirname {} \; | xargs -n1 dirname | sort -u)

# Providers are cached once, so validating each directory does not download them again.
export TF_PLUGIN_CACHE_DIR ?= $(HOME)/.terraform.d/plugin-cache
$(shell mkdir -p $(TF_PLUGIN_CACHE_DIR))

# Print each target's output in one block when targets run in parallel.
MAKEFLAGS += --output-sync=target

.PHONY: check fmt validate test lint scan secrets manifests

check: fmt validate test lint scan secrets manifests

fmt:
	terraform fmt -check -recursive

# Each directory gets its own TF_DATA_DIR under .tf-check/ (ignored by Git), so a
# backend initialised for real work there cannot interfere with the check. The
# plugin cache is not safe for concurrent downloads, so init takes a lock.
VALIDATE := $(addprefix validate/,$(TF_DIRS))
.PHONY: $(VALIDATE)
validate: $(VALIDATE)
$(VALIDATE): validate/%:
	@echo "validate $*"
	@mkdir -p .tf-check/$(subst /,_,$*)
	@cd $* && export TF_DATA_DIR=$(CURDIR)/.tf-check/$(subst /,_,$*) \
		&& flock $(TF_PLUGIN_CACHE_DIR)/.lock terraform init -backend=false -input=false >/dev/null \
		&& terraform validate -no-color

# Module tests with mocked providers: no account, no emulator, no cost.
TEST := $(addprefix test/,$(TEST_DIRS))
.PHONY: $(TEST)
test: $(TEST)
$(TEST): test/%: validate/%
	@echo "test $*"
	@cd $* && TF_DATA_DIR=$(CURDIR)/.tf-check/$(subst /,_,$*) terraform test -no-color

lint:
	tflint --init >/dev/null
	tflint --recursive

scan:
	trivy config --exit-code 1 --severity HIGH,CRITICAL --quiet infra

# Fails if something that looks like a credential is in the repository.
secrets:
	trivy fs --scanners secret --exit-code 1 --quiet --skip-dirs '**/.terraform' --skip-dirs .tf-check --skip-dirs .ai --skip-dirs .git .

# Renders the GitOps side and validates it against the schemas.
manifests:
	scripts/check-manifests.sh

# --- Real AWS ------------------------------------------------------------------
# A person runs these. They need an AWS session and they cost money: see
# docs/RUNBOOK.md.
.PHONY: bootstrap up verify scale drift down leftovers grafana-password
bootstrap up verify scale drift down leftovers:
	scripts/aws.sh $@

KUBE_CONTEXT ?= platform-dev
grafana-password:
	@kubectl --context $(KUBE_CONTEXT) -n monitoring get secret grafana-admin -o jsonpath='{.data.password}' | base64 -d; echo
