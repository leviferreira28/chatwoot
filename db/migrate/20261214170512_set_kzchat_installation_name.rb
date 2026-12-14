# KzNet: the installation is called KzChat (dashboard title, e-mails, texts that adapt to the
# installation name). Only a value still at the Chatwoot default changes.
class SetKzchatInstallationName < ActiveRecord::Migration[7.1]
  NAMES = %w[INSTALLATION_NAME BRAND_NAME].freeze

  def up
    InstallationConfig.where(name: NAMES).find_each do |config|
      next unless config.value == 'Chatwoot'

      config.value = 'KzChat'
      config.save!
    end
  end

  def down
    # The previous name stays recoverable from the backup taken before the deploy
  end
end
