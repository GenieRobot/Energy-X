class AuditRecord < ApplicationRecord
  # The data model names a column `hash`, which collides with Object#hash that Active Record
  # relies on. Its reader is not generated: read it with record[:hash]. Writing (hash: ...),
  # where(hash: ...) and pluck(:hash) work as usual.
  def self.instance_method_already_implemented?(method_name)
    method_name.to_s == "hash" || super
  end
end
