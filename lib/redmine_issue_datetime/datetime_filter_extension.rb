module RedmineIssueDatetime
  # Makes Redmine's date filters work on "Date and time" custom fields.
  #
  # Redmine has no filter type for timestamps, so these fields use the date
  # one. Core compares custom values as strings against bounds written as
  # "2026-08-03 23:59:59"; the "T" in "2026-08-03T09:15" sorts after that
  # space, which would shift every result by a day. The bounds are therefore
  # written in the format the values are stored in.
  module DatetimeFilterExtension
    private

    def sql_for_field(field, operator, value, db_table, db_field, is_custom_filter = false)
      previous = @datetime_bounds
      @datetime_bounds = is_custom_filter && datetime_custom_field?(field)
      super
    ensure
      @datetime_bounds = previous
    end

    def date_clause(table, field, from, to, is_custom_filter)
      return super unless @datetime_bounds

      conditions = []
      conditions << "#{table}.#{field} >= '#{datetime_bound(from)}'" if from
      if to
        # A day includes its last minute; a timestamp is its own upper bound.
        operator, to = to.is_a?(Date) ? ['<', to + 1] : ['<=', to]
        conditions << "#{table}.#{field} #{operator} '#{datetime_bound(to)}'"
      end
      conditions.join(' AND ')
    end

    # A timestamp without an offset means the reference zone, like the stored
    # values; core would read it in the time zone of the server.
    def parse_date(arg)
      return super unless @datetime_bounds && arg.to_s.include?('T')

      RedmineIssueDatetime.reference_zone.parse(arg)
    rescue ArgumentError
      nil
    end

    def datetime_custom_field?(field)
      custom_field = available_filters[field] && available_filters[field][:field]
      custom_field.respond_to?(:format) && custom_field.format.is_a?(DatetimeFormat)
    end

    # Only ever formats a parsed Date or Time, never the raw filter value.
    def datetime_bound(value)
      value = value.in_time_zone(RedmineIssueDatetime.reference_zone) unless value.is_a?(Date)
      value.strftime(DatetimeFormat::STORAGE_FORMAT)
    end
  end
end
