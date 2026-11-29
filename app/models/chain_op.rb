class ChainOp < ApplicationRecord
  KINDS = %w[mint anchor].freeze
  STATUSES = %w[pending confirmed failed].freeze

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
end
