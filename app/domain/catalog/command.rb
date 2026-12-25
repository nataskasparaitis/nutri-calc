# frozen_string_literal: true

class Catalog::Command
  def self.start(operation, source)
    user = User.find_by!(admin: true, email: ENV.fetch("ADMIN_EMAIL"))
    runs = Catalog::Launch.call(user: user, operation: operation, source: source || "all", dry_run: ENV["APPLY"] != "1")
    puts JSON.generate(runs.map(&:details))
    # Keep one worker per shop, bounded by the default connection pool.
    return puts JSON.generate(Catalog::Launch.perform(runs.first.id)) if runs.one?

    runs.sort_by { |run| run.store.details[:coverage] }.reverse.each_slice(3) do |group|
      workers = group.map do |run|
        Thread.new { Rails.application.executor.wrap { Catalog::Launch.perform(run.id) } }
      end
      workers.each { |worker| puts JSON.generate(worker.value) }
    end
  end

  def self.resume(id)
    run = CatalogRun.find(id)
    run.resume!
    puts JSON.generate(Catalog::Launch.perform(run.id))
  end
end
