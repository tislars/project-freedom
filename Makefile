IMAGE := project-freedom-dev
KEYS_VOLUME := project-freedom-keys
DOCKER := docker run --rm -u $(shell id -u):$(shell id -g) -v $(CURDIR):/work
RUN := $(DOCKER) $(IMAGE)
DEBUG_KEYSTORE := -v $(KEYS_VOLUME):/keys:ro \
	-e GODOT_ANDROID_KEYSTORE_DEBUG_PATH=/keys/debug.keystore \
	-e GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey \
	-e GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
GODOT := $(RUN) godot --headless --path game

.PHONY: help image import test tour levels web apk

help: ## List targets
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-9s %s\n", $$1, $$2}'

image: ## Build the Docker toolchain image
	docker build -t $(IMAGE) docker

import: image
	@mkdir -p out
	$(GODOT) --import

test: import ## Test the rules, the ways through the missions and the levels
	@$(DOCKER) -e TESTS $(IMAGE) game/tools/test.sh

tour: import ## Play the real game with touches, pictures in out/tour-*.png
	$(DOCKER) -e PARTS $(IMAGE) game/tools/tour.sh

levels: ## Draw the levels that were changed again. ARGS="village --time night" for one, SOLDIERS=1 for the soldiers
	docker build -t $(IMAGE)-draw tools/draw
	$(DOCKER) $(IMAGE)-draw python tools/draw/$(if $(SOLDIERS),draw_soldiers,draw_level).py $(ARGS)

web: import ## Web build in out/web/
	@rm -rf out/web && mkdir -p out/web
	$(GODOT) --export-debug Web ../out/web/index.html
	@test -s out/web/index.html && test -s out/web/index.wasm

apk: import ## Debug APK in out/project-freedom.apk
	@# The key lives in a volume, so the tablet accepts updates.
	@docker run --rm -v $(KEYS_VOLUME):/keys $(IMAGE) sh -c '[ -f /keys/debug.keystore ] || { \
		keytool -genkeypair -keystore /keys/debug.keystore -storepass android -keypass android \
			-alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" \
		&& chmod a+r /keys/debug.keystore; }'
	$(DOCKER) $(DEBUG_KEYSTORE) $(IMAGE) godot --headless --path game --export-debug Android ../out/project-freedom.apk
	$(RUN) sh -c '$$ANDROID_HOME/build-tools/*/apksigner verify out/project-freedom.apk'
