json.app_name @appearance.app_name
json.primary_color @appearance.primary_color
json.sidebar_background @appearance.sidebar_background
json.sidebar_text @appearance.sidebar_text
AccountAppearance::IMAGES.each do |image|
  json.set! "#{image}_url", @appearance.image_url(image)
end
