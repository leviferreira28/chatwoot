# The Settings section of the Super Admin panel: its pages under headings, for the
# overview, the sidebar and the command bar (KzNet, split from NavigationHelper)
module SuperAdmin::SettingsNavigationHelper
  # Heading each feature's page sits under in the settings list and the sidebar, in this order.
  SETTINGS_GROUPS = {
    'super_admin.navigation.settings_groups.installation' => %w[general internal smtp media_backup login_appearance],
    'super_admin.navigation.settings_groups.channels' => %w[email messenger instagram whatsapp_embedded tiktok],
    'super_admin.navigation.settings_groups.authentication' => %w[google microsoft hcaptcha],
    'super_admin.navigation.settings_groups.product' => %w[saml custom_branding captain],
    'super_admin.navigation.settings_groups.integrations' => %w[stripe linear notion slack shopify]
  }.freeze

  def settings_pages
    @settings_pages ||= begin
      features = SuperAdmin::FeaturesHelper.available_features.select do |_feature, attrs|
        attrs['config_key'].present? && attrs['enabled']
      end

      pages = [['general', { 'config_key' => 'general', 'name' => t('super_admin.settings.pages.general'), 'icon' => 'i-lucide-sliders-horizontal' }]]
      if ChatwootApp.chatwoot_cloud?
        pages << ['internal', { 'config_key' => 'internal', 'name' => t('super_admin.settings.pages.internal'),
                                'description' => t('super_admin.settings.pages.internal_description'), 'icon' => 'i-lucide-lock-keyhole' }]
      end
      pages.concat(kz_settings_pages)

      pages + features.map { |key, attrs| [key, translated_feature(key, attrs)] }
    end
  end

  # KzNet's own settings pages, which no Chatwoot feature flag lists
  def kz_settings_pages
    [
      ['smtp', { 'config_key' => 'smtp', 'name' => t('super_admin.smtp.title'), 'description' => t('super_admin.smtp.description'),
                 'icon' => 'i-lucide-mail-check', 'url' => super_admin_smtp_setting_path }],
      ['media_backup', { 'config_key' => 'media_backup', 'name' => t('super_admin.media_backup.title'),
                         'description' => t('super_admin.media_backup.description'),
                         'icon' => 'i-lucide-hard-drive-upload', 'url' => super_admin_media_backup_setting_path }],
      ['login_appearance', { 'config_key' => 'login_appearance', 'name' => t('super_admin.login_appearance.title'),
                             'description' => t('super_admin.login_appearance.description'),
                             'icon' => 'i-lucide-log-in', 'url' => super_admin_login_appearance_path }],
      ['hcaptcha', { 'config_key' => 'hcaptcha', 'name' => t('super_admin.settings.pages.hcaptcha'),
                     'description' => t('super_admin.settings.pages.hcaptcha_description'), 'icon' => 'i-lucide-shield-check' }]
    ]
  end

  # The settings pages under their headings, in the order of SETTINGS_GROUPS; a page in no
  # group (a new feature) goes with the integrations, so it never drops out of the list
  def grouped_settings_pages
    pages_by_key = settings_pages.to_h
    leftovers = pages_by_key.except(*SETTINGS_GROUPS.values.flatten)
    SETTINGS_GROUPS.filter_map do |group_key, keys|
      pages = pages_by_key.slice(*keys)
      pages = pages.merge(leftovers) if group_key == SETTINGS_GROUPS.keys.last
      [t(group_key), pages.to_a] if pages.any?
    end
  end

  def settings_page_url(attrs)
    attrs['url'] || super_admin_app_config_path(config: attrs['config_key'])
  end

  # Feature names and descriptions come in English from features.yml; the panel shows them in its language
  def translated_feature(key, attrs)
    attrs.merge(
      'name' => t("super_admin.feature_list.#{key}.name", default: attrs['name']),
      'description' => t("super_admin.feature_list.#{key}.description", default: attrs['description'].to_s)
    )
  end

  def settings_nav_items(current_config = nil)
    overview = { label: t('super_admin.navigation.overview'), url: super_admin_settings_path, icon: 'i-lucide-layout-grid',
                 active: controller_name == 'settings' }

    [overview] + grouped_settings_pages.flat_map do |group, pages|
      pages.map do |_feature_key, attrs|
        { label: attrs['name'], url: settings_page_url(attrs), group: group, icon: attrs['icon'], active: attrs['config_key'] == current_config }
      end
    end
  end
end
