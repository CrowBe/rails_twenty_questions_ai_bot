# Twenty Questions

A Rails app that plays 20 Questions. Each browser session keeps its own game.

## Requirements

- Ruby 4.0.10
- SQLite

## Setup

```bash
bin/setup
ADMIN_PASSWORD=choose-a-password bin/rails db:seed
bin/rails server
```

The UI uses Tailwind CSS 4 and vendored daisyUI 5. The standalone Tailwind CLI builds those assets, so Node.js is not required.

Copy `.env.example` to `.env` for local values. The example file lists names only.

## Environment variables

| Name | Purpose |
| --- | --- |
| `RAILS_MASTER_KEY` or `SECRET_KEY_BASE` | Decrypt credentials, or supply the Rails secret directly. Set one of these in production. |
| `ADMIN_PASSWORD` | Password for the seeded login user `Ben & Niki`. |
| `OPENROUTER_API_KEY` | OpenRouter API key used for chat completions. |
| `OPENROUTER_MODEL` | OpenRouter model id. Must end in `:free`. Defaults to `google/gemma-4-26b-a4b-it:free`. |
| `DATABASE_PATH` | SQLite file path. Defaults to `storage/production.sqlite3`. On Railway, point this at the mounted volume. |
| `PORT` | HTTP port. Puma binds to this value. Railway sets it automatically. |

## Tests

```bash
bin/rails test
bundle exec brakeman --no-pager
bundle exec bundler-audit check --update
```

## Railway

The repo builds from the `Dockerfile`. `railway.json` selects that Dockerfile, starts the app with `./bin/rails server`, and health-checks `/up`. The container entrypoint starts as root only long enough to make `/rails/storage` and cache directories writable by the `rails` user, then drops privileges, runs `bin/rails db:prepare`, and starts the server. Puma listens on `$PORT`. Leave `RAILWAY_RUN_UID` unset; the entrypoint already drops to `rails`.

Connect the Railway service to this GitHub repository and branch `main`. Pushes to `main` then deploy automatically. The GitHub branch is a Railway service source setting; it is not selected by `railway.json`.

1. Create a Railway service from this repository and set the source branch to `main`.
2. Attach a volume. Mount it at `/rails/storage`, or mount it elsewhere and set `DATABASE_PATH` to a file on that volume, for example `/data/production.sqlite3`.
3. Set `SECRET_KEY_BASE` or `RAILS_MASTER_KEY`, `ADMIN_PASSWORD`, and `OPENROUTER_API_KEY`. Optionally set `OPENROUTER_MODEL` to another `:free` model.
4. Deploy. There is no separate release command: `db:prepare` runs from `bin/docker-entrypoint` when the server starts.

Start command: `./bin/rails server`

Release command: none. Database preparation is `bin/rails db:prepare` in the container entrypoint.
