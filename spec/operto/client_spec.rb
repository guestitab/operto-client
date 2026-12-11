RSpec.describe Operto::Client do
  describe '.connection' do
    subject(:response) { described_class.connection.get('tasks/1') }

    let(:url) { 'https://apiv1.teams.operto.com/tasks/1' }
    let(:json) { { 'Content-Type' => 'application/json' } }
    let(:expired) { { ReasonCode: 401, ReasonText: 'api.response.error.auth_token_expired' }.to_json }
    let(:found) { { status: 200, body: { data: [] }.to_json, headers: json } }

    before do
      stub_request(:post, 'https://apiv1.teams.operto.com/oauth/login').to_return(
        status: 201,
        body: { Access_Token: { token: 'renewed-token', Expiry: '3600' }, Refresh_Token: { token: 'refresh-token', Expiry: '86400' } }.to_json,
        headers: json
      )
    end

    context 'when Operto rejects the token' do
      before { stub_request(:get, url).to_return({ status: 401, body: expired, headers: json }, found) }

      it 'renews the token and replays the request once' do
        expect(response.status).to eq(200)
        expect(WebMock).to have_requested(:get, url).with(headers: { 'Authorization' => 'VRS test-access-token' }).once
        expect(WebMock).to have_requested(:get, url).with(headers: { 'Authorization' => 'VRS renewed-token' }).once
      end

      context 'with the renewed token rejected too' do
        before { stub_request(:get, url).to_return(status: 401, body: expired, headers: json) }

        it 'returns the rejection after one replay' do
          expect(response.status).to eq(401)
          expect(WebMock).to have_requested(:get, url).twice
        end
      end

      context 'with a POST' do
        subject(:response) { described_class.connection.post('tasks', { TaskName: 'Deep clean' }) }

        before { stub_request(:post, 'https://apiv1.teams.operto.com/tasks').to_return({ status: 401, body: expired, headers: json }, found) }

        it 'replays the same body with the renewed token' do
          expect(response.status).to eq(200)
          expect(WebMock).to have_requested(:post, 'https://apiv1.teams.operto.com/tasks')
            .with(body: { TaskName: 'Deep clean' }.to_json, headers: { 'Authorization' => 'VRS renewed-token' }).once
        end
      end
    end

    context 'when the envelope reports an expired token' do
      before { stub_request(:get, url).to_return({ status: 200, body: expired, headers: json }, found) }

      it 'renews the token and replays the request once' do
        expect(response.body).to eq(data: [])
        expect(WebMock).to have_requested(:get, url).with(headers: { 'Authorization' => 'VRS renewed-token' }).once
      end
    end

    context 'when Operto limits the rate' do
      before { stub_request(:get, url).to_return(status: 429, body: '{}', headers: json) }

      it 'does not retry' do
        expect(response.status).to eq(429)
        expect(WebMock).to have_requested(:get, url).once
      end
    end

    context 'with a gateway error' do
      before do
        stub_const('Operto::Client::RETRY_OPTIONS', described_class::RETRY_OPTIONS.merge(interval: 0))
        stub_request(:get, url).to_return({ status: 503 }, found)
      end

      it 'retries the read' do
        expect(response.status).to eq(200)
        expect(WebMock).to have_requested(:get, url).twice
      end
    end

    context 'with an SSL error on a read' do
      before do
        stub_const('Operto::Client::RETRY_OPTIONS', described_class::RETRY_OPTIONS.merge(interval: 0))
        stub_request(:get, url).to_raise(Faraday::SSLError.new('SSL_connect reset')).then.to_return(found)
      end

      it 'retries the read' do
        expect(response.status).to eq(200)
        expect(WebMock).to have_requested(:get, url).twice
      end
    end

    context 'with a gateway error on a POST' do
      subject(:response) { described_class.connection.post('tasks', { TaskName: 'Deep clean' }) }

      before do
        stub_const('Operto::Client::RETRY_OPTIONS', described_class::RETRY_OPTIONS.merge(interval: 0))
        stub_request(:post, 'https://apiv1.teams.operto.com/tasks').to_return(status: 503)
      end

      it 'does not retry' do
        expect(response.status).to eq(503)
        expect(WebMock).to have_requested(:post, 'https://apiv1.teams.operto.com/tasks').once
      end
    end

    context 'when the rate limiter blocks a request' do
      before do
        stub_const('Operto::Client::RATE_LIMIT_THRESHOLD', 1)
        stub_request(:get, url).to_return(found)
      end

      it 'raises Operto::ThrottledError before sending the second request' do
        expect(described_class.connection.get('tasks/1').status).to eq(200)
        expect { described_class.connection.get('tasks/1') }.to raise_error(Operto::ThrottledError)
        expect(WebMock).to have_requested(:get, url).once
      end

      it 'skips limiting when rate_limiter is nil' do
        Operto.config.rate_limiter = nil

        2.times { expect(described_class.connection.get('tasks/1').status).to eq(200) }
        expect(WebMock).to have_requested(:get, url).twice
      end
    end
  end

  describe '.handle_response' do
    let(:json) { { 'Content-Type' => 'application/json' } }

    it 'returns Operto::ApiError with reason details for standard rejections' do
      stub_request(:get, 'https://apiv1.teams.operto.com/tasks/1')
        .to_return(status: 400, body: { ReasonCode: 400, ReasonText: 'api.response.error.duplicate_task' }.to_json, headers: json)

      result = described_class.handle_response(described_class.connection.get('tasks/1'))
      expect(result).to be_failure
      expect(result.failure).to be_a(Operto::ApiError).and have_attributes(
        status: 400,
        reason_code: '400',
        reason_text: 'api.response.error.duplicate_task',
        duplicate_task?: true,
        message: '400: api.response.error.duplicate_task'
      )
    end

    it 'returns Operto::RateLimitError with retry_after on 429 responses' do
      stub_request(:get, 'https://apiv1.teams.operto.com/tasks/1')
        .to_return(status: 429, body: { ReasonCode: 429, ReasonText: 'api.response.error.limit_exhaust' }.to_json, headers: json.merge('Retry-After' => '120'))

      result = described_class.handle_response(described_class.connection.get('tasks/1'))
      expect(result.failure).to be_a(Operto::RateLimitError).and have_attributes(
        status: 429,
        retry_after: 120,
        rate_limited?: true
      )
    end

    it 'returns Operto::RateLimitError for 200 envelope rate limits' do
      stub_request(:get, 'https://apiv1.teams.operto.com/tasks/1')
        .to_return(status: 200, body: { ReasonCode: 429, ReasonText: 'api.response.error.limit_exhaust' }.to_json, headers: json)

      result = described_class.handle_response(described_class.connection.get('tasks/1'))
      expect(result.failure).to be_a(Operto::RateLimitError).and have_attributes(retry_after: nil, rate_limited?: true)
    end
  end

  describe Operto::Operation do
    before { stub_const('Operto::Client::RETRY_OPTIONS', Operto::Client::RETRY_OPTIONS.merge(max: 0)) }

    it 'wraps Faraday connection errors in Operto::NetworkError with cause' do
      stub_request(:get, %r{\Ahttps://apiv1\.teams\.operto\.com/tasks}).to_timeout

      result = Operto::Tasks::Index.new.call(attributes: { task_rule_id: '20574' })
      expect(result).to be_failure
      expect(result.failure).to be_a(Operto::NetworkError)
      expect(result.failure.cause).to be_a(Faraday::ConnectionFailed)
    end

    it 'wraps Faraday timeout errors in Operto::NetworkError with cause' do
      stub_request(:get, %r{\Ahttps://apiv1\.teams\.operto\.com/tasks}).to_raise(Faraday::TimeoutError.new('execution expired'))

      result = Operto::Tasks::Index.new.call(attributes: { task_rule_id: '20574' })
      expect(result).to be_failure
      expect(result.failure).to be_a(Operto::NetworkError)
      expect(result.failure.cause).to be_a(Faraday::TimeoutError)
    end
  end
end
