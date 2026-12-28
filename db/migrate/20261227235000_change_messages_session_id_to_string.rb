class ChangeMessagesSessionIdToString < ActiveRecord::Migration[8.1]
  def up
    change_column :messages, :session_id, :string
  end

  def down
    change_column :messages, :session_id, :integer
  end
end
