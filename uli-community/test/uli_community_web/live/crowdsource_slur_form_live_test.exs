defmodule UliCommunityWeb.CrowdsourceSlurFormLiveTest do
  use UliCommunityWeb.ConnCase, async: true

  import UliCommunity.AccountsFixtures
  import UliCommunity.UserContributionFixtures

  alias UliCommunity.Repo
  alias UliCommunity.UserContribution.CrowdsourcedSlur

  setup :register_and_log_in_user

  describe "adding a slur" do
    test "successfully adds a slur", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has("h1", text: "Add Slur")
      |> create_slur("Slur")
      |> assert_path(~p"/crowdsource-contributions")
      |> assert_has("#flash-info", "Success!")
      |> assert_has("#crowdsource-slur-metadata-table tr", text: "Slur", count: 1)
      |> assert_has("#crowdsource-slur-metadata-table tr", text: "nep", count: 1)
    end

    test "shows errors when the slur text is missing", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has("h1", text: "Add Slur")
      |> choose("Low", exact: false)
      |> choose("input[name='crowdsourced_slur[casual]']", "Yes")
      |> choose("input[name='crowdsourced_slur[appropriated]']", "No")
      |> check("Caste")
      |> click_button("Save & Submit Slur")
      |> assert_path(~p"/contribute-slur")
      |> assert_has("#flash-error", text: "Failed to save slur")
      |> assert_has("p", text: "can't be blank")
    end
  end

  describe "editing a slur" do
    setup %{user: user} do
      %{slur: crowdsourced_slur_fixture(%{contributor_user_id: user.id})}
    end

    test "starts with the saved answers selected", %{conn: conn, slur: slur} do
      conn
      |> visit(~p"/contribute-slur/#{slur.id}")
      |> assert_has("h1", text: "Edit Slur")
      |> assert_has("input[name='crowdsourced_slur[level_of_severity]']:checked",
        label: "Medium",
        exact: false
      )
      |> assert_has("input[name='crowdsourced_slur[casual]']:checked", label: "Yes")
      |> assert_has("input[name='crowdsourced_slur[categories][]']:checked", label: "Other")
    end

    test "saves changed answers", %{conn: conn, slur: slur} do
      conn
      |> visit(~p"/contribute-slur/#{slur.id}")
      |> choose("High", exact: false)
      |> choose("input[name='crowdsourced_slur[casual]']", "No")
      |> check("Religion")
      |> click_button("Save & Submit Slur")
      |> assert_path(~p"/crowdsource-contributions")
      |> assert_has("#flash-info", text: "Slur updated successfully")

      saved = Repo.get!(CrowdsourcedSlur, slur.id)
      assert saved.level_of_severity == :high
      assert saved.casual == false
      assert Enum.sort(saved.categories) == [:other, :religion]
    end

    test "deletes the slur", %{conn: conn, slur: slur} do
      conn
      |> visit(~p"/contribute-slur/#{slur.id}")
      |> click_button("Delete")
      |> assert_path(~p"/crowdsource-contributions")
      |> assert_has("#flash-info", text: "Slur deleted successfully")

      refute Repo.get(CrowdsourcedSlur, slur.id)
    end

    test "wires the unsaved-changes warning to the form", %{conn: conn, slur: slur} do
      conn
      |> visit(~p"/contribute-slur/#{slur.id}")
      |> assert_has(
        "#slur-submission-form[phx-hook='UnsavedChangesHook'][data-slur-id='#{slur.id}']"
      )
      |> assert_has("#unsaved-changes-modal", text: "Discard unsaved changes?")
      |> assert_has("a[data-guard-unsaved]", text: "Add Slur")
    end

    test "sends the user away from someone else's slur", %{conn: conn} do
      other_slur = crowdsourced_slur_fixture(%{contributor_user_id: user_fixture().id})

      conn
      |> visit(~p"/contribute-slur/#{other_slur.id}")
      |> assert_path(~p"/crowdsource-contributions")
    end
  end

  describe "sorting my contributions" do
    setup %{user: user} do
      # older_slur = "Idiot", newer_slur = "moron"
      older_slur =
        crowdsourced_slur_fixture(%{
          contributor_user_id: user.id,
          label: "Idiot"
        })

      newer_slur =
        crowdsourced_slur_fixture(%{
          contributor_user_id: user.id,
          label: "moron"
        })

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      older_slur
      |> Ecto.Changeset.change(inserted_at: DateTime.add(now, -60, :second))
      |> Repo.update!()

      newer_slur
      |> Ecto.Changeset.change(inserted_at: DateTime.add(now, 60, :second))
      |> Repo.update!()

      %{older_slur: older_slur}
    end

    test "switches the list between newest and oldest first", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has("#my-contributions-list a:first-child", text: "moron")
      |> click_button("#contribution-sort-menu button", "Oldest First")
      |> assert_has("#my-contributions-list a:first-child", text: "Idiot")
      |> assert_has("#contribution-sort-button", text: "Sort: Oldest First")
      |> click_button("#contribution-sort-menu button", "Newest First")
      |> assert_has("#my-contributions-list a:first-child", text: "moron")
    end

    test "renders a collapsed menu button that controls both options", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has(
        "#contribution-sort-button[aria-expanded='false'][aria-controls='contribution-sort-menu']"
      )
      |> assert_has("#contribution-sort-menu button", text: "Newest First")
      |> assert_has("#contribution-sort-menu button", text: "Oldest First")
    end

    test "marks only the current choice as selected", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has("#contribution-sort-menu [aria-pressed='true']", text: "Newest First")
      |> assert_has("#contribution-sort-menu [aria-pressed='false']", text: "Oldest First")
      |> click_button("#contribution-sort-menu button", "Oldest First")
      |> assert_has("#contribution-sort-menu [aria-pressed='true']", text: "Oldest First")
      |> assert_has("#contribution-sort-menu [aria-pressed='false']", text: "Newest First")
    end

    test "keeps every contribution when the order changes", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has("#my-contributions-count", text: "2 Contributions")
      |> assert_has("#my-contributions-list a", count: 2)
      |> click_button("#contribution-sort-menu button", "Oldest First")
      |> assert_has("#my-contributions-count", text: "2 Contributions")
      |> assert_has("#my-contributions-list a", count: 2)
    end

    test "sorts the list on the edit page too", %{conn: conn, older_slur: older_slur} do
      conn
      |> visit(~p"/contribute-slur/#{older_slur.id}")
      |> assert_has("h1", text: "Edit Slur")
      |> assert_has("#my-contributions-list a:first-child", text: "moron")
      |> click_button("#contribution-sort-menu button", "Oldest First")
      |> assert_has("#my-contributions-list a:first-child", text: "Idiot")
    end
  end

  describe "sorting contributions saved in the same second" do
    setup %{user: user} do
      same_second = DateTime.utc_now() |> DateTime.truncate(:second)

      # Inserted in this order: "Idiot" first, "moron" second
      for label <- ["Idiot", "moron"] do
        crowdsourced_slur_fixture(%{contributor_user_id: user.id, label: label})
        |> Ecto.Changeset.change(inserted_at: same_second)
        |> Repo.update!()
      end

      :ok
    end

    test "orders them by creation in both directions", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has("#my-contributions-list a:first-child", text: "moron")
      |> click_button("#contribution-sort-menu button", "Oldest First")
      |> assert_has("#my-contributions-list a:first-child", text: "Idiot")
    end
  end

  describe "my contributions list" do
    test "tells a user with no slurs that they haven't added any", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has("#my-contributions-list p", text: "You haven't added any slurs yet.")
      |> refute_has("#my-contributions-list p", text: "No contributions match")
    end
  end

  describe "searching my contributions" do
    setup %{user: user} do
      %{
        idiot: crowdsourced_slur_fixture(%{contributor_user_id: user.id, label: "Idiot"}),
        moron: crowdsourced_slur_fixture(%{contributor_user_id: user.id, label: "moron"})
      }
    end

    test "filters the sidebar list by the search term, ignoring case", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> assert_has("#my-contributions-list a", text: "Idiot")
      |> assert_has("#my-contributions-list a", text: "moron")
      |> search("idiot")
      |> assert_has("#my-contributions-list a", text: "Idiot")
      |> refute_has("#my-contributions-list a", text: "moron")
    end

    test "clearing the search restores the full list", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> search("idiot")
      |> refute_has("#my-contributions-list a", text: "moron")
      |> search("")
      |> assert_has("#my-contributions-list a", text: "moron")
    end

    test "keeps the edited slur visible when the search does not match it", %{
      conn: conn,
      moron: moron
    } do
      conn
      |> visit(~p"/contribute-slur/#{moron.id}")
      |> assert_has("h1", text: "Edit Slur")
      |> search("idiot")
      |> assert_has("#my-contributions-list a", text: "Idiot")
      |> assert_has("#my-contributions-list a", text: "moron")
    end

    test "does not count the pinned edited slur as a search match", %{
      conn: conn,
      moron: moron
    } do
      conn
      |> visit(~p"/contribute-slur/#{moron.id}")
      |> search("fool")
      |> assert_has("#my-contributions-count", text: "0 Contributions")
      |> assert_has("#my-contributions-list p", text: ~s(No contributions match "fool".))
      |> assert_has("#my-contributions-list a", text: "moron")
    end

    test "keeps the chosen sort order after searching", %{conn: conn, user: user} do
      crowdsourced_slur_fixture(%{contributor_user_id: user.id, label: "idiotic"})

      conn
      |> visit(~p"/contribute-slur")
      |> click_button("#contribution-sort-menu button", "Oldest First")
      |> search("idiot")
      |> assert_has("#contribution-sort-button", text: "Sort: Oldest First")
      |> assert_has("#my-contributions-list a:first-child", text: "Idiot")
      |> click_button("#contribution-sort-menu button", "Newest First")
      |> assert_has("#my-contributions-list a:first-child", text: "idiotic")
    end

    test "keeps search and sort when switching to another contribution", %{
      conn: conn,
      idiot: idiot
    } do
      conn
      |> visit(~p"/contribute-slur/#{idiot.id}")
      |> click_button("#contribution-sort-menu button", "Oldest First")
      |> search("o")
      |> click_link("#my-contributions-list a", "moron")
      |> assert_has("h1", text: "Edit Slur")
      |> assert_has("#contributions-search-input[value='o']")
      |> assert_has("#contribution-sort-button", text: "Sort: Oldest First")
    end

    test "says no contributions match when the search finds nothing", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> search("fool")
      |> assert_has("#my-contributions-list p", text: ~s(No contributions match "fool".))
      |> refute_has("#my-contributions-list p", text: "You haven't added any slurs yet.")
    end

    test "treats a whitespace-only search as an empty search", %{conn: conn} do
      conn
      |> visit(~p"/contribute-slur")
      |> search("   ")
      |> assert_has("#my-contributions-list a", text: "Idiot")
      |> assert_has("#my-contributions-list a", text: "moron")
      |> refute_has("#my-contributions-list p", text: "No contributions match")
    end
  end

  defp search(session, term) do
    within(session, "#contributions-search-form", fn form ->
      form
      |> fill_in("Search my contributions", with: term)
      |> submit()
    end)
  end

  defp create_slur(session, slur) do
    within(session, "#slur-submission-form", fn form ->
      form
      |> fill_in("input[name='crowdsourced_slur[label]']", "", with: slur)
      |> choose("input[name='crowdsourced_slur[level_of_severity]']", "Low", exact: false)
      |> choose("input[name='crowdsourced_slur[casual]']", "Yes")
      |> choose("input[name='crowdsourced_slur[appropriated]']", "No")
      |> check("Caste")
      |> choose("Nepali", exact: false)
      |> submit()
    end)
  end
end
