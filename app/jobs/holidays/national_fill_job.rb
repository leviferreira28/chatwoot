# Daily: keeps the national holidays of the current and the next year in the accounts
# that fill them automatically, so a new year is ready before it starts
class Holidays::NationalFillJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform
    Account.where(auto_fill_enabled).find_each do |account|
      Holidays::NationalFillService.new(account: account).perform
    end
  end

  private

  def auto_fill_enabled
    setting = Arel::Nodes::InfixOperation.new('->>', Account.arel_table[:settings], Arel::Nodes.build_quoted('auto_national_holidays'))
    setting.eq('true')
  end
end
