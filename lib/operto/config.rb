module Operto
  # The host supplies credentials via Operto.configure. The token store and
  # rate limiter are process-local unless the host provides shared ones.
  class Config
    attr_accessor :client_id, :secret, :token_store, :rate_limiter, :base_url, :timeout

    def initialize
      @base_url = 'https://apiv1.teams.operto.com/'.freeze
      @token_store = MemoryTokenStore.new
      @rate_limiter = MemoryRateLimiter.new
      @timeout = 20
    end
  end
end
