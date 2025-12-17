defmodule Bonfire.Web.Views.PreprintsDiscussionLive do
  @moduledoc """
  Minimal Slice 0 page for preprint / article discussions.

  For now this simply:

  - Accepts a `doi` in the URL (`/article/*doi`)
  - Reconstructs the DOI from path segments
  - Renders a placeholder page confirming which DOI is being viewed

  Later slices will attach real preprint metadata and discussion threads.
  """

  use Bonfire.UI.Common.Web, :surface_live_view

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
       doi: nil
     )}
  end

  @impl Phoenix.LiveView
  def handle_params(%{"doi" => doi_path_segments}, _uri, socket) do
    # The glob pattern `*doi` captures path segments as a list
    # e.g., ["10.1101", "2025.04.03.647082"]
    # We join them back together with "/" to reconstruct the DOI
    doi = Enum.join(doi_path_segments, "/")

    {:noreply,
     socket
     |> assign(
       doi: doi
     )}
  end
end


