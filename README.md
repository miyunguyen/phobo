# Phobo

A small social network backend written in Go, built to learn system design hands-on. The focus is the **home feed**: how to read it correctly, page through it, and measure it under load.

> This project started from a Go system design course. It is a learning project, not a production service.

## Features

- Sign up with a username and receive a bearer token
- Publish posts (1–256 characters)
- Follow and unfollow users
- Read a user's latest posts
- Home feed with cursor-based pagination

## Tech stack

| Area | Choice |
|---|---|
| Language | Go 1.25, standard `net/http` router, `log/slog` |
| Database | PostgreSQL 17, `pgx` |
| Migrations | `golang-migrate`, embedded in the binary |
| Testing | `go test` against a real PostgreSQL |
| Load testing | k6 |
| Local environment | Docker Compose, Make |

## Architecture

```mermaid
flowchart LR
    C["Client"] -->|"HTTP + JSON"| R["net/http router"]
    R --> A["Auth middleware"]
    R --> U["users"]
    A --> U
    A --> P["posts"]
    A --> F["feed"]
    U --> DB[("PostgreSQL")]
    P --> DB
    F --> DB
    K["k6 load test"] -.-> R
```

Some routes are public (sign-up, reading a user's posts) and skip the auth middleware.

### Data model

```mermaid
erDiagram
    users ||--o{ posts : writes
    users ||--o{ follows : "follows as follower"
    users ||--o{ follows : "followed as followee"
    users {
        bigint id PK
        text username UK
        bytea token_hash UK
        timestamptz created_at
    }
    posts {
        bigint id PK
        bigint user_id FK
        text body
        timestamptz created_at
    }
    follows {
        bigint follower_id PK
        bigint followee_id PK
        timestamptz created_at
    }
```

### How the feed works

The feed is built at read time (fan-out on read).

```mermaid
sequenceDiagram
    participant C as Client
    participant API
    participant DB as PostgreSQL
    C->>API: GET /feed?limit=20&cursor=ID
    API->>DB: Find user by token hash
    API->>DB: LATERAL query, latest posts per followee
    DB-->>API: Up to limit + 1 rows, newest first
    API-->>C: posts and next_cursor
```

- A `LATERAL` join takes at most `limit + 1` posts from each followed user through the `(user_id, id desc)` index, then merges them.
- The cursor is the last post ID, so new posts do not shift later pages.
- The extra row only tells the API whether another page exists.

## Getting started

Requirements: Go 1.25+, Docker with Compose, Make.

```bash
git clone https://github.com/miyunguyen/phobo.git
cd phobo
make up     # start PostgreSQL
make run    # build and start the API on :8081 (runs migrations)
```

| Variable | Default | Purpose |
|---|---|---|
| `DATABASE_URL` | set by the Makefile | PostgreSQL connection string (required by the binary) |
| `ADDR` | `:8081` | Listen address |

## API

| Method | Path | Auth | Description |
|---|---|---|---|
| POST | `/users` | No | Sign up. Body: `{"username": "asa"}` (3–20 of `A-Z a-z 0-9 _`) |
| POST | `/posts` | Yes | Create a post. Body: `{"body": "hello"}` |
| GET | `/users/{username}/posts` | No | Latest 20 posts of a user |
| POST | `/users/{username}/follow` | Yes | Follow a user |
| DELETE | `/users/{username}/follow` | Yes | Unfollow a user |
| GET | `/feed?limit=&cursor=` | Yes | Home feed. `limit` defaults to 20, maximum 100 |

```bash
curl -X POST localhost:8081/users -d '{"username":"asa"}'
curl localhost:8081/feed -H "Authorization: Bearer <token>"
```

The token is shown only once; the database stores its SHA-256 hash. More examples are in [`requests/phobo.http`](requests/phobo.http).

## Testing and performance

```bash
make test              # tests with the race detector (needs `make up`)
make seed              # 100,000 users and their posts, deterministic
make load S=feed       # k6 load test (API must be running); set VUS to change load
make explain U=42      # query plan of user 42's feed
```

The load test reports requests per second, p50, p99 and error rate. Seeded users have predictable tokens (`seed-token-<id>`), so seed only local databases.

## Project structure

```text
cmd/api          API entry point and routes
cmd/seed         Test data generator
db               Migrations and EXPLAIN query
internal/feed    Home feed and its tests
internal/posts   Posts
internal/users   Sign-up, auth, follows
internal/platform  HTTP, PostgreSQL and test helpers
load             k6 scripts
```

## Limitations

No login or token rotation, no rate limiting, no post editing or deletion, and tests currently focus on the feed.

## License

[MIT](LICENSE)
