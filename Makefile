DATABASE_URL ?= postgres://phobo:phobo@localhost:5432/phobo?sslmode=disable&connect_timeout=5

export DATABASE_URL

.PHONY: up down run test

# Start the postgres and wait until it is healthy
up:
	docker compose up -d --wait

# stop postgres
down:
	docker compose down

# clear postgres
clear:
	docker compose down -v

# build the API then run
run:
	go build -o bin/api ./cmd/api
	./bin/api

# test
test:
	go test -race ./...
