DATABASE_URL ?= postgres://agrifarm:agrifarm@localhost:5432/agrifarm?sslmode=disable
TEST_DATABASE_URL ?= postgres://agrifarm:agrifarm@localhost:5432/agrifarm_test?sslmode=disable

.PHONY: run test test-unit lint

run:
	DATABASE_URL=$(DATABASE_URL) JWT_SECRET=dev-only-secret-change-me-0123456789 go run ./cmd/api

test:
	TEST_DATABASE_URL=$(TEST_DATABASE_URL) go test ./... -count=1

test-unit:
	go test ./... -count=1

lint:
	go vet ./...
	test -z "$$(gofmt -l .)"
