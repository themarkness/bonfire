defmodule Bonfire.Web.Views.PreprintsDiscussionLive do
  @moduledoc """
  Slice 0+2 page for preprint / article discussions.

  This page:
  - Accepts a `doi` in the URL (`/article/*doi`)
  - Reconstructs the DOI from path segments
  - Fetches or creates a Preprint record for the DOI
  - Renders the preprint metadata (currently stubbed, real fetching in Slice 3)

  Later slices will attach real metadata fetching and discussion threads.
  """

  use Bonfire.UI.Common.Web, :surface_live_view
  alias Bonfire.Preprints

  on_mount {LivePlugs, [Bonfire.UI.Me.LivePlugs.LoadCurrentUser]}

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    # Mirror other static/info pages so the main layout (including sidebar)
    # behaves consistently.
    {:ok,
     socket
     |> assign(
       page: "article",
       selected_tab: :article,
       page_title: l("Preprint discussion"),
       nav_items: Bonfire.Common.ExtensionModule.default_nav(),
       doi: nil,
       preprint: nil,
       loading: true
     )}
  end

  @impl Phoenix.LiveView
  def handle_params(%{"doi" => doi_path_segments}, _uri, socket) do
    # The glob pattern `*doi` captures path segments as a list
    # e.g., ["10.1101", "2025.04.03.647082"]
    # We join them back together with "/" to reconstruct the DOI
    doi = Enum.join(doi_path_segments, "/")

    # Get or create the preprint record for this DOI
    # For now, we create it with just the DOI. In Slice 3, we'll fetch
    # metadata from bioRxiv and populate title, abstract, etc.
    case Preprints.get_or_create_preprint(doi, %{
           title: "Loading preprint details...",
           abstract: "Metadata will be fetched in Slice 3"
         }) do
      {:ok, preprint} ->
        {:noreply,
         socket
         |> assign(
           doi: doi,
           preprint: preprint,
           loading: false,
           page_title: preprint.title || l("Preprint discussion")
         )}

      {:error, changeset} ->
        {:noreply,
         socket
         |> assign(
           doi: doi,
           loading: false
         )
         |> assign_flash(:error, l("Failed to load preprint: invalid DOI"))}
    end
  end
end


