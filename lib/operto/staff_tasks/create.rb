module Operto
  module StaffTasks
    class Create
      include Operto::Operation

      # @rbs (task_id: ::String, staff_id: ::String, property_id: ::String) -> Dry::Monads::Result[::Hash[::Symbol, untyped]]
      def call(task_id:, staff_id:, property_id:)
        validate_arguments!(task_id, staff_id, property_id)

        attributes = request_attributes(task_id, staff_id, property_id)
        response = Operto::Client.connection.post('stafftasks', attributes)
        Operto::Client.handle_response(response) { |body| assignment(body.fetch(:Data, body), attributes) }
      end

      private

      def assignment(data, attributes)
        raise Operto::Error, 'Operto did not return a staff task ID' unless data.is_a?(Hash) && data[:StaffTaskID].to_s.match?(/\A[1-9]\d*\z/)

        attributes.each do |key, value|
          raise Operto::Error, "Operto returned an assignment for a different #{key}" if data.key?(key) && data[key].to_s != value
        end

        { staff_task_id: data[:StaffTaskID] }
      end

      def validate_arguments!(task_id, staff_id, property_id)
        argument! task_id: :required if task_id.blank?
        argument! staff_id: :required if staff_id.blank?
        argument! property_id: :required if property_id.blank?
      end

      def request_attributes(task_id, staff_id, property_id)
        {
          TaskID: task_id,
          StaffID: staff_id,
          PropertyID: property_id
        }
      end
    end
  end
end
