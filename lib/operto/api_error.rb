module Operto
  # A rejected Operto API response (either HTTP error status or envelope
  # ReasonCode >= 300), carrying the structured code, reason text and HTTP
  # status alongside semantic rejection predicates.
  class ApiError < Error
    RATE_LIMIT_CODE = '429'.freeze
    RATE_LIMIT_REASON = 'api.response.error.limit_exhaust'.freeze

    REASONS = {
      duplicate_task: 'api.response.error.duplicate_task',
      invalid_task_id: 'api.response.error.invalid_task_id',
      invalid_task_rule: 'api.response.error.invalid_task_rule',
      invalid_issue: 'api.response.error.invalid_issue',
      invalid_issue_id: 'api.response.error.invalid_issue_id',
      invalid_property_id: 'api.response.error.invalid_property_id',
      invalid_property_booking: 'api.response.error.invalid_property_booking',
      limit_exhaust: RATE_LIMIT_REASON
    }.freeze

    ISSUE_GONE_REASONS = REASONS.values_at(:invalid_issue, :invalid_issue_id).freeze
    PERMANENT_REJECTION_REASONS = REASONS.values_at(
      :duplicate_task,
      :invalid_task_id,
      :invalid_task_rule,
      :invalid_issue,
      :invalid_issue_id,
      :invalid_property_id,
      :invalid_property_booking
    ).freeze

    attr_reader :status, :reason_code, :reason_text, :response

    def initialize(response = nil, reason_code:, reason_text:)
      @response = response
      @status = response&.status
      @reason_code = reason_code.to_s
      @reason_text = reason_text.to_s

      super("#{@reason_code}: #{@reason_text}")
    end

    def rate_limited?
      reason_code == RATE_LIMIT_CODE || reason_text == RATE_LIMIT_REASON
    end

    def duplicate_task?
      reason_text == REASONS.fetch(:duplicate_task)
    end

    def invalid_task_rule?
      reason_text == REASONS.fetch(:invalid_task_rule)
    end

    def invalid_task_id?
      reason_text == REASONS.fetch(:invalid_task_id)
    end

    def invalid_property_id?
      reason_text == REASONS.fetch(:invalid_property_id)
    end

    def issue_gone?
      ISSUE_GONE_REASONS.include?(reason_text)
    end

    def permanent_rejection?
      PERMANENT_REJECTION_REASONS.include?(reason_text)
    end
  end

  class RateLimitError < ApiError
    attr_reader :retry_after

    def initialize(response = nil, reason_code: RATE_LIMIT_CODE, reason_text: RATE_LIMIT_REASON, retry_after: nil)
      @retry_after = retry_after

      super(response, reason_code:, reason_text:)
    end
  end
end
