class CreateJiniusCallbacks < ActiveRecord::Migration[8.1]
  def change
    create_table :jinius_callbacks do |t|
      t.datetime :received_at, null: false
      t.string :http_method, null: false
      t.string :content_type
      t.jsonb :headers, null: false, default: {}
      t.jsonb :query, null: false, default: {}
      t.text :body
      t.jsonb :parsed
      t.string :remote_ip
      t.boolean :truncated, null: false, default: false
      t.boolean :secret_seen, null: false, default: false
      t.timestamps
    end
    add_index :jinius_callbacks, :received_at
  end
end
