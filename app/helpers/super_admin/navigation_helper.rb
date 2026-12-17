module SuperAdmin::NavigationHelper
  NAV_ICONS = {
    'accounts' => 'i-lucide-building-2',
    'users' => 'i-lucide-users',
    'agent_bots' => 'i-lucide-bot',
    'platform_apps' => 'i-lucide-blocks',
    'meta_apps' => 'i-lucide-message-circle',
    'credentials' => 'i-lucide-key-round',
    'platform_banners' => 'i-lucide-megaphone'
  }.freeze

  # Routed resources that are reached from other pages instead of the navigation.
  # kz_plans has no Administrate dashboard: its link is added by hand in primary_nav_items
  HIDDEN_RESOURCES = %w[dashboard access_tokens installation_configs kz_plans].freeze

  # Always in the tab bar on small screens; on phones the others sit behind "More".
  PINNED_RESOURCES = %w[accounts users].freeze

  # Names short enough to sit under an icon in that tab bar.
  TAB_LABELS = {
    'agent_bots' => 'super_admin.navigation.tabs.agent_bots',
    'platform_apps' => 'super_admin.navigation.tabs.platform_apps',
    'meta_apps' => 'super_admin.navigation.tabs.meta_apps',
    'credentials' => 'super_admin.navigation.tabs.credentials',
    'platform_banners' => 'super_admin.navigation.tabs.platform_banners'
  }.freeze

  # Settings pages with their own controller, by the settings entry they stand for
  SETTINGS_PAGE_CONFIGS = {
    'smtp_settings' => 'smtp', 'media_backup_settings' => 'media_backup', 'login_appearances' => 'login_appearance'
  }.freeze

  def settings_open?
    params[:controller].in? %w[super_admin/settings super_admin/app_configs super_admin/smtp_settings super_admin/media_backup_settings
                               super_admin/login_appearances]
  end

  def monitor_open?
    controller_name.in? %w[instance_statuses user_diagnostics]
  end

  def primary_nav_items
    instance = t('super_admin.navigation.groups.instance')
    [
      { label: t('super_admin.navigation.dashboard'), url: super_admin_root_path, icon: 'i-lucide-layout-dashboard',
        active: current_page?(super_admin_root_path), pinned: true },
      *resource_nav_items,
      { label: t('super_admin.kz_plans.title'), url: super_admin_kz_plans_path, icon: 'i-lucide-badge-dollar-sign',
        active: controller_name == 'kz_plans', group: t('super_admin.navigation.groups.manage') },
      { label: t('super_admin.navigation.settings'), url: super_admin_settings_path, icon: 'i-lucide-settings', active: settings_open?,
        pinned: true, group: instance },
      { label: t('super_admin.navigation.monitor'), url: super_admin_instance_status_path, icon: 'i-lucide-activity', active: monitor_open?,
        group: instance }
    ]
  end

  # Settings and Monitor swap the sidebar for their own links; nil on every other page.
  def section_nav
    if settings_open?
      current_config = controller_name == 'app_configs' ? params[:config] || 'general' : SETTINGS_PAGE_CONFIGS[controller_name]
      { label: t('super_admin.navigation.settings'), items: settings_nav_items(current_config) }
    elsif monitor_open?
      { label: t('super_admin.navigation.monitor'), items: monitor_nav_items }
    end
  end

  def monitor_nav_items
    [
      { label: t('super_admin.navigation.instance_health'), url: super_admin_instance_status_path, icon: 'i-lucide-heart-pulse',
        active: controller_name == 'instance_statuses' },
      { label: t('super_admin.navigation.user_diagnostics'), url: super_admin_user_diagnostics_path, icon: 'i-lucide-stethoscope',
        active: controller_name == 'user_diagnostics' },
      { label: t('super_admin.navigation.sidekiq_dashboard'), url: sidekiq_web_path, icon: 'i-lucide-layers', external: true }
    ]
  end

  def nav_resources
    Administrate::Namespace.new(namespace).resources_with_index_route.reject do |resource|
      HIDDEN_RESOURCES.include?(resource) || (resource == 'platform_banners' && !ChatwootApp.chatwoot_cloud?)
    end
  end

  # superadmin.js keeps the tab last opened on a page in this cookie, so the page renders with that tab open.
  def active_tab(tabs)
    path, key = cookies[:super_admin_tab].to_s.split('#', 2)
    path == request.path && tabs.any? { |tab| tab[:key] == key } ? key : tabs.first[:key]
  end

  private

  def resource_nav_items
    nav_resources.map do |resource|
      tab_label_key = TAB_LABELS[resource]
      { label: display_resource_name(resource), tab_label: (t(tab_label_key) if tab_label_key), url: resource_index_route(resource),
        icon: NAV_ICONS[resource], active: nav_link_state(resource) == :active,
        pinned: PINNED_RESOURCES.include?(resource), group: t('super_admin.navigation.groups.manage') }
    end
  end
end
