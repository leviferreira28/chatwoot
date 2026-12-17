# The web app manifest with the app icon set in Super Admin › Tela de login (KzNet); the
# static /manifest.json stays for installations without one
class KzManifestsController < ActionController::Base
  def show
    manifest = JSON.parse(Rails.public_path.join('manifest.json').read)
    manifest.merge!(app_identity)
    render json: manifest
  end

  private

  def app_identity
    name = GlobalConfig.get_value('INSTALLATION_NAME').presence || 'KzChat'
    icon = LoginAppearance.public_payload[:app_icon_url]
    identity = { 'name' => name, 'short_name' => name }
    return identity if icon.blank?

    identity.merge('icons' => %w[192x192 512x512].map { |size| { 'src' => icon, 'sizes' => size, 'type' => 'image/png' } })
  end
end
