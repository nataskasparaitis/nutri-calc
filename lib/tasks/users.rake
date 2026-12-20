# frozen_string_literal: true

namespace :users do
  { make_admin: true, remove_admin: false }.each do |name, admin|
    desc "#{admin ? 'Grant' : 'Revoke'} catalog creation access for EMAIL"
    task name => :environment do
      email = ENV["EMAIL"].to_s.strip
      abort "Set EMAIL to an existing account's address" if email.empty?

      user = User.find_by(email: email)
      abort "User not found" unless user

      user.update!(admin: admin)
      puts "User #{user.id} admin=#{user.admin?}"
    end
  end
end
