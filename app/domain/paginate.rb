# frozen_string_literal: true

class Paginate
  include Interactor::Initializer

  DEFAULT_PER_PAGE = 20
  MAX_PER_PAGE = 100

  initialize_with_keyword_params :scope, :page, :per_page

  def run
    {
      records: records,
      pagination: pagination
    }
  end

  private

  def records
    return scope.drop(offset).first(per_page_limit) if scope.is_a?(Array)

    scope.limit(per_page_limit).offset(offset)
  end

  def per_page_limit
    requested = per_page.to_s.to_i
    @per_page_limit ||= requested.positive? ? [ requested, MAX_PER_PAGE ].min : DEFAULT_PER_PAGE
  end

  def offset
    (current_page - 1) * per_page_limit
  end

  def current_page
    # Keep the SQL offset within the signed BIGINT range, even for an enormous page number.
    @current_page ||= page.to_s.to_i.clamp(1, (2**63 - 1) / MAX_PER_PAGE)
  end

  def pagination
    {
      current_page: current_page,
      total_pages: (total_entries.to_f / per_page_limit).ceil,
      total_entries: total_entries,
      per_page: per_page_limit
    }
  end

  def total_entries
    @total_entries ||= scope.is_a?(Array) ? scope.size : scope.count(:all)
  end
end
