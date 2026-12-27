RSpec.describe Operto::ApiError do
  subject(:error) { described_class.new(response, reason_code:, reason_text:) }

  let(:status) { 400 }
  let(:response) { instance_double(Faraday::Response, status:) }
  let(:reason_code) { 400 }
  let(:reason_text) { 'api.response.error.duplicate_task' }

  it 'keeps the legacy message format and exposes structured fields' do
    expect(error).to have_attributes(
      message: '400: api.response.error.duplicate_task',
      status: 400,
      reason_code: '400',
      reason_text: 'api.response.error.duplicate_task',
      duplicate_task?: true,
      invalid_property_id?: false,
      invalid_task_rule?: false,
      invalid_task_id?: false,
      issue_gone?: false,
      rate_limited?: false,
      permanent_rejection?: true
    )
    expect(error).to be_a(Operto::Error)
  end

  it 'classifies an invalid property ID as a permanent rejection' do
    error = described_class.new(reason_code: 422, reason_text: 'api.response.error.invalid_property_id')

    expect(error).to have_attributes(invalid_property_id?: true, permanent_rejection?: true)
  end

  it 'keeps server errors retryable without blaming the property' do
    error = described_class.new(reason_code: 500, reason_text: 'Internal Server Error')

    expect(error).to have_attributes(invalid_property_id?: false, permanent_rejection?: false)
  end

  it 'recognizes invalid_task_rule, invalid_task_id, and issue_gone reasons' do
    expect(described_class.new(reason_code: 422, reason_text: 'api.response.error.invalid_task_rule')).to have_attributes(
      invalid_task_rule?: true,
      invalid_property_id?: false,
      permanent_rejection?: true
    )
    expect(described_class.new(reason_code: 404, reason_text: 'api.response.error.invalid_task_id')).to have_attributes(
      invalid_task_id?: true,
      permanent_rejection?: true
    )
    expect(described_class.new(reason_code: 400, reason_text: 'api.response.error.invalid_issue')).to have_attributes(
      issue_gone?: true,
      permanent_rejection?: true
    )
    expect(described_class.new(reason_code: 400, reason_text: 'api.response.error.invalid_issue_id')).to have_attributes(
      issue_gone?: true,
      permanent_rejection?: true
    )
  end

  describe Operto::RateLimitError do
    subject(:rate_limit_error) { described_class.new(response, retry_after: 90) }

    let(:status) { 429 }

    it 'inherits from ApiError and marks rate_limited?' do
      expect(rate_limit_error).to be_a(Operto::ApiError).and be_a(Operto::Error)
      expect(rate_limit_error).to have_attributes(
        status: 429,
        reason_code: '429',
        reason_text: 'api.response.error.limit_exhaust',
        retry_after: 90,
        rate_limited?: true,
        permanent_rejection?: false
      )
    end
  end
end
