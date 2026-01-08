defmodule Bonfire.Web.Views.ArticleWelcomeLive do
  @moduledoc """
  Slice 1: Welcome page for entering a DOI to discuss a preprint/article.

  This page:
  - Shows a "Welcome to Sciety discussions" style message
  - Provides a single DOI input field
  - Validates the DOI format (basic regex check)
  - Redirects to /article/:doi on success
  - Shows error message on invalid DOI
  """

  use Bonfire.UI.Common.Web, :surface_live_view

  on_mount {LivePlugs, [Bonfire.UI.Me.LivePlugs.LoadCurrentUser]}

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(
       page: "article",
       selected_tab: :article,
       page_title: l("Discuss a preprint"),
       nav_items: Bonfire.Common.ExtensionModule.default_nav(),
       form: to_form(%{}, as: :doi_form),
       doi: "",
       error: nil
     )}
  end

  @impl Phoenix.LiveView
  def handle_event("submit_doi", %{"doi" => doi}, socket) do
    case validate_doi(doi) do
      :ok ->
        # No encoding needed - the glob pattern in the router handles slashes
        {:noreply, push_navigate(socket, to: "/article/#{doi}")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(
           doi: doi,
           error: reason
         )
         |> assign_flash(:error, reason)}
    end
  end

  def handle_event("validate", %{"doi" => doi}, socket) do
    # Real-time validation as user types (optional, but nice UX)
    error =
      case validate_doi(doi) do
        :ok -> nil
        {:error, reason} -> reason
      end

    {:noreply, assign(socket, doi: doi, error: error)}
  end

  defp validate_doi(doi) when is_binary(doi) do
    trimmed = String.trim(doi)

    cond do
      trimmed == "" ->
        {:error, l("Please enter a DOI")}

      # Basic DOI regex: starts with 10. followed by digits, then /, then non-whitespace
      # This covers bioRxiv and most other DOI formats
      String.match?(trimmed, ~r/^10\.\d{4,9}\/\S+$/) ->
        :ok

      true ->
        {:error,
         l("Please enter a valid DOI (e.g., 10.1101/2025.04.03.647082)")}
    end
  end

  defp validate_doi(_), do: {:error, l("Please enter a valid DOI")}
end

