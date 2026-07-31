GO       ?= go
GOOS     ?= $(word 1,$(subst /, ,$(word 4, $(shell $(GO) version))))
GOARCH   ?= $(word 2,$(subst /, ,$(word 4, $(shell $(GO) version))))
PLATFORM := $(GOOS)-$(GOARCH)
VERSION  := v0.1.0

export VERSION GOOS GOARCH
# https://github.com/xaionaro/documentation/blob/master/golang/reduce-binary-size.md
# https://www.gnu.org/software/make/manual/html_node/Splitting-Lines.html
ldflags = -ldflags="$\
	-s -w\
	-X 'main.version=$(VERSION)'\
	-X 'main.build=$(shell git rev-parse --short HEAD)'$\
"

# Prevent intermediate targets from being deleted.
# https://www.gnu.org/software/make/manual/html_node/Special-Targets.html#index-secondary-targets
.SECONDARY:

############################################################################
# App
.PHONY: app # Build kv-rest
app: _build/$(PLATFORM)/kv-rest

 _build/%/kv-rest: $(filter-out %_test.go,$(shell find . -name '*.go'))
	GOOS=$(word 1,$(subst -, ,$*)) GOARCH=$(word 2,$(subst -, ,$*)) CGO_ENABLED=0 $(GO) build $(ldflags) -o $@

############################################################################
# Test, Lint, Clean.
.PHONY: test # Run the unit tests
test:
	GOTOOLCHAIN=local $(GO) test ./... -count=1

.PHONY: cover # Run test coverage
cover: $(shell find . -name \*.go)
	GOTOOLCHAIN=local $(GO) test -v -coverprofile=cover.out -covermode=count ./...
	@$(GO) tool cover -html=cover.out

.PHONY: lint # Lint the project
lint: .golangci.yaml openapi.json
	@pre-commit run --show-diff-on-failure --color=always --all-files

lint-openapi: openapi.json
	@vacuum lint -d -r vacuum-ruleset.yaml --no-clip -n info $<

.PHONY: clean # Remove generated files
clean:
	$(GO) clean
	@rm -rf cover.out _build

############################################################################
# Release artifacts.
.PHONY: release # Build a release zip file or .tar.gz & tar.bz2 files.
ifeq ($(GOOS),windows)
release: _build/artifacts/kv-rest-$(VERSION)-windows-$(GOARCH).zip
else
release: _build/artifacts/kv-rest-$(VERSION)-$(PLATFORM).tar.gz
endif

# Build a release zip file for Windows.
_build/artifacts/kv-rest-$(VERSION)-windows-$(GOARCH).zip: README.md LICENSE.md CHANGELOG.md openapi.json _build/windows-$(GOARCH)/kv-rest
	@mkdir -p "_build/artifacts/kv-rest-$(VERSION)-windows-$(GOARCH)"
	cp $^ "_build/artifacts/kv-rest-$(VERSION)-windows-$(GOARCH)"
	cd _build/artifacts && 7z a "kv-rest-$(VERSION)-windows-$(GOARCH).zip" "kv-rest-$(VERSION)-windows-$(GOARCH)"
	rm -R "_build/artifacts/kv-rest-$(VERSION)-windows-$(GOARCH)"

# Build a .tar.gz file for the specified platform.
_build/artifacts/kv-rest-$(VERSION)-$(PLATFORM).tar.gz: README.md LICENSE.md CHANGELOG.md openapi.json _build/$(PLATFORM)/kv-rest
	@mkdir -p "_build/artifacts/kv-rest-$(VERSION)-$(PLATFORM)"
	cp $^ "_build/artifacts/kv-rest-$(VERSION)-$(PLATFORM)"
	cd _build/artifacts && tar zcvf "kv-rest-$(VERSION)-$(PLATFORM).tar.gz" "kv-rest-$(VERSION)-$(PLATFORM)"
	rm -R "_build/artifacts/kv-rest-$(VERSION)-$(PLATFORM)"

run: _build/$(PLATFORM)/kv-rest
	@./_build/$(PLATFORM)/kv-rest --version

show-build: _build/$(PLATFORM)/kv-rest
	@echo ./_build/$(PLATFORM)/kv-rest

.PHONY: version-env # Echo setting an environment variable with the release version.
version-env:
	@echo VERSION=$${VERSION%-*}

############################################################################
# Utilities.
.PHONY: brew-lint-depends # Install linting tools from Homebrew
brew-lint-depends:
	brew install golangci-lint vacuum

.PHONY: debian-lint-depends # Install linting tools on Debian
debian-lint-depends:
	curl -sSfL https://raw.githubusercontent.com/golangci/golangci-lint/master/install.sh | sudo sh -s -- -b /usr/bin v2.11.3

## .git/hooks/pre-commit: Install the pre-commit hook
.git/hooks/pre-commit:
	@printf "#!/bin/sh\nmake lint\n" > $@
	@chmod +x $@

############################################################################
# OCI images.
.PHONY: image # Build the linux/amd64 OCI image.
image: _build/linux-$(GOARCH)/kv-rest
	version=$(VERSION) revision=$(REVISION) docker buildx bake --set *.platform=linux/$(GOARCH) --load
	docker run --rm ghcr.io/theory/kv-rest --version

.PHONY: release-image # Build the linux/amd64 OCI image.
release-image: _build/linux-amd64/kv-rest _build/linux-arm64/kv-rest _build/linux-ppc64le/kv-rest _build/linux-arm/kv-rest _build/linux-s390x/kv-rest
	version=$(VERSION) revision=$(REVISION) docker buildx bake $(if $(filter true,$(PUSH)),--push,)