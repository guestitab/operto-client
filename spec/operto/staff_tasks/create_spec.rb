RSpec.describe Operto::StaffTasks::Create do
  subject(:result) { described_class.new.call(task_id:, staff_id:, property_id:) }

  let(:task_id) { '44683131' }
  let(:staff_id) { '41295' }
  let(:property_id) { '110784' }

  context 'with valid arguments', vcr: { cassette_name: 'staff_tasks/create' } do
    it { expect(result.value!).to eq(staff_task_id: 123_456) }
  end

  context 'with an assignment in the Data envelope' do
    let(:assignment) { { StaffTaskID: 72_157, TaskID: 44_683_131, StaffID: 41_295, PropertyID: 110_784, AlreadyAssigned: 1 } }

    before do
      stub_request(:post, 'https://apiv1.teams.operto.com/stafftasks')
        .to_return(
          body: { code: 200, message: 'success', Data: assignment }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it 'recovers the existing assignment ID' do
      expect(result.value!).to eq(staff_task_id: 72_157)
    end

    context 'without the assignment ID' do
      let(:assignment) { super().except(:StaffTaskID) }

      it 'refuses to report an unidentifiable assignment as created' do
        expect(result.failure).to be_a(Operto::Error).and have_attributes(message: /staff task ID/)
      end
    end

    context 'with a different staff member' do
      let(:assignment) { super().merge(StaffID: 99) }

      it 'refuses to return another assignment for the task' do
        expect(result.failure).to be_a(Operto::Error).and have_attributes(message: /different StaffID/)
      end
    end
  end

  context 'when a required argument is missing' do
    let(:task_id) { nil }

    it { expect(result.failure).to be_a(Operto::ArgumentError) }
  end

  context 'when Operto returns an error' do
    before do
      stub_request(:post, 'https://apiv1.teams.operto.com/stafftasks')
        .to_return(
          status: 400,
          body: { ReasonCode: 400, ReasonText: 'Invalid task' }.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )
    end

    it { expect(result.failure.message).to eq('400: Invalid task') }
  end
end
