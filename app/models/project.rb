class Project < ApplicationRecord
  CATEGORIES = %w[B C].freeze
  STATUSES = %w[funding live].freeze

  has_many :contributions, dependent: :restrict_with_exception

  validates :category, inclusion: { in: CATEGORIES }
  validates :status, inclusion: { in: STATUSES }
end
