class RequireGroceryInvitationAcceptance < ActiveRecord::Migration[8.1]
  def change
    add_column :grocery_members, :accepted_at, :datetime
    reversible do |dir|
      dir.up { execute "UPDATE grocery_members SET accepted_at = created_at" }
      dir.down { execute "DELETE FROM grocery_members WHERE accepted_at IS NULL" }
    end
  end
end
