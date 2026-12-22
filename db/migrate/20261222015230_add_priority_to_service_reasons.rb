class AddPriorityToServiceReasons < ActiveRecord::Migration[7.1]
  def change
    add_column :service_reasons, :priority, :integer
  end
end
