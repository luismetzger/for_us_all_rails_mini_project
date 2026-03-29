# PROMPTS.md — AI Prompt Log

## One-Shot Prompt

> The canonical prompt used to generate this project from scratch.
> Copy the entire section below into a fresh Rails 8 repo context to reproduce.

---

# One-Shot Prompt — Employee Time-Off Tracking System

## Project Overview

Build a Rails 8+ Employee Time-Off Tracking System. Employees create time-off requests (vacation, sick, personal). Managers approve or deny requests for their direct reports. Admins manage all requests across the organization. Background jobs send notification emails on status changes. The app exposes both Bootstrap HTML views and JSON:API-style REST endpoints.

### Tech Stack

- Ruby 3.3 / Rails 8+
- PostgreSQL 16
- Redis 7
- Sidekiq (background jobs via ActiveJob)
- Devise (authentication)
- Pundit or policy concern (role-based authorization)
- RSpec + FactoryBot (testing)
- Bootstrap 5 (UI)
- Docker + docker-compose

---

## 1. Architecture & Structure

Hybrid Rails 8 monolith with two delivery layers over one domain model.

**API layer** (`Api::V1`): versioned JSON:API-style controllers under `Api::V1::BaseController`. Standardized `{ data, attributes, relationships, meta, errors }` responses.

**HTML layer**: standard Rails controllers + Bootstrap ERB views for CRUD and approval flows.

**Authentication**: Devise, shared `current_user` across both layers.

**Authorization**: role enum on `User` (`employee`, `manager`, `admin`) enforced by a policy layer (Pundit or policy concern) applied consistently in both API and HTML controllers. Manager scope derives from `User` self-reference (`manager_id`).

**Approval workflow placement**:
- Model layer holds core invariants (validations, overlap rules, status enum constraints).
- Service object (`Approvals::ProcessDecision`) handles transactional workflow: authorization check, status transition, `Approval` audit record creation, and notification enqueue.
- Controllers stay thin: parameter handling, call service, render response.

**Background notifications**:
- `TimeOffRequestMailer` builds email content.
- `TimeOffNotificationJob` (ActiveJob on Sidekiq) sends async notifications on request creation and status changes.
- Service-triggered enqueue for explicit workflow control.

### Key Files

```
app/controllers/api/v1/base_controller.rb         — shared API auth, error handling, JSON:API helpers
app/controllers/api/v1/time_off_requests_controller.rb — JSON API CRUD/list/history
app/controllers/api/v1/approvals_controller.rb     — JSON API approve/deny actions
app/controllers/time_off_requests_controller.rb    — HTML CRUD/history pages
app/controllers/approvals_controller.rb            — HTML manager/admin approval UI
app/controllers/dashboard_controller.rb            — role-aware landing page
app/controllers/concerns/authorization_scope.rb    — reusable scope helpers

app/models/user.rb              — Devise, role enum, manager/direct-report associations
app/models/department.rb        — department entity
app/models/time_off_type.rb     — request type catalog
app/models/time_off_request.rb  — request domain rules, status enum, validations
app/models/approval.rb          — immutable audit trail

app/services/approvals/process_decision.rb — transactional approval workflow
app/policies/time_off_request_policy.rb    — role-based access rules
app/policies/approval_policy.rb            — approval operation rules

app/jobs/time_off_notification_job.rb                — async notification dispatch
app/mailers/time_off_request_mailer.rb               — email templates
app/views/time_off_request_mailer/request_created.html.erb
app/views/time_off_request_mailer/request_status_changed.html.erb

app/views/time_off_requests/index.html.erb — Bootstrap list/history UI
app/views/time_off_requests/new.html.erb   — Bootstrap new-request form
app/views/approvals/index.html.erb         — Bootstrap approval queue

config/routes.rb                — root, Devise, HTML resources, api/v1 namespace
config/initializers/sidekiq.rb  — Sidekiq client/server config
config/sidekiq.yml              — queue definitions
```

### Routes Sketch

```ruby
Rails.application.routes.draw do
  devise_for :users

  root "dashboard#index"

  resources :time_off_requests
  resources :approvals, only: [:index]

  namespace :api do
    namespace :v1 do
      resources :time_off_requests, only: [:index, :show, :create, :update, :destroy] do
        member do
          post :approve
          post :deny
        end
      end
    end
  end
end
```

---

## 2. Database Schema

### departments

| Column | Type | Null | Default |
|--------|------|------|---------|
| id | bigint (PK) | no | auto |
| name | string | no | — |
| created_at | datetime | no | — |
| updated_at | datetime | no | — |

Indexes: unique on `name`.

### users

| Column | Type | Null | Default | Notes |
|--------|------|------|---------|-------|
| id | bigint (PK) | no | auto | |
| email | string | no | — | Devise, unique |
| encrypted_password | string | no | — | Devise |
| first_name | string | no | — | |
| last_name | string | no | — | |
| role | integer | no | 0 | enum |
| department_id | bigint | no | — | FK → departments |
| manager_id | bigint | yes | nil | FK → users |
| reset_password_token | string | yes | — | Devise |
| reset_password_sent_at | datetime | yes | — | Devise |
| remember_created_at | datetime | yes | — | Devise |
| created_at | datetime | no | — | |
| updated_at | datetime | no | — | |

Indexes: unique on `email`, unique on `reset_password_token`, index on `department_id`, index on `manager_id`, index on `role`.

### time_off_types

| Column | Type | Null | Default |
|--------|------|------|---------|
| id | bigint (PK) | no | auto |
| name | string | no | — |
| default_allowance | integer | no | 0 |
| active | boolean | no | true |
| created_at | datetime | no | — |
| updated_at | datetime | no | — |

Indexes: unique on `name`.

### time_off_requests

| Column | Type | Null | Default | Notes |
|--------|------|------|---------|-------|
| id | bigint (PK) | no | auto | |
| user_id | bigint | no | — | FK → users |
| time_off_type_id | bigint | no | — | FK → time_off_types |
| start_date | date | no | — | |
| end_date | date | no | — | |
| status | integer | no | 0 | enum |
| reason | text | yes | — | |
| approved_by_id | bigint | yes | — | FK → users |
| approved_at | datetime | yes | — | |
| created_at | datetime | no | — | |
| updated_at | datetime | no | — | |

Indexes: index on `user_id`, `time_off_type_id`, `approved_by_id`, `status`, composite index on `[user_id, start_date, end_date]`.

### approvals

| Column | Type | Null | Default |
|--------|------|------|---------|
| id | bigint (PK) | no | auto |
| time_off_request_id | bigint | no | FK → time_off_requests |
| approver_id | bigint | no | FK → users |
| previous_status | integer | no | enum |
| new_status | integer | no | enum |
| comment | text | yes | — |
| created_at | datetime | no | — |

Indexes: index on `time_off_request_id`, index on `approver_id`.

### Associations & Enums

```ruby
class Department < ApplicationRecord
  has_many :users, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: true
end

class User < ApplicationRecord
  devise :database_authenticatable, :registerable, :recoverable, :rememberable, :validatable

  enum :role, { employee: 0, manager: 1, admin: 2 }

  belongs_to :department
  belongs_to :manager, class_name: "User", optional: true
  has_many   :direct_reports, class_name: "User", foreign_key: :manager_id, dependent: :nullify
  has_many   :time_off_requests, dependent: :destroy
  has_many   :approved_requests, class_name: "TimeOffRequest", foreign_key: :approved_by_id
  has_many   :approvals, foreign_key: :approver_id

  validates :first_name, :last_name, presence: true
  validates :role, presence: true
  validate  :manager_cannot_be_self

  scope :managers, -> { where(role: :manager) }
  scope :admins,   -> { where(role: :admin) }

  private

  def manager_cannot_be_self
    errors.add(:manager_id, "cannot be yourself") if manager_id == id
  end
end

class TimeOffType < ApplicationRecord
  has_many :time_off_requests, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: true
  validates :default_allowance, numericality: { greater_than_or_equal_to: 0 }
end

class TimeOffRequest < ApplicationRecord
  enum :status, { pending: 0, approved: 1, denied: 2 }

  belongs_to :user
  belongs_to :time_off_type
  belongs_to :approver, class_name: "User", foreign_key: :approved_by_id, optional: true
  has_many   :approvals, dependent: :destroy

  validates :start_date, :end_date, presence: true
  validates :reason, length: { maximum: 1000 }
  validate  :end_date_after_start_date
  validate  :start_date_not_in_past, on: :create
  validate  :no_overlapping_requests

  private

  def end_date_after_start_date
    return unless start_date && end_date
    errors.add(:end_date, "must be on or after start date") if end_date < start_date
  end

  def start_date_not_in_past
    return unless start_date
    errors.add(:start_date, "cannot be in the past") if start_date < Date.current
  end

  def no_overlapping_requests
    return unless user_id && start_date && end_date
    scope = TimeOffRequest.where(user_id: user_id)
                          .where.not(status: :denied)
                          .where("start_date <= ? AND end_date >= ?", end_date, start_date)
    scope = scope.where.not(id: id) if persisted?
    errors.add(:base, "overlaps with an existing request") if scope.exists?
  end
end

class Approval < ApplicationRecord
  enum :previous_status, { pending: 0, approved: 1, denied: 2 }, prefix: :was
  enum :new_status,      { pending: 0, approved: 1, denied: 2 }, prefix: :now

  belongs_to :time_off_request
  belongs_to :approver, class_name: "User"

  validates :previous_status, :new_status, presence: true
  validate  :status_actually_changed

  before_update { raise ActiveRecord::ReadOnlyRecord }
  before_destroy { raise ActiveRecord::ReadOnlyRecord }

  private

  def status_actually_changed
    errors.add(:new_status, "must differ from previous status") if previous_status == new_status
  end
end
```

---

## 3. RSpec Testing Plan

### Model Spec Matrix

| Spec | Key behaviors |
|------|---------------|
| `spec/models/user_spec.rb` | Devise validations; name presence; role enum; manager-cannot-be-self; associations; scopes |
| `spec/models/department_spec.rb` | Name presence/uniqueness; restrict_with_error on users |
| `spec/models/time_off_type_spec.rb` | Name presence/uniqueness; allowance >= 0; restrict_with_error |
| `spec/models/time_off_request_spec.rb` | Date presence; end >= start; no past start; overlap detection; status enum default; associations |
| `spec/models/approval_spec.rb` | Status presence; status_actually_changed; immutability; associations |

### Request Spec Matrix

| Spec | Key behaviors |
|------|---------------|
| `spec/requests/api/v1/time_off_requests_spec.rb` | 401 unauthenticated; employee CRUD own only; manager sees reports; admin sees all; 422 on invalid dates/overlap |
| `spec/requests/api/v1/approvals_spec.rb` | Employee forbidden; manager approves/denies reports only; admin approves any; already-decided → 422; audit trail created |

### Service / Policy Specs

| Spec | Key behaviors |
|------|---------------|
| `spec/services/approvals/process_decision_spec.rb` | Transaction wraps transition + audit; sets approved_by/at; enqueues job; raises on invalid transition |
| `spec/policies/time_off_request_policy_spec.rb` | Employee own; manager reports; admin all; create/update/destroy scoping |

### Example 1: No Past-Dated Start Date

```ruby
# spec/models/time_off_request_spec.rb
RSpec.describe TimeOffRequest, type: :model do
  describe "no past start date" do
    let(:user) { create(:user) }
    let(:time_off_type) { create(:time_off_type) }

    it "is invalid when start_date is in the past" do
      request = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.yesterday, end_date: Date.today)

      expect(request).not_to be_valid
      expect(request.errors[:start_date]).to include("cannot be in the past")
    end

    it "is valid when start_date is today" do
      request = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current, end_date: Date.current + 2.days)

      expect(request).to be_valid
    end
  end
end
```

### Example 2: Overlapping Range Detection

```ruby
# spec/models/time_off_request_spec.rb (continued)
RSpec.describe TimeOffRequest, type: :model do
  describe "overlapping requests" do
    let(:user) { create(:user) }
    let(:time_off_type) { create(:time_off_type) }

    before do
      create(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 5.days, end_date: Date.current + 10.days,
        status: :pending)
    end

    it "is invalid when dates overlap an existing non-denied request" do
      overlapping = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 6.days, end_date: Date.current + 8.days)

      expect(overlapping).not_to be_valid
      expect(overlapping.errors[:base]).to include("overlaps with an existing request")
    end

    it "is invalid when dates partially overlap" do
      overlapping = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 9.days, end_date: Date.current + 14.days)

      expect(overlapping).not_to be_valid
      expect(overlapping.errors[:base]).to include("overlaps with an existing request")
    end

    it "allows overlap against a denied request" do
      TimeOffRequest.last.update_column(:status, TimeOffRequest.statuses[:denied])

      new_request = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 6.days, end_date: Date.current + 8.days)

      expect(new_request).to be_valid
    end

    it "allows non-overlapping dates for the same user" do
      non_overlapping = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 20.days, end_date: Date.current + 22.days)

      expect(non_overlapping).to be_valid
    end
  end
end
```

### Example 3: Approval Permissions and Status Transitions

```ruby
# spec/requests/api/v1/approvals_spec.rb
RSpec.describe "Api::V1::Approvals", type: :request do
  let(:department)     { create(:department) }
  let(:manager)        { create(:user, role: :manager, department: department) }
  let(:employee)       { create(:user, role: :employee, department: department, manager: manager) }
  let(:other_employee) { create(:user, role: :employee, department: department, manager: manager) }
  let(:time_off_type)  { create(:time_off_type) }

  let!(:pending_request) do
    create(:time_off_request,
      user: employee, time_off_type: time_off_type,
      start_date: Date.current + 3.days, end_date: Date.current + 5.days,
      status: :pending)
  end

  describe "POST /api/v1/time_off_requests/:id/approve" do
    context "as the employee's manager" do
      before { sign_in manager }

      it "approves the request and creates an audit record" do
        post "/api/v1/time_off_requests/#{pending_request.id}/approve",
             params: { approval: { comment: "Enjoy your time off" } }

        expect(response).to have_http_status(:ok)

        body = JSON.parse(response.body)
        expect(body.dig("data", "attributes", "status")).to eq("approved")

        pending_request.reload
        expect(pending_request).to be_approved
        expect(pending_request.approved_by_id).to eq(manager.id)
        expect(pending_request.approved_at).to be_present

        audit = pending_request.approvals.last
        expect(audit.previous_status).to eq("pending")
        expect(audit.new_status).to eq("approved")
        expect(audit.approver_id).to eq(manager.id)
      end
    end

    context "as a regular employee" do
      before { sign_in other_employee }

      it "returns forbidden" do
        post "/api/v1/time_off_requests/#{pending_request.id}/approve",
             params: { approval: { comment: "I approve myself" } }

        expect(response).to have_http_status(:forbidden)
        pending_request.reload
        expect(pending_request).to be_pending
      end
    end

    context "as an admin" do
      let(:admin) { create(:user, role: :admin, department: department) }
      before { sign_in admin }

      it "approves any request regardless of reporting line" do
        post "/api/v1/time_off_requests/#{pending_request.id}/approve",
             params: { approval: { comment: "Admin override" } }

        expect(response).to have_http_status(:ok)
        pending_request.reload
        expect(pending_request).to be_approved
        expect(pending_request.approved_by_id).to eq(admin.id)
      end
    end

    context "when the request is already approved" do
      before do
        pending_request.update_columns(
          status: TimeOffRequest.statuses[:approved],
          approved_by_id: manager.id, approved_at: Time.current)
        sign_in manager
      end

      it "returns unprocessable entity" do
        post "/api/v1/time_off_requests/#{pending_request.id}/approve"
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end
end
```

### Factories (Reference)

```ruby
# spec/factories/departments.rb
FactoryBot.define do
  factory :department do
    name { Faker::Commerce.unique.department(max: 1) }
  end
end

# spec/factories/users.rb
FactoryBot.define do
  factory :user do
    first_name { Faker::Name.first_name }
    last_name  { Faker::Name.last_name }
    email      { Faker::Internet.unique.email }
    password   { "password123" }
    role       { :employee }
    department
    trait(:manager) { role { :manager } }
    trait(:admin)   { role { :admin } }
  end
end

# spec/factories/time_off_types.rb
FactoryBot.define do
  factory :time_off_type do
    name              { %w[Vacation Sick Personal].sample }
    default_allowance { 15 }
    active            { true }
  end
end

# spec/factories/time_off_requests.rb
FactoryBot.define do
  factory :time_off_request do
    user
    time_off_type
    start_date { Date.current + 1.day }
    end_date   { Date.current + 3.days }
    status     { :pending }
    reason     { "Need some rest" }
  end
end
```

---

## 4. Docker & Infrastructure

### Dockerfile

```dockerfile
FROM ruby:3.3-slim AS base

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      build-essential libpq-dev git curl node-gyp pkg-config python-is-python3 \
      libvips postgresql-client && \
    rm -rf /var/lib/apt/lists/*

ENV RAILS_ENV=development \
    BUNDLE_PATH=/usr/local/bundle

WORKDIR /rails

COPY Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}/ruby/*/cache" "${BUNDLE_PATH}/ruby/*/bundler/gems/*/.git"

COPY . .

RUN bundle exec bootsnap precompile --gemfile app/ lib/

EXPOSE 3000
CMD ["bin/rails", "server", "-b", "0.0.0.0"]
```

### docker-compose.yml

```yaml
name: timeoff

services:
  db:
    image: postgres:16-alpine
    volumes:
      - postgres_data:/var/lib/postgresql/data
    environment:
      POSTGRES_USER: timeoff
      POSTGRES_PASSWORD: timeoff
      POSTGRES_DB: timeoff_development
    ports:
      - "5432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U timeoff"]
      interval: 5s
      timeout: 3s
      retries: 5

  redis:
    image: redis:7-alpine
    volumes:
      - redis_data:/data
    ports:
      - "6379:6379"
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      timeout: 3s
      retries: 5

  app:
    build: .
    command: bash -c "bin/rails db:prepare && bin/rails server -b 0.0.0.0"
    volumes:
      - .:/rails
      - bundle_cache:/usr/local/bundle
    ports:
      - "3000:3000"
    environment:
      DATABASE_URL: postgres://timeoff:timeoff@db:5432/timeoff_development
      REDIS_URL: redis://redis:6379/0
      RAILS_ENV: development
      PIDFILE: /tmp/pids/server.pid
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy

  sidekiq:
    build: .
    command: bundle exec sidekiq -C config/sidekiq.yml
    volumes:
      - .:/rails
      - bundle_cache:/usr/local/bundle
    environment:
      DATABASE_URL: postgres://timeoff:timeoff@db:5432/timeoff_development
      REDIS_URL: redis://redis:6379/0
      RAILS_ENV: development
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy

volumes:
  postgres_data:
  redis_data:
  bundle_cache:
```

### Supporting Config

```yaml
# config/database.yml
default: &default
  adapter: postgresql
  encoding: unicode
  pool: <%= ENV.fetch("RAILS_MAX_THREADS") { 5 } %>
  url: <%= ENV["DATABASE_URL"] %>

development:
  <<: *default
  database: timeoff_development

test:
  <<: *default
  database: timeoff_test
```

```ruby
# config/initializers/sidekiq.rb
Sidekiq.configure_server do |config|
  config.redis = { url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0") }
end

Sidekiq.configure_client do |config|
  config.redis = { url: ENV.fetch("REDIS_URL", "redis://localhost:6379/0") }
end
```

```yaml
# config/sidekiq.yml
:concurrency: 5
:queues:
  - default
  - mailers
  - notifications
```

---

## 5. Seeds

```ruby
# db/seeds.rb
puts "Seeding departments..."
engineering = Department.find_or_create_by!(name: "Engineering")
marketing   = Department.find_or_create_by!(name: "Marketing")
operations  = Department.find_or_create_by!(name: "Operations")

puts "Seeding time-off types..."
vacation = TimeOffType.find_or_create_by!(name: "Vacation")  { |t| t.default_allowance = 20 }
sick     = TimeOffType.find_or_create_by!(name: "Sick")      { |t| t.default_allowance = 10 }
personal = TimeOffType.find_or_create_by!(name: "Personal")  { |t| t.default_allowance = 5 }

default_pw = "password123"

puts "Seeding admin..."
admin = User.find_or_create_by!(email: "admin@timeoff.dev") do |u|
  u.first_name = "Alice"
  u.last_name  = "Admin"
  u.password   = default_pw
  u.role       = :admin
  u.department = operations
end

puts "Seeding managers..."
mgr_eng = User.find_or_create_by!(email: "mgr.eng@timeoff.dev") do |u|
  u.first_name = "Bob"
  u.last_name  = "Builder"
  u.password   = default_pw
  u.role       = :manager
  u.department = engineering
end

mgr_mkt = User.find_or_create_by!(email: "mgr.mkt@timeoff.dev") do |u|
  u.first_name = "Carol"
  u.last_name  = "Marketing"
  u.password   = default_pw
  u.role       = :manager
  u.department = marketing
end

puts "Seeding employees..."
emp1 = User.find_or_create_by!(email: "dev1@timeoff.dev") do |u|
  u.first_name = "Dave"
  u.last_name  = "Developer"
  u.password   = default_pw
  u.role       = :employee
  u.department = engineering
  u.manager    = mgr_eng
end

emp2 = User.find_or_create_by!(email: "dev2@timeoff.dev") do |u|
  u.first_name = "Eve"
  u.last_name  = "Engineer"
  u.password   = default_pw
  u.role       = :employee
  u.department = engineering
  u.manager    = mgr_eng
end

emp3 = User.find_or_create_by!(email: "dev3@timeoff.dev") do |u|
  u.first_name = "Frank"
  u.last_name  = "Frontend"
  u.password   = default_pw
  u.role       = :employee
  u.department = engineering
  u.manager    = mgr_eng
end

emp4 = User.find_or_create_by!(email: "mkt1@timeoff.dev") do |u|
  u.first_name = "Grace"
  u.last_name  = "Growth"
  u.password   = default_pw
  u.role       = :employee
  u.department = marketing
  u.manager    = mgr_mkt
end

emp5 = User.find_or_create_by!(email: "mkt2@timeoff.dev") do |u|
  u.first_name = "Hank"
  u.last_name  = "Hype"
  u.password   = default_pw
  u.role       = :employee
  u.department = marketing
  u.manager    = mgr_mkt
end

puts "Seeding time-off requests..."
unless TimeOffRequest.exists?
  req1 = TimeOffRequest.create!(
    user: emp1, time_off_type: vacation,
    start_date: Date.current + 10.days, end_date: Date.current + 14.days,
    reason: "Family trip", status: :pending)

  req2 = TimeOffRequest.create!(
    user: emp4, time_off_type: personal,
    start_date: Date.current + 7.days, end_date: Date.current + 8.days,
    reason: "Moving day", status: :pending)

  req3 = TimeOffRequest.create!(
    user: emp2, time_off_type: vacation,
    start_date: Date.current + 20.days, end_date: Date.current + 25.days,
    reason: "Summer holiday", status: :approved,
    approver: mgr_eng, approved_at: 2.days.ago)
  Approval.create!(
    time_off_request: req3, approver: mgr_eng,
    previous_status: :pending, new_status: :approved,
    comment: "Approved — enjoy!")

  req4 = TimeOffRequest.create!(
    user: emp5, time_off_type: sick,
    start_date: Date.current + 3.days, end_date: Date.current + 4.days,
    reason: "Doctor appointment", status: :approved,
    approver: mgr_mkt, approved_at: 1.day.ago)
  Approval.create!(
    time_off_request: req4, approver: mgr_mkt,
    previous_status: :pending, new_status: :approved,
    comment: "Get well soon")

  req5 = TimeOffRequest.create!(
    user: emp3, time_off_type: vacation,
    start_date: Date.current + 12.days, end_date: Date.current + 18.days,
    reason: "Extended trip", status: :denied,
    approver: mgr_eng, approved_at: 3.days.ago)
  Approval.create!(
    time_off_request: req5, approver: mgr_eng,
    previous_status: :pending, new_status: :denied,
    comment: "Conflicts with sprint deadline — please reschedule")

  req6 = TimeOffRequest.create!(
    user: emp1, time_off_type: sick,
    start_date: Date.current + 30.days, end_date: Date.current + 31.days,
    reason: "Procedure follow-up", status: :approved,
    approver: admin, approved_at: 1.day.ago)
  Approval.create!(
    time_off_request: req6, approver: admin,
    previous_status: :pending, new_status: :approved,
    comment: "Admin approved")
end

puts "Seeding complete!"
puts "  Departments: #{Department.count}"
puts "  Users:       #{User.count} (admin: #{User.admin.count}, managers: #{User.manager.count}, employees: #{User.employee.count})"
puts "  TimeOffTypes: #{TimeOffType.count}"
puts "  Requests:     #{TimeOffRequest.count} (pending: #{TimeOffRequest.pending.count}, approved: #{TimeOffRequest.approved.count}, denied: #{TimeOffRequest.denied.count})"
puts "  Approvals:    #{Approval.count}"
```

### Seed Login Cheat Sheet

| Role | Email | Password |
|------|-------|----------|
| Admin | admin@timeoff.dev | password123 |
| Manager (Eng) | mgr.eng@timeoff.dev | password123 |
| Manager (Mkt) | mgr.mkt@timeoff.dev | password123 |
| Employee | dev1@timeoff.dev | password123 |

---

## 6. API Documentation

Place at `docs/openapi.yaml`. Mount Swagger UI at `/api-docs` in development with `rswag-ui`.

```yaml
openapi: "3.0.3"

info:
  title: Employee Time-Off Tracking API
  version: "1.0.0"
  description: |
    JSON:API-style REST endpoints for managing employee time-off requests,
    approvals, and audit trails. Authentication via Devise session cookie.

servers:
  - url: http://localhost:3000
    description: Local development (Docker)

tags:
  - name: Authentication
  - name: TimeOffRequests
  - name: Approvals

components:
  schemas:
    TimeOffRequestResource:
      type: object
      properties:
        id:
          type: integer
        type:
          type: string
          example: time_off_request
        attributes:
          type: object
          properties:
            start_date:
              type: string
              format: date
            end_date:
              type: string
              format: date
            status:
              type: string
              enum: [pending, approved, denied]
            reason:
              type: string
              nullable: true
            approved_at:
              type: string
              format: date-time
              nullable: true
            created_at:
              type: string
              format: date-time
        relationships:
          type: object
          properties:
            user:
              type: object
              properties:
                data:
                  type: object
                  properties:
                    id: { type: integer }
                    type: { type: string, example: user }
            time_off_type:
              type: object
              properties:
                data:
                  type: object
                  properties:
                    id: { type: integer }
                    type: { type: string, example: time_off_type }
            approver:
              type: object
              properties:
                data:
                  nullable: true
                  type: object
                  properties:
                    id: { type: integer }
                    type: { type: string, example: user }

    ErrorResponse:
      type: object
      properties:
        errors:
          type: array
          items:
            type: object
            properties:
              status: { type: string }
              source:
                type: object
                properties:
                  pointer: { type: string }
              detail: { type: string }

  securitySchemes:
    cookieAuth:
      type: apiKey
      in: cookie
      name: _timeoff_session

security:
  - cookieAuth: []

paths:
  /api/v1/time_off_requests:
    get:
      tags: [TimeOffRequests]
      summary: List time-off requests (role-scoped)
      parameters:
        - { name: status, in: query, schema: { type: string, enum: [pending, approved, denied] } }
        - { name: user_id, in: query, schema: { type: integer } }
        - { name: from, in: query, schema: { type: string, format: date } }
        - { name: to, in: query, schema: { type: string, format: date } }
      responses:
        "200":
          description: Successful listing
          content:
            application/json:
              schema:
                type: object
                properties:
                  data:
                    type: array
                    items:
                      $ref: "#/components/schemas/TimeOffRequestResource"
                  meta:
                    type: object
                    properties:
                      total: { type: integer }
        "401":
          description: Not authenticated

    post:
      tags: [TimeOffRequests]
      summary: Create a time-off request
      requestBody:
        required: true
        content:
          application/json:
            schema:
              type: object
              required: [time_off_request]
              properties:
                time_off_request:
                  type: object
                  required: [time_off_type_id, start_date, end_date]
                  properties:
                    time_off_type_id: { type: integer }
                    start_date: { type: string, format: date }
                    end_date: { type: string, format: date }
                    reason: { type: string }
      responses:
        "201":
          description: Request created
          content:
            application/json:
              schema:
                type: object
                properties:
                  data:
                    $ref: "#/components/schemas/TimeOffRequestResource"
        "422":
          description: Validation error
          content:
            application/json:
              schema:
                $ref: "#/components/schemas/ErrorResponse"

  /api/v1/time_off_requests/{id}/approve:
    post:
      tags: [Approvals]
      summary: Approve a pending request (manager/admin)
      parameters:
        - { name: id, in: path, required: true, schema: { type: integer } }
      requestBody:
        content:
          application/json:
            schema:
              type: object
              properties:
                approval:
                  type: object
                  properties:
                    comment: { type: string }
      responses:
        "200":
          description: Request approved
          content:
            application/json:
              schema:
                type: object
                properties:
                  data:
                    $ref: "#/components/schemas/TimeOffRequestResource"
                  meta:
                    type: object
                    properties:
                      approval:
                        type: object
                        properties:
                          previous_status: { type: string }
                          new_status: { type: string }
                          comment: { type: string }
                          approver_id: { type: integer }
                          created_at: { type: string, format: date-time }
        "403":
          description: Not authorized
          content:
            application/json:
              schema:
                $ref: "#/components/schemas/ErrorResponse"
        "422":
          description: Request not in pending status
          content:
            application/json:
              schema:
                $ref: "#/components/schemas/ErrorResponse"

  /api/v1/time_off_requests/{id}/deny:
    post:
      tags: [Approvals]
      summary: Deny a pending request (manager/admin)
      parameters:
        - { name: id, in: path, required: true, schema: { type: integer } }
      requestBody:
        content:
          application/json:
            schema:
              type: object
              properties:
                approval:
                  type: object
                  properties:
                    comment: { type: string }
      responses:
        "200":
          description: Request denied
        "403":
          description: Not authorized
        "422":
          description: Request not in pending status
```

### Endpoint Summary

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

---

## 7. README & PROMPTS.md

### README.md Structure

```markdown
# Employee Time-Off Tracking System

Rails 8 application for managing employee time-off requests with
role-based approval workflows.

## Project Overview

- Employees create time-off requests (vacation, sick, personal).
- Managers approve or deny requests for their direct reports.
- Admins can manage all requests across the organization.
- Background jobs send notification emails on status changes.
- Dual interface: Bootstrap HTML views and JSON:API REST endpoints.

## Setup (Docker)

    git clone <repo-url> && cd timeoff
    docker compose up --build
    docker compose exec app bin/rails db:seed

App available at http://localhost:3000.
See seed login cheat sheet in db/seeds.rb for test credentials.

## Running Tests

    docker compose exec app bundle exec rspec

## API Endpoints Overview

See docs/openapi.yaml for the full OpenAPI spec.
In development, interactive docs at http://localhost:3000/api-docs.

## Background Jobs & Notifications

- TimeOffNotificationJob runs on Sidekiq, queued via ActiveJob.
- Enqueued by Approvals::ProcessDecision service on every status change.
- Delivers email via TimeOffRequestMailer (ActionMailer).
- In development, emails are captured by letter_opener or logged to console.
- Sidekiq dashboard at /sidekiq (admin-only in production).

## Roles & Authorization

| Action              | Employee       | Manager          | Admin |
|---------------------|----------------|------------------|-------|
| Create own requests | Yes            | Yes              | Yes   |
| View own requests   | Yes            | Yes              | Yes   |
| View team requests  | No             | Direct reports   | All   |
| Approve / Deny      | No             | Direct reports   | All   |
| Manage users        | No             | No               | Yes   |

## PROMPTS.md

See PROMPTS.md for the canonical One-Shot Prompt used to generate this project
and a log of all AI prompts used during development.
```

---

## Model / Settings Used

- Model: Claude (via Cursor AI IDE)
- Temperature: default
- Date generated: 2026-03-29

---

## Iterative Prompts

All prompts below were issued in Cursor (IDE) using Claude as the backing model. Session 1 covered design and implementation. Session 2 covered verification, gap analysis, and fixes.

### Prompt 1 — Initial One-Shot Design
- Tool: Cursor + Claude
- Purpose: Designed the full project architecture, schema, RSpec plan, Docker setup, seeds, and README outline as a single One-Shot Prompt document.
- Date: 2026-03-29

### Prompt 2 — Architecture & Structure
- Tool: Cursor + Claude
- Purpose: Completed the "design-architecture" todo — proposed Rails 8 app structure with API namespace, HTML controllers, Devise/Pundit auth layers, and Sidekiq jobs.
- Date: 2026-03-29

### Prompt 3 — Database Schema & Business Rules
- Tool: Cursor + Claude
- Purpose: Completed the "define-schema-rules" todo — designed exact models, columns, indexes, associations, enums, validations (no-past-date, overlap guard, immutable audit trail).
- Date: 2026-03-29

### Prompt 4 — RSpec Testing Plan
- Tool: Cursor + Claude
- Purpose: Completed the "draft-rspec" todo — designed model and request spec matrix with 3 full RSpec examples (past-date rejection, overlap detection, approval permissions).
- Date: 2026-03-29

### Prompt 5 — Docker & Infrastructure
- Tool: Cursor + Claude
- Purpose: Completed the "compose-infra" todo — designed Dockerfile for Rails 8 and docker-compose.yml with app, db, redis, sidekiq services.
- Date: 2026-03-29

### Prompt 6 — Seeds & Docs Outline
- Tool: Cursor + Claude
- Purpose: Completed the "seed-and-docs" todo — designed idempotent seeds.rb and README structure with setup, testing, API, and roles sections.
- Date: 2026-03-29

### Prompt 7 — API Docs Todo (stub)
- Tool: Cursor + Claude
- Purpose: Added the "api-docs" todo to the plan.
- Date: 2026-03-29

### Prompt 8 — OpenAPI Documentation
- Tool: Cursor + Claude
- Purpose: Completed the "api-docs" todo — chose OpenAPI 3.0 and designed the full spec skeleton with schemas, security, and paths for all API endpoints.
- Date: 2026-03-29

### Prompt 9 — Consolidate One-Shot Prompt
- Tool: Cursor + Claude
- Purpose: Combined all design sections (architecture, schema, RSpec, Docker, seeds, README, OpenAPI) into the cohesive One-Shot Prompt in PROMPTS.md.
- Date: 2026-03-29

### Prompt 10 — Continue Unfinished Plan
- Tool: Cursor + Claude
- Purpose: Resumed plan generation that was interrupted; ensured all sections were consolidated.
- Date: 2026-03-29

### Prompt 11 — Confirm Consolidation
- Tool: Cursor + Claude
- Purpose: Verified that all seven sections were present in the final One-Shot Prompt document.
- Date: 2026-03-29

### Prompt 12 — Proceed to Execute
- Tool: Cursor + Claude
- Purpose: Triggered execution phase — began implementing the application from the One-Shot Prompt.
- Date: 2026-03-29

### Prompt 13 — Execute One-Shot Prompt
- Tool: Cursor + Claude
- Purpose: Full implementation pass — generated all migrations, models, controllers, views, services, policies, mailers, jobs, factories, specs, seeds, Docker config, and README. Debugged and stabilized the full 51-example test suite.
- Date: 2026-03-29

### Prompt 14 — Docker Build, Seed, Tests + Swagger UI
- Tool: Cursor + Claude
- Purpose: Rebuilt Docker containers, re-seeded database, confirmed all 51 tests pass. Created interactive Swagger UI at /api-docs (controller + CDN-served view).
- Date: 2026-03-29

### Prompt 15 — Run Migrations for Dev and Test
- Tool: Cursor + Claude
- Purpose: Explicitly ran db:migrate for both development and test environments to ensure schemas were up to date.
- Date: 2026-03-29

### Prompt 16 — Gap Analysis vs Requirements
- Tool: Cursor + Claude
- Purpose: Compared implementation against original sr_ruby_engineer_mini_project.md requirements. Identified 7 gaps: no git commits, empty prompt log, missing README sections, missing service/policy specs, unstubbed allowance/duration hooks, blank metadata.
- Date: 2026-03-29

### Prompt 17 — Plan to Address All Gaps
- Tool: Cursor + Claude
- Purpose: Created execution plan for retroactive git commits, prompt logging, README updates, new specs, concern stubs, and GitHub push.
- Date: 2026-03-29

### Prompt 18 — Confirm GitHub Access
- Tool: Cursor + Claude (GitHub MCP)
- Purpose: Verified GitHub MCP authentication as luismetzger and confirmed remote repo exists.
- Date: 2026-03-29

### Prompt 19 — Execute Gap Fix Plan
- Tool: Cursor + Claude
- Purpose: Executing all gap fixes: retroactive commits, this prompt log, README sections, service/policy specs, concern hooks, and push to GitHub.
- Date: 2026-03-29

### Prompt 20 — Confirm GitHub MCP (Session 3)
- Tool: Cursor + Claude (GitHub MCP)
- Purpose: Confirmed GitHub MCP connection was available for session 3.
- Date: 2026-03-29

### Prompt 21 — Tailwind UI Redesign + Hotwire + Linting
- Tool: Cursor + Claude
- Purpose: Planned and executed full frontend redesign: replaced Bootstrap with Tailwind CSS v4 (tailwindcss-rails gem), wired Hotwire (importmap + Turbo + Stimulus), created Stimulus controllers (flash auto-dismiss, mobile nav), generated and redesigned all Devise auth views, redesigned all application views (layout, dashboard, time-off requests, approvals, status badges) with indigo/slate color scheme. Added Devise parameter sanitizer for registration fields.
- Date: 2026-03-29

### Prompt 22 — Comprehensive HTML Request Specs
- Tool: Cursor + Claude
- Purpose: Requested happy path, sad path, and edge case testing for the new UI. Added 4 comprehensive HTML request spec files: authentication (sign in/up/out, invalid credentials, unauthenticated access), dashboard (employee/manager/admin views, empty states), time-off requests (full CRUD, validation errors, authorization), and approvals (index access control, approve/deny flows, cross-team authorization). 38 new examples, 133 total passing.
- Date: 2026-03-29

### Prompt 23 — RuboCop Linting + Commit + Push
- Tool: Cursor + Claude
- Purpose: Ran RuboCop with --autocorrect-all, fixed all 18 offenses (spacing in array literals), verified clean lint run (70 files, 0 offenses). Committed all changes and pushed to GitHub.
- Date: 2026-03-29

### Prompt 24 — Update PROMPTS.md
- Tool: Cursor + Claude
- Purpose: Updated PROMPTS.md to include all prompts from session 3 (prompts 20–24), documenting the Tailwind redesign, comprehensive testing, linting, and this metadata update.
- Date: 2026-03-29

### Prompt 25 — UI Alignment Fixes + Password Toggle
- Tool: Cursor + Claude
- Purpose: Fixed "Pending Approvals" table alignment (wrapped button_to forms in flexbox), added password visibility toggle via password_toggle Stimulus controller with eye icons on all Devise password fields.
- Date: 2026-03-29

### Prompt 26 — Date Sync Controller + Cursor Pointer
- Tool: Cursor + Claude
- Purpose: Created date_sync Stimulus controller to propagate start_date to end_date's min attribute and auto-fill end_date value. Added global cursor:pointer CSS rule in Tailwind base layer for all interactive elements. Added related test assertions.
- Date: 2026-03-29

### Prompt 27 — Fix GitHub CI Failures
- Tool: Cursor + Claude (GitHub MCP)
- Purpose: Diagnosed and fixed CI failures for scan_js, lint, and scan_ruby jobs. Pinned actions/checkout to v4, added explicit ruby-version to setup-ruby steps, added generic ruby platform to Gemfile.lock, and cleaned bundler-audit.yml placeholder.
- Date: 2026-03-29

### Prompt 28 — Update README + PROMPTS + Manual Verification Steps
- Tool: Cursor + Claude
- Purpose: Updated README.md to reflect current tech stack (Tailwind CSS + Hotwire instead of Bootstrap), added local CI check commands, added comprehensive manual verification steps for the team covering authentication, dashboard, CRUD, validations, approval workflow, authorization, and API docs. Updated PROMPTS.md with prompts 25–28.
- Date: 2026-03-29

### Prompt 29 — Gap Analysis Against Requirements
- Tool: Cursor + Claude
- Purpose: Full codebase analysis against the original `sr_ruby_engineer_mini_project.md` requirements. Identified 2 moderate gaps (missing mailer and job specs), 3 minor gaps (missing ApprovalPolicy spec, incomplete API CRUD specs, no plain-text email templates), and 2 acknowledged stubs (AllowanceGuard, DurationBasedRules). All core requirements confirmed met.
- Date: 2026-03-29

### Prompt 30 — Close Gaps: Mailer/Job/Policy Specs, API CRUD Specs, Text Templates
- Tool: Cursor + Claude
- Purpose: Addressed all identified gaps: added `TimeOffRequestMailer` spec (8 examples), `TimeOffNotificationJob` spec (6 examples), `ApprovalPolicy` spec (3 examples), API show/update/destroy request specs (10 examples), and plain-text `.text.erb` mailer templates. Total examples increased from 134 to 168, all passing.
- Date: 2026-03-29
