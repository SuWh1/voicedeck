.PHONY: test app install e2e icon

test:
	swift test

app:
	./scripts/build-app.sh

install:
	./scripts/install.sh

e2e:
	CONFIG=debug ./scripts/build-app.sh
	swift scripts/e2e.swift

icon:
	swift scripts/make-icon.swift Resources
