DATABASE_URL ?= postgres://phobo:phobo@localhost:5432/phobo?sslmode=disable&connect_timeout=5

export DATABASE_URL

.PHONY: up down run test seed load explain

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

# fill the database with a graph of 100,000 users and their posts
seed:
	go run ./cmd/seed/main.go --users 100000 --seed 1

# run a k6 load script from load/, in Docker: make load S=feed
load:
	docker compose run --rm -e VUS k6 run /load/${S}.js

explain:
	@docker compose exec -T postgres psql -U phobo -v user=$(U) < db/explain/feed.sql
