class ProviderOperation < ApplicationRecord
  PROVIDERS = %w[boc jinius nokia open_meteo].freeze
  MODES = %w[live simulated].freeze
  STATUSES = %w[completed pending refused unknown failed].freeze

  has_many :contributions, dependent: :restrict_with_exception
  has_many :pack_orders, dependent: :restrict_with_exception

  validates :provider, inclusion: { in: PROVIDERS }
  validates :mode, inclusion: { in: MODES }
  validates :status, inclusion: { in: STATUSES }
end
