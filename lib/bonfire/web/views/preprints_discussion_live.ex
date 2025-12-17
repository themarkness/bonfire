defmodule Bonfire.Web.Views.PreprintsDiscussionLive do
  @moduledoc """
  Minimal Slice 0 page for preprint / article discussions.

  For now this simply:

  - Accepts an `encoded_doi` in the URL (`/article/:encoded_doi`)
  - Decodes it to a `doi` string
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
  def handle_params(%{"encoded_doi" => encoded_doi}, _uri, socket) do
    doi =
      encoded_doi
      |> URI.decode()

    {:noreply,
     socket
     |> assign(
       doi: doi
     )}
  end
end


