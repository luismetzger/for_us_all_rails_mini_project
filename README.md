# Employee Time-Off Tracking System

Rails 8 application for managing employee time-off requests with role-based approval workflows.

## Project Overview

- Employees create time-off requests (vacation, sick, personal).
- Managers approve or deny requests for their direct reports.
- Admins can manage all requests across the organization.
- Background jobs send notification emails on status changes.
- Dual interface: Bootstrap HTML views and JSON:API REST endpoints.

## Tech Stack

- Ruby 3.3 / Rails 8+
- PostgreSQL 16
- Redis 7
- Sidekiq (background jobs)
- Devise (authentication)
- Pundit (authorization)
- RSpec + FactoryBot (testing)
- Bootstrap 5 (UI via CDN)
- Docker + docker-compose

## Setup (Docker)

```bash
git clone <repo-url> && cd for_us_all_rails_mini_project
docker compose up --build
# In another terminal:
docker compose exec app bin/rails db:seed
```

App available at http://localhost:3000.

### Seed Login Credentials

| Role | Email | Password |
|------|-------|----------|
| Admin | admin@timeoff.dev | password123 |
| Manager (Eng) | mgr.eng@timeoff.dev | password123 |
| Manager (Mkt) | mgr.mkt@timeoff.dev | password123 |
| Employee | dev1@timeoff.dev | password123 |

## Running Tests

```bash
docker compose exec app bundle exec rspec
```

## API Endpoints Overview

All API routes are under `/api/v1` and return JSON:API-formatted responses. Include Devise session cookie with each request.

| Method | Path | Auth | Description |
|--------|------|------|-------------|
| POST | /users/sign_in | None | Authenticate |
| DELETE | /users/sign_out | Any | Sign out |
| GET | /api/v1/time_off_requests | Any | List requests (role-scoped) |
| GET | /api/v1/time_off_requests/:id | Any | Show single request |
| POST | /api/v1/time_off_requests | Any | Create request |
| PUT | /api/v1/time_off_requests/:id | Owner | Update pending request |
| DELETE | /api/v1/time_off_requests/:id | Owner | Cancel pending request |
| POST | /api/v1/time_off_requests/:id/approve | Mgr/Admin | Approve request |
| POST | /api/v1/time_off_requests/:id/deny | Mgr/Admin | Deny request |

See `docs/openapi.yaml` for the full OpenAPI 3.0 spec.

## Background Jobs & Notifications

- `TimeOffNotificationJob` runs on Sidekiq, queued via ActiveJob.
- Enqueued by `Approvals::ProcessDecision` service on every status change.
- Delivers email via `TimeOffRequestMailer` (ActionMailer).
- In development, emails are captured by letter_opener or logged to console.

## Roles & Authorization

| Action | Employee | Manager | Admin |
|--------|----------|---------|-------|
| Create own requests | Yes | Yes | Yes |
| View own requests | Yes | Yes | Yes |
| View team requests | No | Direct reports | All |
| Approve / Deny | No | Direct reports | All |

## Where AI-Assisted Coding Was Most Useful

AI (Claude via Cursor) was used throughout development. The areas where it delivered the most leverage:

- **Boilerplate generation**: Migrations, model skeletons, CRUD controllers, FactoryBot factories, and seed data were generated in bulk from the One-Shot Prompt with minimal manual correction.
- **Docker/infrastructure config**: Dockerfile, docker-compose.yml, and supporting config (database.yml, sidekiq.yml) were produced accurately in a single pass.
- **Test scaffolding**: The initial 51-example RSpec suite (model + request specs) was generated from the testing plan, covering validations, associations, authorization, and API behavior.
- **OpenAPI spec**: The full OpenAPI 3.0 YAML was generated from the endpoint table with correct schemas and security definitions.

Manual effort was concentrated on:

- **Debugging test isolation**: Devise/Warden session handling in a hybrid API+HTML app required careful configuration of `Api::V1::BaseController` inheritance and Warden test mode.
- **Docker environment separation**: Resolving the interaction between `DATABASE_URL`, `database.yml`, and `RAILS_ENV` to correctly target `timeoff_test` during spec runs.
- **Bootsnap caching**: Diagnosing and disabling Bootsnap precompilation that caused non-deterministic test failures with Docker volume mounts.

## Trade-offs Due to Time Constraints

- **Service/policy specs are lean**: `Approvals::ProcessDecision` and Pundit policies have dedicated specs but could benefit from deeper edge-case coverage.
- **Annual allowance enforcement is stubbed**: The `TimeOffType.default_allowance` field exists and the `AllowanceGuard` concern provides a hook, but balance tracking and enforcement are not fully implemented.
- **No pagination**: API list endpoints return all scoped records without pagination or cursor-based paging.
- **No Sidekiq Web UI auth**: The Sidekiq dashboard is not mounted or protected in production.
- **No CI pipeline customization**: The generated `.github/workflows/ci.yml` is the Rails default and has not been tailored for this project's Docker-based test strategy.

## Future Improvements

- **Annual day-limit enforcement**: Track used days per user per type per year and reject requests that exceed the allowance.
- **Duration-based approval rules**: Require additional approval (e.g., admin sign-off) for requests exceeding a configurable threshold.
- **API pagination**: Add cursor or offset-based pagination to list endpoints with `meta.total` and `links.next`.
- **Sidekiq dashboard**: Mount at `/sidekiq` with admin-only authentication constraint.
- **CI/CD pipeline**: Docker-based GitHub Actions workflow running RSpec, Brakeman, and RuboCop.
- **User management admin UI**: Admin interface for creating/editing users, assigning managers, and managing departments.
- **Calendar view**: Visual calendar showing team availability and approved time off.

## PROMPTS.md

See `PROMPTS.md` for the canonical One-Shot Prompt used to generate this project and a log of all AI prompts used during development.
