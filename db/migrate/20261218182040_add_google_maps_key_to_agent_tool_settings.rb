class AddGoogleMapsKeyToAgentToolSettings < ActiveRecord::Migration[7.1]
  def change
    add_column :agent_tool_settings, :google_maps_api_key, :text
  end
end
