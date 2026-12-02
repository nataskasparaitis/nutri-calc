# frozen_string_literal: true

class Paginate
  include Interactor::Initializer

  DEFAULT_PER_PAGE = 20
  MAX_PER_PAGE = 100

  initialize_with_keyword_params :scope, :page, :per_page

  def run
    {
      records: scope.limit(per_page_limit).offset(offset),
      pagination: pagination
    }
  end

  private

  def per_page_limit
    @per_page_limit ||= per_page.to_i.positive? ? [ per_page.to_i, MAX_PER_PAGE ].min : DEFAULT_PER_PAGE
  end

  def offset
    (current_page - 1) * per_page_limit
  end

  def current_page
    @current_page ||= [ page.to_i, 1 ].max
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
    @total_entries ||= scope.count
  end
end
