class AllowOpenMeteoProvider < ActiveRecord::Migration[8.1]
  def up
    remove_check_constraint :provider_operations, name: "provider_operations_provider"
    add_check_constraint :provider_operations, "provider IN ('boc', 'jinius', 'nokia', 'open_meteo')", name: "provider_operations_provider"
  end

  def down
    remove_check_constraint :provider_operations, name: "provider_operations_provider"
    add_check_constraint :provider_operations, "provider IN ('boc', 'jinius', 'nokia')", name: "provider_operations_provider"
  end
end
