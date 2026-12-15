defmodule UliCommunityWeb.CrowdsourceSlurFormLive do
  use UliCommunityWeb, :live_view
  require Logger

  alias UliCommunity.UserContribution.CrowdsourcedSlur
  alias UliCommunity.UserContribution
  alias UliCommunity.Repo
  alias UliCommunity.Languages

  @impl true
  def mount(params, _session, socket) do
    user = socket.assigns.current_user

    if user do
      case params do
        %{"id" => id} ->
          # Edit mode
          slur = Repo.get(CrowdsourcedSlur, id)

          if slur && slur.contributor_user_id == user.id do
            {:ok,
             socket
             |> assign(:page_title, "Edit Slur")
             |> assign(:slur, slur)
             |> assign(:mode, :edit)
             |> assign(:language_options, Languages.select_options())
             |> assign_my_contributions(user)
             |> assign_form(slur)}
          else
            {:ok, redirect(socket, to: "/crowdsource-contributions")}
          end

        _ ->
          # Create mode
          {:ok,
           socket
           |> assign(:page_title, "Add Slur")
           |> assign(:slur, nil)
           |> assign(:mode, :create)
           |> assign(:language_options, Languages.select_options())
           |> assign_my_contributions(user)
           |> assign_form(%CrowdsourcedSlur{})}
      end
    else
      {:ok, redirect(socket, to: "/users/log_in")}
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
    sort_by =
      case sort_value do
        "newest" -> :newest
        "oldest" -> :oldest
      end

    {:noreply,
     socket
     |> assign(:sort_by, sort_by)
     |> sort_my_contributions()}
  end

  defp create_slur(slur_params, socket) do
    case UserContribution.create_crowdsourced_slur(slur_params) do
      {:ok, slur} ->
        {:noreply,
         socket
         |> clear_flash(:error)
         |> put_flash(:info, "Slur created successfully")
         |> assign(:my_contributions, [slur | socket.assigns.my_contributions])
         |> sort_my_contributions()
         |> assign_form(%CrowdsourcedSlur{})}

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

  defp assign_my_contributions(socket, user) do
    {:ok, slurs} = UserContribution.get_crowdsourced_slur_by_user(user.id)

    socket
    |> assign(:my_contributions, slurs)
    |> assign(:sort_by, :newest)
    |> sort_my_contributions()
  end

  defp toggle_sort_menu do
    JS.toggle_class("hidden", to: "#contribution-sort-menu")
    |> JS.toggle_attribute({"aria-expanded", "true", "false"}, to: "#contribution-sort-button")
  end

  defp hide_sort_menu do
    JS.add_class("hidden", to: "#contribution-sort-menu")
    |> JS.set_attribute({"aria-expanded", "false"}, to: "#contribution-sort-button")
  end

  defp sort_my_contributions(socket) do
    direction =
      case socket.assigns.sort_by do
        :newest -> :desc
        :oldest -> :asc
      end

    sorted =
      socket.assigns.my_contributions
      |> Enum.sort_by(& &1.id, direction)
      |> Enum.sort_by(& &1.inserted_at, {direction, DateTime})

    assign(socket, :my_contributions, sorted)
  end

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
