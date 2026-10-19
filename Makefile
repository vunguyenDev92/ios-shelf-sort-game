REPOSITORY_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
PROJECT := $(REPOSITORY_ROOT)/ShelfSort.xcodeproj
DEVELOPMENT_SCHEME := ShelfSort-Development
ARTIFACT_ROOT ?= $(REPOSITORY_ROOT)/build
DERIVED_DATA ?= $(ARTIFACT_ROOT)/DerivedData
SOURCE_PACKAGES ?= $(ARTIFACT_ROOT)/SourcePackages
PACKAGE_CACHE ?= $(ARTIFACT_ROOT)/PackageCache
XCODEBUILD_CACHE_FLAGS = -derivedDataPath "$(DERIVED_DATA)" -clonedSourcePackagesDirPath "$(SOURCE_PACKAGES)" -packageCachePath "$(PACKAGE_CACHE)"

.PHONY: bootstrap generate resolve build test build-device ci clean

bootstrap:
	@./Scripts/bootstrap.sh

generate:
	@./Scripts/generate.sh

resolve: generate
	xcodebuild -resolvePackageDependencies -project "$(PROJECT)" -scheme "$(DEVELOPMENT_SCHEME)" $(XCODEBUILD_CACHE_FLAGS)

build: resolve
	xcodebuild -project "$(PROJECT)" -scheme "$(DEVELOPMENT_SCHEME)" -destination 'generic/platform=iOS Simulator' $(XCODEBUILD_CACHE_FLAGS) -skipPackageUpdates CODE_SIGNING_ALLOWED=NO build

test: resolve
	@simulator_id="$$("$(REPOSITORY_ROOT)/Scripts/select-simulator.sh")"; \
	xcodebuild -project "$(PROJECT)" -scheme "$(DEVELOPMENT_SCHEME)" -destination "platform=iOS Simulator,id=$${simulator_id}" $(XCODEBUILD_CACHE_FLAGS) -skipPackageUpdates test

build-device: resolve
	xcodebuild -project "$(PROJECT)" -scheme "$(DEVELOPMENT_SCHEME)" -destination 'generic/platform=iOS' $(XCODEBUILD_CACHE_FLAGS) -skipPackageUpdates CODE_SIGNING_ALLOWED=NO build

ci:
	@ARTIFACT_ROOT="$(ARTIFACT_ROOT)" \
	DERIVED_DATA_PATH="$(DERIVED_DATA)" \
	SOURCE_PACKAGES_PATH="$(SOURCE_PACKAGES)" \
	PACKAGE_CACHE_PATH="$(PACKAGE_CACHE)" \
	"$(REPOSITORY_ROOT)/Scripts/ci.sh"

clean:
	rm -rf "$(ARTIFACT_ROOT)"
