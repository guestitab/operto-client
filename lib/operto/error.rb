module Operto
  class Error < StandardError; end

  # Raised by operations for malformed arguments before any network call.
  class ArgumentError < Error; end

  # Raised when Operto answers a single-record read with nothing.
  class NotFoundError < Error; end

  # Raised when an HTTP call fails at the transport layer (timeout, connection refused, SSL).
  class NetworkError < Error; end

  # The limiter blocked this attempt before sending it. Login or an earlier
  # attempt of the same request may already have reached Operto.
  class ThrottledError < Error
    attr_reader :key, :threshold, :interval, :retry_after

    def initialize(key:, threshold:, interval:, retry_after:)
      @key = key
      @threshold = threshold
      @interval = interval
      @retry_after = retry_after

      super("Rate limit exceeded for #{key}")
    end
  end
end
