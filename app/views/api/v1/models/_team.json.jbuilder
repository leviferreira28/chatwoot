json.id resource.id
json.name resource.name
json.description resource.description
json.allow_auto_assign resource.allow_auto_assign
json.icon resource.icon
json.icon_color resource.icon_color
json.account_id resource.account_id
json.business_hours_enabled resource.business_hours_enabled
json.business_hours resource.business_hours
json.business_hours_timezone resource.business_hours_timezone
json.out_of_office_message resource.out_of_office_message
json.distribution_config resource.distribution_config
json.open_now resource.open_at?
json.is_member Current.user.is_a?(User) && Current.user.teams.include?(resource)
# The channels the team serves ("Canais do time")
json.inbox_ids resource.team_inboxes.map(&:inbox_id)
