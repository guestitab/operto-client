module Operto
  class RateLimiterMiddleware < Faraday::Middleware
    def on_request(_env)
      limiter = Operto.config.rate_limiter
      return if limiter.nil?

      limiter.throttle!(key: options[:key], threshold: options[:threshold], interval: options[:interval])
    end
  end

  Faraday::Request.register_middleware(operto_rate_limiter: RateLimiterMiddleware)
end
