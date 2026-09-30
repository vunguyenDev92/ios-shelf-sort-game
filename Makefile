PROJECT := BaseApp.xcodeproj
DEVELOPMENT_SCHEME := BaseApp-Development
DERIVED_DATA := build/DerivedData

.PHONY: bootstrap generate resolve build test build-device ci clean

bootstrap:
	@./Scripts/bootstrap.sh

generate:
	@./Scripts/generate.sh

resolve: generate
	xcodebuild -resolvePackageDependencies -project $(PROJECT) -scheme $(DEVELOPMENT_SCHEME)

build: generate
	xcodebuild -project $(PROJECT) -scheme $(DEVELOPMENT_SCHEME) -destination 'generic/platform=iOS Simulator' -derivedDataPath $(DERIVED_DATA) CODE_SIGNING_ALLOWED=NO build

test: generate
	@simulator_id="$$(./Scripts/select-simulator.sh)"; \
	xcodebuild -project $(PROJECT) -scheme $(DEVELOPMENT_SCHEME) -destination "platform=iOS Simulator,id=$${simulator_id}" -derivedDataPath $(DERIVED_DATA) test

build-device: generate
	xcodebuild -project $(PROJECT) -scheme $(DEVELOPMENT_SCHEME) -destination 'generic/platform=iOS' -derivedDataPath $(DERIVED_DATA) CODE_SIGNING_ALLOWED=NO build

ci:
	@./Scripts/ci.sh

clean:
	rm -rf build
