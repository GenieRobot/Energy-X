class CreateEnergyXTables < ActiveRecord::Migration[8.1]
  def change
    create_table :runs do |t|
      t.string :slug, null: false
      t.integer :step_index, null: false, default: 0
      t.jsonb :state, null: false, default: {}
      t.timestamps
    end
    add_index :runs, :slug, unique: true
    add_check_constraint :runs, "slug = 'demo'", name: "runs_slug_demo"

    create_table :ticks do |t|
      t.references :run, null: false, foreign_key: true, index: false
      t.integer :step, null: false
      %i[gen_wh excess_wh charge_in_wh gain_wh lights_wh packs_wh export_wh support_wh unmet_wh stored_wh].each do |column|
        t.bigint column, null: false, default: 0
      end
      t.integer :soc_pct, null: false, default: 0
      t.integer :price_eur_mwh, null: false, default: 0
      t.string :event
      t.timestamps
    end
    add_index :ticks, %i[run_id step], unique: true

    create_table :projects do |t|
      t.string :code, null: false
      t.string :slug, null: false
      t.string :name, null: false
      t.string :category, null: false
      t.string :site, null: false
      t.bigint :capacity_wh, null: false
      t.bigint :goal_cents, null: false
      t.bigint :raised_cents, null: false, default: 0
      t.integer :holders_count, null: false, default: 0
      t.string :status, null: false, default: "funding"
      t.boolean :seeded, null: false, default: false
      t.integer :token_id, null: false
      t.timestamps
    end
    add_index :projects, :slug, unique: true
    add_index :projects, :token_id, unique: true
    add_check_constraint :projects, "raised_cents <= goal_cents", name: "projects_raised_within_goal"
    add_check_constraint :projects, "category IN ('B', 'C')", name: "projects_category"
    add_check_constraint :projects, "status IN ('funding', 'live')", name: "projects_status"

    create_table :provider_operations do |t|
      t.string :provider, null: false
      t.string :action, null: false
      t.string :event_key, null: false
      t.string :mode, null: false
      t.string :status, null: false
      t.string :route, null: false
      t.integer :http_status
      t.string :reference
      t.bigint :amount_cents
      t.integer :latency_ms, null: false, default: 0
      t.string :error
      t.string :detail
      t.jsonb :response, null: false, default: {}
      t.timestamps
    end
    add_index :provider_operations, %i[provider event_key], unique: true
    add_check_constraint :provider_operations, "provider IN ('boc', 'jinius', 'nokia')", name: "provider_operations_provider"
    add_check_constraint :provider_operations, "mode IN ('live', 'simulated')", name: "provider_operations_mode"
    add_check_constraint :provider_operations,
      "status IN ('completed', 'pending', 'refused', 'unknown', 'failed')", name: "provider_operations_status"

    create_table :contributions do |t|
      t.references :project, null: false, foreign_key: true
      t.string :who, null: false
      t.string :kind, null: false
      t.bigint :amount_cents, null: false
      t.string :wallet, limit: 42, null: false
      t.references :provider_operation, foreign_key: true
      t.integer :audit_seq
      t.timestamps
    end
    add_check_constraint :contributions, "amount_cents > 0", name: "contributions_amount_positive"
    add_check_constraint :contributions, "kind IN ('you', 'citizen', 'company', 'institution')", name: "contributions_kind"

    create_table :pack_orders do |t|
      t.string :kind, null: false
      t.integer :customers, null: false
      t.string :offer_id
      t.bigint :wh_month, null: false
      t.string :lot_ref, null: false
      t.references :provider_operation, foreign_key: true
      t.timestamps
    end
    add_index :pack_orders, :lot_ref, unique: true
    add_check_constraint :pack_orders, "kind IN ('you', 'crowd')", name: "pack_orders_kind"

    create_table :audit_records do |t|
      t.integer :seq, null: false
      t.string :kind, null: false
      t.string :text, null: false
      t.integer :step, null: false
      t.string :prev_hash, limit: 64, null: false
      t.string :hash, limit: 64, null: false
      t.timestamps
    end
    add_index :audit_records, :seq, unique: true
    add_index :audit_records, :hash, unique: true

    create_table :ledger_events do |t|
      t.integer :step, null: false
      t.string :kind, null: false
      t.string :text, null: false
      t.timestamps
    end
    add_index :ledger_events, :id, order: { id: :desc }, name: "index_ledger_events_on_id_desc"

    create_table :chain_ops do |t|
      t.string :kind, null: false
      t.string :dedupe_key, null: false
      t.jsonb :payload, null: false, default: {}
      t.string :status, null: false, default: "pending"
      t.string :tx_hash
      t.integer :block_number
      t.integer :attempts, null: false, default: 0
      t.timestamps
    end
    add_index :chain_ops, :dedupe_key, unique: true
    add_check_constraint :chain_ops, "kind IN ('mint', 'anchor')", name: "chain_ops_kind"
    add_check_constraint :chain_ops, "status IN ('pending', 'confirmed', 'failed')", name: "chain_ops_status"
  end
end
