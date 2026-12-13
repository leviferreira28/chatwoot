json.payload do
  json.array! @conversation_returns do |conversation_return|
    json.id conversation_return.id
    json.kind conversation_return.kind
    json.reason conversation_return.reason
    json.user_id conversation_return.user_id
    json.user_name conversation_return.user&.available_name
    json.returned_by_name conversation_return.returned_by&.available_name
    json.conversation_id conversation_return.conversation&.display_id
    json.team_name conversation_return.team&.name
    json.created_at conversation_return.created_at.to_i
  end
end
