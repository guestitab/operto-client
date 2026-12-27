# Repository Guidelines

`operto` is a host-agnostic Ruby client for the Operto Teams API, extracted from the Guestit core app. It has no
Rails dependency; the host supplies credentials via `Operto.configure`. Token storage and rate limiting default
to in-memory implementations. See the [configuration guide](README.md#configuration) for host overrides.

## Structure

- `lib/operto/client.rb` is the single HTTP gateway (Faraday connection, retry, response envelope).
  `lib/operto/authorization.rb` is the auth middleware: it signs each request, renews a rejected token and replays
  once, even for POST. `lib/operto/operation.rb` is the monadic base (`#call` returns a Result; `#call!` raises
  on failure but still returns a `Success`, so use `.value!` to extract its value).
- One operation per file in `lib/operto/<resource>/<action>.rb`, namespaced `Operto::<Resource>::<Action>`. The
  public API is declared in `sig/operto.rbs`.

## Commands

- `bundle exec rake` runs the specs (offline, VCR-backed) and rubocop. `bundle exec rubocop -A` autocorrects: review
  every change.

## Coding style

- Avoid multi-line method chains under 160 characters.
- Operations: `Operto::<Resource>::<Action>`, `include Operto::Operation`, `def call(...)`,
  return `Dry::Monads::Result`, invoke with a fresh instance (`Op.new.call(...)` / `Op.new.call!(...)`).
- Validate arguments up front with `argument!` (e.g. `argument! task_id: :required`) before any network call.
- Keep all HTTP and response normalization in `Operto::Client` and the operations; never leak
  Operto's wire keys (`PropertyID`, `TaskRuleID`, …) past the operation boundary.
- No `Rails`, `Time.zone` aside, or app constants: the gem stays framework-free (host injects config).

## Testing

- Stack: RSpec + VCR + WebMock. Specs run offline against recorded cassettes in `spec/fixtures/cassettes`.
- [spec_helper](spec/spec_helper.rb) sets UTC and seeds a valid fake token before each example. Clear the
  store to test login or seed an expired token with a valid refresh token to test refresh.
- Use WebMock for transport failures and [client specs](spec/operto/client_spec.rb) for retry changes. Distinguish
  authorization replay from transport retries: an expired-token POST replays once, a 503 POST does not.
- Recording uses the live account and requires approval. Scrub secrets and personal data manually; VCR has no
  credential filters here.
- Mirror the source tree: `spec/operto/<resource>/<action>_spec.rb`.

## Commits and pull requests

- Commits: short, imperative subject with a conventional prefix: `feat:`, `fix:`, `chore:`,
  `dev:`, `misc:`, `test:`, `docs:`. Use scoped subjects when useful (e.g., `feat(tasks): …`).
- PR titles and bodies follow the `coexist` skill (github.com/Paul-Bob/coexist). `bundle exec rake` passes before review.
