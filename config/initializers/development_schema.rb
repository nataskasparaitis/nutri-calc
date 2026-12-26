# Rails watches db/schema.rb and unloads models when it changes. The pool
# survives a reload and may still hold the old columns after an external migration.
if Rails.env.development?
  Rails.application.config.to_prepare do
    ActiveRecord::Base.connection_pool.schema_cache.clear!
  end
end
