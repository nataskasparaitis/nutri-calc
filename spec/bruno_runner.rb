# frozen_string_literal: true

require_relative "../config/environment"
require "puma"
require "tmpdir"

abort "Use the dedicated Bruno test database" unless Rails.env.test? &&
  ActiveRecord::Base.connection_db_config.database == "nutri_calc_bruno_test"

# No retailer traffic, credentials or admin decisions from development.
module SavedRetailPages
  PRODUCTS = %w[150511 285343 299861 4002308 928472].freeze

  def download(*)
    raise Retail::Client::Missing
  end

  def get(url)
    if url.end_with?("/c/SH-3")
      links = PRODUCTS.map do |id|
        %(<a class="card__url" href="/e-parduotuve/lt/produktai/duona/p/#{id}"></a>)
      end
      return Nokogiri::HTML(links.join)
    end

    id = url.split("/").last
    raise Retail::Client::Failure unless (PRODUCTS + [ "813427" ]).include?(id)

    Nokogiri::HTML(Rails.root.join("spec/fixtures/retail/#{id}.html").read, nil, "UTF-8")
  end
end

Retail::Client.prepend(SavedRetailPages)
ActiveJob::Base.queue_adapter = :inline

class BrunoRunner
  def run
    token = SecureRandom.hex(5)
    @admin = User.create!(admin: true, nickname: "bru#{token}", email: "bru#{token}@example.test", password: SecureRandom.hex(24))
    @server = Puma::Server.new(Rails.application)
    @server.add_tcp_listener("127.0.0.1", 0)
    @server.run
    Dir.mktmpdir("nutri-bruno") do |dir|
      prepare_collection(Pathname(dir))
      invoke_cli(dir)
    end
  ensure
    @server&.stop(true)
    clean_catalog_runs if @admin
    @admin&.created_items&.update_all(deleted_at: Time.current)
    @admin&.destroy!
  end

  private

  # A failed assertion must not leave the next test run with a reserved store.
  def clean_catalog_runs
    runs = CatalogRun.where(user: @admin)
    CatalogEntry.where(catalog_run_id: runs.select(:id)).delete_all
    runs.delete_all
  end

  def prepare_collection(directory)
    source = Rails.root.join("bruno")
    source.glob("{**/*.bru,bruno.json}").each do |file|
      target = directory.join(file.relative_path_from(source))
      FileUtils.mkdir_p(target.dirname)
      FileUtils.cp(file, target)
    end
    directory.join("environments/ci.bru").write(environment)
  end

  def environment
    pending = CatalogRun.reserve!(store: Store.find_by!(source: "lidl", area: ""), user: @admin, operation: "refresh_prices")
    paused = CatalogRun.reserve!(store: Store.find_by!(source: "iki", area: ""), user: @admin, operation: "refresh_prices")
    paused.pause!
    listing = approved_listing
    watch = PriceWatch.create!(user: @admin, item: listing.item, unit: "pack", target_cents: 500)
    listing.item_prices.create!(price_cents: 399, checked_at: Time.current)
    notification = PriceNotification.find_by!(price_watch: watch)

    <<~BRU
      vars {
        baseUrl: http://127.0.0.1:#{@server.connected_ports.first}
        fixtureMode: enabled
        pendingRunId: #{pending.id}
        pausedRunId: #{paused.id}
        adminEmail: {{process.env.BRUNO_ADMIN_EMAIL}}
        adminPassword: {{process.env.BRUNO_ADMIN_PASSWORD}}
        password: {{process.env.BRUNO_TEST_PASSWORD}}
        approvedListingId: #{listing.id}
        approvedStoreId: #{listing.store_id}
        notificationId: #{notification.id}
      }
    BRU
  end

  def approved_listing
    url = "https://www.rimi.lt/e-parduotuve/lt/produktai/vistiena/p/813427"
    data = Retail::Rimi.read(url)
    store = Store.find_by!(source: "rimi", area: "")
    StoreItem.find_or_create_by!(store: store, external_id: "813427") do |listing|
      listing.item = Item.create!(name: data.fetch(:name))
      listing.original_name = listing.item.name
      listing.source_url = url
    end
  end

  def invoke_cli(directory)
    cli = Rails.root.join("tmp/bruno-cli/node_modules/@usebruno/cli/bin/bru.js")
    env = { "BRUNO_ADMIN_EMAIL" => @admin.email, "BRUNO_ADMIN_PASSWORD" => @admin.password,
            "BRUNO_TEST_PASSWORD" => SecureRandom.hex(24) }
    system(env, "node", cli.to_s, "run", "--env", "ci", "--bail", chdir: directory, exception: true)
  end
end

BrunoRunner.new.run
