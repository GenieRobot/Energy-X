class PackOrder < ApplicationRecord
  KINDS = %w[you crowd].freeze

  belongs_to :provider_operation, optional: true

  validates :kind, inclusion: { in: KINDS }
end
