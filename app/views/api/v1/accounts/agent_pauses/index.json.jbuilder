json.payload do
  json.array! @agent_pauses do |agent_pause|
    json.partial! 'api/v1/models/agent_pause', formats: [:json], resource: agent_pause
  end
end
