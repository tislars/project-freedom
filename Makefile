IMAGE := project-freedom-dev
KEYS_VOLUME := project-freedom-keys
DOCKER := docker run --rm -u $(shell id -u):$(shell id -g) -v $(CURDIR):/work
RUN := $(DOCKER) $(IMAGE)
DEBUG_KEYSTORE := -v $(KEYS_VOLUME):/keys:ro \
	-e GODOT_ANDROID_KEYSTORE_DEBUG_PATH=/keys/debug.keystore \
	-e GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey \
	-e GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
GODOT := $(RUN) godot --headless --path game

.PHONY: help image import test balance campaigns tour sprites maps web apk

help: ## List targets
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-9s %s\n", $$1, $$2}'

image: ## Build the Docker toolchain image
	docker build -t $(IMAGE) docker

import: image
	@mkdir -p out
	$(GODOT) --import

test: import ## Test the rules, the AI and the maps
	@$(DOCKER) -e TESTS $(IMAGE) game/tools/test.sh

balance: import ## Play AI against AI on all maps, in all conditions
	$(DOCKER) -e MAPS -e WEATHER -e GAMES -e FROM -e FORCE $(IMAGE) game/tools/balance.sh

campaigns: import ## Play campaigns of the long front, computer against computer. REAL=1 for real battles
	$(DOCKER) -e REAL -e GAMES -e FROM -e TAG $(IMAGE) game/tools/campaigns.sh

tour: import ## Play the real screen with touches, pictures in out/tour-*.png
	$(DOCKER) -e PARTS $(IMAGE) game/tools/tour.sh

sprites: import ## Render the 3D units again to game/view/miniatures.png
	$(RUN) sh -c 'xvfb-run -a -s "-screen 0 640x480x24" godot --path game --rendering-driver opengl3 --audio-driver Dummy -s tools/sprites.gd -- $(ARGS)'

maps: import ## Paint the pictures of the maps for the menu again, after a change to a map
	$(RUN) sh -c 'xvfb-run -a -s "-screen 0 640x480x24" godot --path game --rendering-driver opengl3 --audio-driver Dummy -s tools/maps.gd'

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
