# Changelog

## 0.6.3 - 2027-01-02

- `Operto::StaffTasks::Create` reads assignment IDs from both nested and flat responses, including existing assignments. It rejects missing or invalid IDs and assignments for a different task, staff member or property.
- `Operto::Issues::Index` returns the original `issue_type_code` alongside the normalized issue type, including for unclassified issues.

## 0.6.2 - 2026-12-27

- Add `Operto::ApiError#invalid_property_id?` and classify invalid property IDs as permanent rejections.

## 0.6.1 - 2026-12-11

- Retry idempotent requests on `Faraday::SSLError` and remove unused `url_encoded` request middleware from `Operto::Client`.
- Stop falling back to `POST oauth/login` in `Operto::AccessTokens::Upsert` when token refresh fails with `429` or a `5xx` response (HTTP status or envelope `ReasonCode`).

## 0.6.0 - 2026-12-11

- Add `Operto::ApiError` (carrying `status`, `reason_code`, `reason_text`, `REASONS`, and predicates `#rate_limited?`, `#duplicate_task?`, `#invalid_task_rule?`, `#invalid_task_id?`, `#issue_gone?`, `#permanent_rejection?`) and `Operto::RateLimitError` (with `retry_after` parsed from `Retry-After`) while keeping `"#{reason_code}: #{reason_text}"` as `#message`.
- Wrap Faraday transport failures (`Faraday::TimeoutError`, `Faraday::ConnectionFailed`, `Faraday::SSLError`) into `Operto::NetworkError` (preserving `#cause`) inside `Operto::Operation`.
- Add injectable `config.rate_limiter` (defaulting to `Operto::MemoryRateLimiter` at 50 requests / 2 minutes, raising `Operto::ThrottledError`) and configurable `config.timeout` (default 20s).

## 0.5.0 - 2026-12-04

- `Tasks::Update` accepts `completed` (`true`/`false` → `Completed` `1`/`0`) and `completed_at` (`CompleteConfirmedDate`).
- `Tasks::Index`, `Tasks::Show`, `Tasks::Create` and `Tasks::Update` return `min_minutes` and `max_minutes`, Operto's time to complete in whole minutes, or `nil` when Operto has none.

## 0.4.2 - 2026-10-20

- The default `base_url` is now `https://apiv1.teams.operto.com/`, the new Operto Teams Partner API host. Paths there have no `/api/v1` prefix, so a host that sets its own `base_url` must drop it too.

## 0.4.1 - 2026-10-14

- `Tasks::Index`, `Tasks::Show`, `Tasks::Create` and `Tasks::Update` read an out-of-range start or due time (such as `100:100`) as the date with no time instead of failing with `ArgumentError`.

## 0.4.0 - 2026-10-12

- When Operto rejects the access token (a `401` or an `auth_token_expired` response), the client clears the token store, renews the token and replays the request once.
- A host token store's `clear` must retire the token so the next `active` returns `nil`.
- Retry only idempotent requests, and only on `502`, `503` and `504`. `POST` and `PATCH` requests and `429` responses are no longer retried.
- `Homes::Index` and `Staff::Index` keep an unparseable create date as the raw value instead of failing with `Date::Error`.

## 0.3.0 - 2026-09-27

- `Tasks::Index` returns the whole task: rule, booking, name, description, start and due times, and the active and completion flags.
- Add `Tasks::Show` for one task. A missing task fails with `Operto::NotFoundError`.
- `Tasks::Update` sends only the attributes it gets, so a description-only update keeps the name, schedule and rule.

## 0.2.0 - 2026-08-17

- Add RBS type signatures for the public API.
- Add RubyGems project, changelog, and license metadata.
- Package the README, changelog, and license with the gem.
- Bound runtime dependencies to the supported major versions.

## 0.1.0 - 2026-07-23

- Initial release of the Operto Teams API client, including the default in-memory token store.
