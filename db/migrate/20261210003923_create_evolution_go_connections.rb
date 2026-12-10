class CreateEvolutionGoConnections < ActiveRecord::Migration[7.1]
  def change
    create_table :evolution_go_connections do |t|
      t.references :account, null: false
      t.references :inbox, null: false, index: { unique: true }
      t.string :instance_id
      t.text :instance_token, null: false
      t.string :webhook_token, null: false, index: { unique: true }
      t.string :status, null: false, default: 'disconnected'
      t.string :phone_number
      t.datetime :connected_at
      t.timestamps
    end
  end
end
