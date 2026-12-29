module Operto
  # #call returns a Result, wrapping transport failures in NetworkError with
  # the original cause. #call! raises the failure or returns the Success unchanged.
  module Operation
    TRANSPORT_ERRORS = [Faraday::TimeoutError, Faraday::ConnectionFailed, Faraday::SSLError].freeze

    def self.included(base)
      base.include Dry::Monads[:result]
      base.prepend(Call)
    end

    module Call
      def call(*, **, &)
        super
      rescue *TRANSPORT_ERRORS => e
        Failure(wrap_network_error(e))
      rescue StandardError => e
        Failure(e)
      end

      private

      def wrap_network_error(error)
        raise Operto::NetworkError, error.message
      rescue Operto::NetworkError => e
        e
      end
    end

    def call!(...)
      result = call(...)
      raise result.failure if result.failure?

      result
    end

    private

    def argument!(**attrs)
      key, reason = attrs.first
      raise Operto::ArgumentError, "#{key}: #{reason}"
    end
  end
end
