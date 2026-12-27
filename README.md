# Operto

A Ruby client for the [Operto Teams](https://teams.operto.com) API. Every call
is an operation returning a [`Dry::Monads::Result`](https://dry-rb.org/gems/dry-monads/);
your app supplies the credentials. The gem handles login, token refresh and
rate limiting without requiring Rails.

## Installation

Requires Ruby 4.0 or later.

```ruby
# Gemfile
gem 'operto', '~> 0.6.2'
```

```sh
bundle install
```

## Configuration

Configure once at boot. In standalone Ruby, set `Time.zone` to the zone used for
the task schedule. Rails applications can use their existing time zone and put
the `Operto.configure` block in `config/initializers/operto.rb`.

```ruby
require 'operto'

Time.zone = 'Europe/Stockholm'

Operto.configure do |config|
  config.client_id = ENV.fetch('OPERTO_CLIENT_ID') # API_Key
  config.secret    = ENV.fetch('OPERTO_SECRET')    # API_Value
end
```

The default endpoint is `https://apiv1.teams.operto.com/` with a 20-second
timeout. Requests use `Authorization: VRS <access token>`. On HTTP 401 or
`auth_token_expired`, the client clears the rejected token, renews it and
replays the request once, including a POST.

### Rate limiting

`Operto::MemoryRateLimiter` allows 50 requests per two-minute window per process,
including authentication requests. When full, it raises `Operto::ThrottledError`
before sending the request. For a shared limit, set `config.rate_limiter` to an
object implementing `throttle!(key:, threshold:, interval:)`. Setting it to
`nil` disables the local check, not Operto's limit.

### Errors

- `Operto::ApiError` includes `status`, `reason_code` and `reason_text`. Even HTTP
  200 fails if `ReasonCode` is 300 or higher. Use `permanent_rejection?` or a
  [specific predicate](lib/operto/api_error.rb) such as `duplicate_task?`.
- `Operto::RateLimitError` means Operto refused the request (`429` or
  `api.response.error.limit_exhaust`). The client does not retry 429. `retry_after`
  is the positive number of seconds in `Retry-After`, or `nil`.
- `Operto::NetworkError` retains the timeout, connection or SSL error as `cause`.
  Idempotent requests retry these errors and 502/503/504; task creation does not.
  Check whether the task exists before repeating a timed-out create.

### Token store

The gem defaults to an in-memory `Operto::MemoryTokenStore` (fine for a single
long-running process — the token re-issues after a restart). For shared or
persistent storage, set `config.token_store` to an object implementing these
four methods:

| Method | Returns / does |
| --- | --- |
| `active` | the current non-expired token, or `nil` |
| `refreshable` | a token whose refresh token is still valid, or `nil` |
| `save(access_token:, expires_at:, refresh_token: nil, refresh_expires_at: nil)` | persist and return the token |
| `clear` | retire the token so the next `active` returns `nil` (called when Operto rejects it, before the renewal) |

A token responds to `access_token`, `refresh_token`, `refresh_expires_at`, and
`expired?`. The [default store](lib/operto/memory_token_store.rb) offers a refresh
token only if it has more than two minutes left. A successful refresh passes only
`access_token:` and `expires_at:` to `save`. If refresh is rate-limited or fails
with a server error, the operation fails rather than trying a new login.

## Usage

Start with a read. This contacts the configured account and logs in if needed:

```ruby
result = Operto::Homes::Index.new.call(skip: 0, take: 2)

if result.success?
  result.value!.fetch(:results) # normalized homes, including :property_id
else
  result.failure                # the underlying exception
end
```

`call!` raises on failure but still returns a `Success` on success. Use
`call!.value!` to extract the value. This example **creates a task**. Supply a
home's `property_id` as `house_id` and a valid task rule for that property.
Schedule times are sent as whole hours in `Time.zone`.

```ruby
start_date = Time.zone.tomorrow.in_time_zone.change(hour: 9)
task = Operto::Tasks::Create.new.call!(
  attributes: {
    house_id:   ENV.fetch('OPERTO_PROPERTY_ID'),
    rule_id:    ENV.fetch('OPERTO_TASK_RULE_ID'),
    name:       'Deep clean',
    start_date: start_date,
    end_date:   start_date + 2.hours
  }
).value!
task.fetch(:task_id)
```

Operations are grouped by resource in the [public signatures](sig/operto.rbs):

- `Operto::Tasks::{Create,Update,Index,Show}`
- `Operto::StaffTasks::{Create,Destroy}` · `Operto::StaffTaskTimes::Index`
- `Operto::Issues::{Index,Close}` · `Operto::Homes::Index` · `Operto::Staff::Index`

## Development

```sh
bundle install
bundle exec rake        # specs and RuboCop
bundle exec rspec spec/operto/client_spec.rb  # auth replay, retries and errors
```

HTTP interactions are recorded with [VCR](https://github.com/vcr/vcr); specs run
offline against `spec/fixtures/cassettes` using test credentials. Only record
with authorization. The [spec setup](spec/spec_helper.rb) does not automatically
filter credentials, tokens or personal data, so scrub recordings before sharing.

## License

Released under the [MIT License](LICENSE).
