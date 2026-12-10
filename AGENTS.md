# Repository Guidelines

`operto` is a host-agnostic Ruby client for the Operto Teams API, extracted from the Guestit core app. It has no
Rails dependency; the host injects credentials and a token store via `Operto.configure`.

## Structure

- `lib/operto/client.rb` is the single HTTP gateway (Faraday connection, retry, response envelope).
  `lib/operto/authorization.rb` is the auth middleware: it signs each request, renews a rejected token and replays
  once. `lib/operto/operation.rb` is the monadic base (`#call` returns a Result, `#call!` unwraps/raises).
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
- Configure `Operto` in the `spec_helper` `before` hook with `Operto::MemoryTokenStore` holding a test token.
- Mirror the source tree: `spec/operto/<resource>/<action>_spec.rb`.

## Commits and pull requests

- Commits: short, imperative subject with a conventional prefix: `feat:`, `fix:`, `chore:`,
  `dev:`, `misc:`, `test:`, `docs:`. Use scoped subjects when useful (e.g., `feat(tasks): …`).
- PR titles and bodies follow the `coexist` skill (github.com/Paul-Bob/coexist). `bundle exec rake` passes before review.
