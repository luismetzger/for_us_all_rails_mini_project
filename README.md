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

## PROMPTS.md

See `PROMPTS.md` for the canonical One-Shot Prompt used to generate this project and a log of all AI prompts used during development.
