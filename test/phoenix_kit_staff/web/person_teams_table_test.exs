defmodule PhoenixKitStaff.Web.PersonTeamsTableTest do
  @moduledoc """
  The teams table on the person page is a fitting `<.table_default>`. Core
  truncates the lead column only when the body cell is marked too: with the
  header alone marked, a long team name widens the table and the Department
  column is dropped for it.
  """
  use PhoenixKitStaff.LiveCase, async: true

  alias PhoenixKitStaff.{Paths, Staff}

  setup %{conn: conn} do
    %{conn: put_test_scope(conn, fake_scope())}
  end

  test "the team name leads in the header and in the rows", %{conn: conn} do
    department = fixture_department()
    team = fixture_team(%{"department_uuid" => department.uuid})
    person = fixture_person()
    {:ok, _} = Staff.add_team_person(team.uuid, person.uuid)

    {:ok, view, _html} = live(conn, Paths.person(person.uuid))

    assert has_element?(view, "#person-teams-table-fit th[data-col-lead]", "Team")
    assert has_element?(view, "#person-teams-table-fit td[data-col-lead] a.truncate", team.name)
    assert has_element?(view, "#person-teams-table-fit td:not([data-col-lead])", department.name)
  end
end
