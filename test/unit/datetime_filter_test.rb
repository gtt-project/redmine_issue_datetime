require File.expand_path('../test_helper', __dir__)

# Runs real queries: the filter type decides which operators exist, and the
# stored strings have to compare correctly against the generated bounds.
class DatetimeFilterTest < ActiveSupport::TestCase
  include IssueDatetimeTestHelper

  fixtures :projects, :users, :email_addresses, :trackers, :projects_trackers,
           :issue_statuses, :issues, :enumerations, :enabled_modules,
           :members, :member_roles, :roles, :custom_fields, :custom_values

  def setup
    User.current = User.find(1)
    enable_issue_datetime(Issue.find(1).tracker_id, zone: 'Tokyo')
    @field = IssueCustomField.create!(name: 'Inspection at', field_format: 'datetime',
                                      is_for_all: true, is_filter: true,
                                      tracker_ids: Tracker.pluck(:id))
    {1 => '2026-08-02T23:59', 2 => '2026-08-03T00:00', 3 => '2026-08-03T23:59',
     7 => '2026-08-04T00:00'}.each do |id, value|
      CustomValue.create!(custom_field: @field, customized: Issue.find(id), value: value)
    end
  end

  def teardown
    User.current = nil
  end

  test 'the filter type is one Redmine has operators for' do
    type = IssueQuery.new(name: '_').available_filters["cf_#{@field.id}"][:type]

    assert Query.operators_by_filter_type.key?(type), "no operators for #{type.inspect}"
  end

  test 'filtering on a day returns exactly that day' do
    assert_equal [2, 3], ids_for('=', ['2026-08-03'])
  end

  test 'the bounds of a day are inclusive' do
    assert_equal [2, 3, 7], ids_for('>=', ['2026-08-03'])
    assert_equal [1, 2, 3], ids_for('<=', ['2026-08-03'])
    assert_equal [2, 3, 7], ids_for('><', ['2026-08-03', '2026-08-04'])
  end

  test 'a timestamp bound is read in the reference zone' do
    assert_equal [3, 7], ids_for('>=', ['2026-08-02T20:00:00Z'])
    assert_equal [3, 7], ids_for('>=', ['2026-08-03T16:00'])
  end

  test 'relative operators and presence work' do
    CustomValue.where(custom_field: @field, customized_id: 7)
               .update_all(value: "#{User.current.today.iso8601}T12:00")

    assert_equal [7], ids_for('t', [''])
    assert_equal [1, 2, 3, 7], ids_for('*', [''])
  end

  test 'the date bounds of a built-in date field are unchanged' do
    date_field = IssueCustomField.create!(name: 'Plain date', field_format: 'date',
                                          is_for_all: true, is_filter: true,
                                          tracker_ids: Tracker.pluck(:id))
    CustomValue.create!(custom_field: date_field, customized: Issue.find(1), value: '2026-08-03')

    assert_equal [1], ids_for('=', ['2026-08-03'], date_field)
  end

  private

  def ids_for(operator, values, field = @field)
    query = IssueQuery.new(name: '_', filters: {})
    query.add_filter("cf_#{field.id}", operator, values)
    assert query.valid?, query.errors.full_messages.join(', ')
    query.issue_ids.sort
  end
end
