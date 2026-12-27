.PHONY: all build restore clean publish release zip update ship add-plugin

# Solution file
SLN = GameOverlay.sln

# Image defined in devcontainer.json
IMAGE = mcr.microsoft.com/dotnet/sdk:10.0

# Base podman command with necessary Arch/Podman flags
PODMAN_RUN = podman run --rm \
	-v "$(CURDIR):/workspace:Z" \
	-v "$(HOME)/.nuget/packages:/tmp/nuget:Z" \
	-e NUGET_PACKAGES=/tmp/nuget \
	-w /workspace \
	--userns=keep-id \
	--security-opt label=disable \
	$(IMAGE)

# Default target
all: build

# Standard dotnet commands routed through the container
build:
	$(PODMAN_RUN) dotnet build $(SLN)

restore:
	$(PODMAN_RUN) dotnet restore $(SLN)

clean:
	$(PODMAN_RUN) dotnet clean $(SLN)
	find . -type d \( -name "bin" -o -name "obj" \) -prune -exec rm -rf {} +

publish:
	$(PODMAN_RUN) dotnet publish $(SLN) -c Release

release:
	$(PODMAN_RUN) dotnet build $(SLN) -c Release

VERSION ?= $(shell date +v%Y.%m.%d.%H%M)

zip:
	@TS=$$(date +%Y%m%d%H%M); \
	echo "$(VERSION)" > GameHelper/bin/Release/net10.0-windows/win-x64/version.txt; \
	echo "Packaging GameHelper version $(VERSION) (GH2_$$TS.zip)..."; \
	cd GameHelper/bin/Release/net10.0-windows/win-x64 && python3 -m zipfile -c "$(CURDIR)/GH2_$$TS.zip" .

update:
	git fetch upstream; \
	git rebase upstream/main;\
	git submodule update --recursive --remote; \
	git submodule foreach git checkout main; \
	git submodule foreach git pull origin main

ship:
	rm -f *.zip && make release && make zip && mv *.zip /home/sam/Works/linux-files-server/storage

add-plugin:
	@if [ -z "$(REPO)" ]; then \
		echo "Error: REPO variable is not set. Usage: make add-plugin REPO=<repo_url>"; \
		exit 1; \
	fi
	@NAME=$$(basename -s .git "$(REPO)"); \
	echo "Adding submodule for $$NAME from $(REPO)..."; \
	git submodule add --force "$(REPO)" "Plugins/$$NAME"; \
	echo "Adding project Plugins/$$NAME/$$NAME.csproj to $(SLN)..."; \
	$(PODMAN_RUN) dotnet sln $(SLN) add "Plugins/$$NAME/$$NAME.csproj" --solution-folder Plugins
