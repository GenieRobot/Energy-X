class Run < ApplicationRecord
  has_many :ticks, dependent: :delete_all

  validates :slug, inclusion: { in: %w[demo] }
end
