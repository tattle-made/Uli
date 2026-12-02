defmodule UliCommunityWeb.CrowdsourceSlurFormLive do
  use UliCommunityWeb, :live_view
  require Logger

  alias UliCommunity.UserContribution.CrowdsourcedSlur
  alias UliCommunity.UserContribution
  alias UliCommunity.Repo
  alias UliCommunity.Languages

  @sort_options [newest: "Newest First", oldest: "Oldest First"]

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    socket = assign(socket, sort_by: :newest, sort_options: @sort_options)

    if user do
      {:ok,
       socket
       |> assign(:contributions_search, "")
       |> assign(:language_options, Languages.select_options())}
    else
      {:ok, redirect(socket, to: "/users/log_in")}
    end
  end

  # Runs after mount and on every `<.link patch>`. mount does not re-run on a
  # patch, so search and sort assigns are kept.
  @impl true
  def handle_params(params, _url, socket) do
    user = socket.assigns.current_user
    search = socket.assigns.contributions_search

    case params do
      %{"id" => id} ->
        # Edit mode
        slur = Repo.get(CrowdsourcedSlur, id)

        if slur && slur.contributor_user_id == user.id do
          {:noreply,
           socket
           |> assign(:page_title, "Edit Slur")
           |> assign(:slur, slur)
           |> assign(:mode, :edit)
           |> assign_my_contributions(user, search)
           |> assign_form(slur)}
        else
          {:noreply, redirect(socket, to: "/crowdsource-contributions")}
        end

      _ ->
        # Create mode
        {:noreply,
         socket
         |> assign(:page_title, "Add Slur")
         |> assign(:slur, nil)
         |> assign(:mode, :create)
         |> assign_my_contributions(user, search)
         |> assign_form(%CrowdsourcedSlur{})}
    end
  end

  @impl true
  def handle_event("save", %{"crowdsourced_slur" => slur_params}, socket) do
    user = socket.assigns.current_user
    mode = socket.assigns.mode

    slur_params = Map.put(slur_params, "contributor_user_id", user.id)

    # The form has no source field. Force it on create, since every slur submitted
    # here is crowdsourced through this form; strip it on edit so a client-supplied
    # value can't override the slur's original source.
    case mode do
      :create ->
        create_slur(Map.put(slur_params, "source", "crowdsourcing_exercise"), socket)

      :edit ->
        update_slur(socket.assigns.slur, Map.delete(slur_params, "source"), socket)
    end
  end

  def handle_event("search", %{"search" => search_value}, socket) do
    search = String.trim(search_value)
    {:noreply, assign_my_contributions(socket, socket.assigns.current_user, search)}
  end

  def handle_event("delete", _params, socket) do
    slur = socket.assigns.slur

    case UserContribution.delete_crowdsourced_slur(slur) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Slur deleted successfully")
         |> redirect(to: "/crowdsource-contributions")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to delete slur")}
    end
  end

  def handle_event("sort", %{"sort" => sort_value}, socket) do
    case Enum.find(@sort_options, fn {key, _} -> Atom.to_string(key) == sort_value end) do
      {sort_by, _label} ->
        %{current_user: user, contributions_search: search} = socket.assigns

        {:noreply,
         socket
         |> assign(:sort_by, sort_by)
         |> assign_my_contributions(user, search)}

      nil ->
        {:noreply, socket}
    end
  end

  defp create_slur(slur_params, socket) do
    case UserContribution.create_crowdsourced_slur(slur_params) do
      {:ok, _slur} ->
        {:noreply,
         socket
         |> put_flash(:info, "Slur created successfully")
         |> redirect(to: "/crowdsource-contributions")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to save slur")
         |> assign_form(changeset)}
    end
  end

  defp update_slur(slur, slur_params, socket) do
    case UserContribution.update_crowdsourced_slur(slur, slur_params) do
      {:ok, _slur} ->
        {:noreply,
         socket
         |> put_flash(:info, "Slur updated successfully")
         |> redirect(to: "/crowdsource-contributions")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to save slur")
         |> assign_form(changeset)}
    end
  end

  defp assign_my_contributions(socket, user, search \\ "") do
    {:ok, slurs} =
      UserContribution.list_crowdsourced_slurs_by_user(user.id,
        search: search,
        sort: Atom.to_string(socket.assigns.sort_by)
      )

    socket
    |> assign(:contributions_search, search)
    |> assign(:contributions_match_count, length(slurs))
    |> assign(:my_contributions, maybe_pin_edited_slur(socket.assigns.slur, slurs))
  end

  defp toggle_sort_menu do
    JS.toggle_class("hidden", to: "#contribution-sort-menu")
    |> JS.toggle_attribute({"aria-expanded", "true", "false"}, to: "#contribution-sort-button")
  end

  defp hide_sort_menu do
    JS.add_class("hidden", to: "#contribution-sort-menu")
    |> JS.set_attribute({"aria-expanded", "false"}, to: "#contribution-sort-button")
  end

  # In edit mode, a search term that does not match the slur being edited would
  # otherwise drop it from the sidebar, hiding which record the form will update.
  defp maybe_pin_edited_slur(%CrowdsourcedSlur{} = slur, slurs) do
    if Enum.any?(slurs, &(&1.id == slur.id)) do
      slurs
    else
      [slur | slurs]
    end
  end

  defp maybe_pin_edited_slur(nil, slurs), do: slurs

  defp assign_form(socket, %CrowdsourcedSlur{} = slur) do
    changeset = UserContribution.change_crowdsourced_slur(slur)
    assign(socket, form: to_form(changeset))
  end

  defp assign_form(socket, changeset) do
    assign(socket, form: to_form(changeset))
  end

  # Translate changeset form field errors into simple strings to be displayed in the form.
  def field_errors(%Phoenix.HTML.FormField{} = field) do
    Enum.map(field.errors, &translate_error/1)
  end
end
