RSpec.describe Operto::MemoryRateLimiter do
  subject(:limiter) { described_class.new }

  it 'allows calls within the threshold and raises Operto::ThrottledError once exceeded' do
    2.times { limiter.throttle!(key: :operto_http_limit, threshold: 2, interval: 120) }

    expect { limiter.throttle!(key: :operto_http_limit, threshold: 2, interval: 120) }
      .to raise_error(Operto::ThrottledError) { |error|
        expect(error).to have_attributes(key: :operto_http_limit, threshold: 2, interval: 120)
        expect(error.retry_after).to be_between(0, 120)
      }
  end

  it 'resets the window after the interval elapses' do
    2.times { limiter.throttle!(key: :operto_http_limit, threshold: 2, interval: 10) }

    travel(11) do
      expect { limiter.throttle!(key: :operto_http_limit, threshold: 2, interval: 10) }.not_to raise_error
    end
  end
end
