module Operto
  # Injected by the host app (see the Operto.configure initializer): the API
  # credentials, a cache, and a token store. Keeping these out of the gem is
  # what makes it host-agnostic.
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
