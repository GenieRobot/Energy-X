class Contribution < ApplicationRecord
  KINDS = %w[you citizen company institution].freeze

  belongs_to :project
  belongs_to :provider_operation, optional: true

  validates :kind, inclusion: { in: KINDS }
end
