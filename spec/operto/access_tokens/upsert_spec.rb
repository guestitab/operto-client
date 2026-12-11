RSpec.describe Operto::AccessTokens::Upsert do
  subject(:result) { described_class.new.call }

  let(:store) { Operto.config.token_store }

  context 'when a valid token already exists' do
    it 'returns it without a request' do
      expect(result.value!.access_token).to eq('test-access-token')
    end
  end

  context 'when the token is expired but refreshable', vcr: { cassette_name: 'access_tokens/upsert/with_refresh_token' } do
    before do
      store.save(access_token: 'expired-token', expires_at: Time.now - 3600,
                 refresh_token: 'refresh-token', refresh_expires_at: Time.now + 3600)
    end

    it 'refreshes and stores a new access token' do
      expect(result.value!.access_token).to be_a(String)
      expect(store.active.access_token).not_to eq('expired-token')
    end
  end

  context 'when refreshing the token fails' do
    let(:json) { { 'Content-Type' => 'application/json' } }
    let(:refresh_url) { 'https://apiv1.teams.operto.com/oauth/refresh' }
    let(:login_url) { 'https://apiv1.teams.operto.com/oauth/login' }

    before do
      stub_const('Operto::Client::RETRY_OPTIONS', Operto::Client::RETRY_OPTIONS.merge(interval: 0))
      store.save(
        access_token: 'expired-token',
        expires_at: Time.now - 3600,
        refresh_token: 'refresh-token',
        refresh_expires_at: Time.now + 3600
      )
      stub_request(:post, login_url).to_return(
        status: 201,
        body: { Access_Token: { token: 'new-token', Expiry: '3600' }, Refresh_Token: { token: 'new-refresh', Expiry: '86400' } }.to_json,
        headers: json
      )
    end

    context 'when Operto limits the rate on refresh' do
      before do
        stub_request(:get, refresh_url).to_return(
          status: 429,
          body: { ReasonCode: 429, ReasonText: 'api.response.error.limit_exhaust' }.to_json,
          headers: json.merge('Retry-After' => '90')
        )
      end

      it 'returns RateLimitError without falling back to oauth/login' do
        expect(result).to be_failure
        expect(result.failure).to be_a(Operto::RateLimitError).and have_attributes(retry_after: 90)
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end

    context 'when Operto returns 503 on refresh' do
      before do
        stub_request(:get, refresh_url).to_return(status: 503, body: '{}', headers: json)
      end

      it 'returns ApiError without falling back to oauth/login' do
        expect(result).to be_failure
        expect(result.failure).to be_a(Operto::ApiError).and have_attributes(status: 503)
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end

    context 'when Operto returns a 200 envelope error with ReasonCode 500 on refresh' do
      before do
        stub_request(:get, refresh_url).to_return(
          status: 200,
          body: { ReasonCode: 500, ReasonText: 'api.response.error.internal' }.to_json,
          headers: json
        )
      end

      it 'returns ApiError without falling back to oauth/login' do
        expect(result).to be_failure
        expect(result.failure).to be_a(Operto::ApiError).and have_attributes(reason_code: '500')
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end

    context 'when Operto rejects the refresh token with 401' do
      before do
        stub_request(:get, refresh_url).to_return(
          status: 401,
          body: { ReasonCode: 401, ReasonText: 'api.response.error.auth_token_expired' }.to_json,
          headers: json
        )
      end

      it 'falls back to oauth/login and stores the new token' do
        expect(result).to be_success
        expect(result.value!.access_token).to eq('new-token')
        expect(WebMock).to have_requested(:post, login_url).once
      end
    end
  end

  context 'when the token is expired and not refreshable', vcr: { cassette_name: 'access_tokens/upsert' } do
    before do
      store.save(access_token: 'expired-token', expires_at: Time.now - 3600,
                 refresh_token: 'expired-refresh', refresh_expires_at: Time.now - 3600)
    end

    it 'logs in and stores a new access token' do
      expect(result.value!.access_token).to be_a(String)
    end
  end

  context 'when no token exists', vcr: { cassette_name: 'access_tokens/upsert' } do
    before { store.clear }

    it 'logs in and stores a token' do
      expect(result.value!.access_token).to be_a(String)
      expect(store.active).not_to be_nil
    end
  end
end
