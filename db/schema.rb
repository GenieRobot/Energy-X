# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_29_140000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "audit_records", force: :cascade do |t|
    t.integer "seq", null: false
    t.string "kind", null: false
    t.string "text", null: false
    t.integer "step", null: false
    t.string "prev_hash", limit: 64, null: false
    t.string "hash", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["hash"], name: "index_audit_records_on_hash", unique: true
    t.index ["seq"], name: "index_audit_records_on_seq", unique: true
  end

  create_table "chain_ops", force: :cascade do |t|
    t.string "kind", null: false
    t.string "dedupe_key", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.string "tx_hash"
    t.integer "block_number"
    t.integer "attempts", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["dedupe_key"], name: "index_chain_ops_on_dedupe_key", unique: true
    t.check_constraint "kind::text = ANY (ARRAY['mint'::character varying::text, 'anchor'::character varying::text])", name: "chain_ops_kind"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'confirmed'::character varying::text, 'failed'::character varying::text])", name: "chain_ops_status"
  end

  create_table "contributions", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "who", null: false
    t.string "kind", null: false
    t.bigint "amount_cents", null: false
    t.string "wallet", limit: 42, null: false
    t.bigint "provider_operation_id"
    t.integer "audit_seq"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_contributions_on_project_id"
    t.index ["provider_operation_id"], name: "index_contributions_on_provider_operation_id"
    t.check_constraint "amount_cents > 0", name: "contributions_amount_positive"
    t.check_constraint "kind::text = ANY (ARRAY['you'::character varying::text, 'citizen'::character varying::text, 'company'::character varying::text, 'institution'::character varying::text])", name: "contributions_kind"
  end

  create_table "jinius_callbacks", force: :cascade do |t|
    t.datetime "received_at", null: false
    t.string "http_method", null: false
    t.string "content_type"
    t.jsonb "headers", default: {}, null: false
    t.jsonb "query", default: {}, null: false
    t.text "body"
    t.jsonb "parsed"
    t.string "remote_ip"
    t.boolean "truncated", default: false, null: false
    t.boolean "secret_seen", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["received_at"], name: "index_jinius_callbacks_on_received_at"
  end

  create_table "ledger_events", force: :cascade do |t|
    t.integer "step", null: false
    t.string "kind", null: false
    t.string "text", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["id"], name: "index_ledger_events_on_id_desc", order: :desc
  end

  create_table "pack_orders", force: :cascade do |t|
    t.string "kind", null: false
    t.integer "customers", null: false
    t.string "offer_id"
    t.bigint "wh_month", null: false
    t.string "lot_ref", null: false
    t.bigint "provider_operation_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lot_ref"], name: "index_pack_orders_on_lot_ref", unique: true
    t.index ["provider_operation_id"], name: "index_pack_orders_on_provider_operation_id"
    t.check_constraint "kind::text = ANY (ARRAY['you'::character varying::text, 'crowd'::character varying::text])", name: "pack_orders_kind"
  end

  create_table "projects", force: :cascade do |t|
    t.string "code", null: false
    t.string "slug", null: false
    t.string "name", null: false
    t.string "category", null: false
    t.string "site", null: false
    t.bigint "capacity_wh", null: false
    t.bigint "goal_cents", null: false
    t.bigint "raised_cents", default: 0, null: false
    t.integer "holders_count", default: 0, null: false
    t.string "status", default: "funding", null: false
    t.boolean "seeded", default: false, null: false
    t.integer "token_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_projects_on_slug", unique: true
    t.index ["token_id"], name: "index_projects_on_token_id", unique: true
    t.check_constraint "category::text = ANY (ARRAY['B'::character varying::text, 'C'::character varying::text])", name: "projects_category"
    t.check_constraint "raised_cents <= goal_cents", name: "projects_raised_within_goal"
    t.check_constraint "status::text = ANY (ARRAY['funding'::character varying::text, 'live'::character varying::text])", name: "projects_status"
  end

  create_table "provider_operations", force: :cascade do |t|
    t.string "provider", null: false
    t.string "action", null: false
    t.string "event_key", null: false
    t.string "mode", null: false
    t.string "status", null: false
    t.string "route", null: false
    t.integer "http_status"
    t.string "reference"
    t.bigint "amount_cents"
    t.integer "latency_ms", default: 0, null: false
    t.string "error"
    t.string "detail"
    t.jsonb "response", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "event_key"], name: "index_provider_operations_on_provider_and_event_key", unique: true
    t.check_constraint "mode::text = ANY (ARRAY['live'::character varying::text, 'simulated'::character varying::text])", name: "provider_operations_mode"
    t.check_constraint "provider::text = ANY (ARRAY['boc'::character varying, 'jinius'::character varying, 'nokia'::character varying, 'open_meteo'::character varying]::text[])", name: "provider_operations_provider"
    t.check_constraint "status::text = ANY (ARRAY['completed'::character varying::text, 'pending'::character varying::text, 'refused'::character varying::text, 'unknown'::character varying::text, 'failed'::character varying::text])", name: "provider_operations_status"
  end

  create_table "runs", force: :cascade do |t|
    t.string "slug", null: false
    t.integer "step_index", default: 0, null: false
    t.jsonb "state", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_runs_on_slug", unique: true
    t.check_constraint "slug::text = 'demo'::text", name: "runs_slug_demo"
  end

  create_table "ticks", force: :cascade do |t|
    t.bigint "run_id", null: false
    t.integer "step", null: false
    t.bigint "gen_wh", default: 0, null: false
    t.bigint "excess_wh", default: 0, null: false
    t.bigint "charge_in_wh", default: 0, null: false
    t.bigint "gain_wh", default: 0, null: false
    t.bigint "lights_wh", default: 0, null: false
    t.bigint "packs_wh", default: 0, null: false
    t.bigint "export_wh", default: 0, null: false
    t.bigint "support_wh", default: 0, null: false
    t.bigint "unmet_wh", default: 0, null: false
    t.bigint "stored_wh", default: 0, null: false
    t.integer "soc_pct", default: 0, null: false
    t.integer "price_eur_mwh", default: 0, null: false
    t.string "event"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["run_id", "step"], name: "index_ticks_on_run_id_and_step", unique: true
  end

  add_foreign_key "contributions", "projects"
  add_foreign_key "contributions", "provider_operations"
  add_foreign_key "pack_orders", "provider_operations"
  add_foreign_key "ticks", "runs"
end
