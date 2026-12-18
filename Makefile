VERSION ?= 0.1.0

.PHONY: test app clean

test:
	go vet ./... && go test -race ./...

# macOS only: dist/WerkbankPro.app, ad-hoc signed unless CODESIGN_IDENTITY is set.
app:
	VERSION=$(VERSION) macos/WerkbankPro/build-app.sh

clean:
	rm -rf dist macos/WerkbankPro/.build
