defmodule Bonfire.Web.Views.PreprintsDiscussionLive do
  @moduledoc """
  Slice 0+2+3+4 page for preprint / article discussions.

  This page:
  - Accepts a `doi` in the URL (`/article/*doi`)
  - Reconstructs the DOI from path segments
  - Fetches or creates a Preprint record for the DOI
  - Automatically fetches metadata from bioRxiv/medRxiv on first visit
  - Renders the preprint metadata with a clean, responsive layout
  - Displays public discussion thread using Bonfire's existing post infrastructure
  - Allows authenticated users to post comments/discussions

  Later slices will add group-based/private discussions.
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
       loading: true,
       posting: false
     )}
  end

  def handle_event("post_discussion", params, socket) do
    preprint = socket.assigns.preprint
    current_user = current_user(socket)

    content =
      params
      |> Map.get("content", "")
      |> String.trim()

    if content == "" do
      {:noreply, assign_flash(socket, :error, l("Post content cannot be empty"))}
    else
      socket = assign(socket, posting: true)

      require Logger
      Logger.info("Attempting to create discussion post for preprint: #{preprint.id}")
      Logger.debug("Preprint struct: #{inspect(preprint)}")

      # Create the post using Bonfire's Posts.publish
      # Use reply_to (the object) not reply_to_id for proper threading
      # Skip boundary check since preprints are always public
      case Bonfire.Posts.publish(
             current_user: current_user,
             boundary: "public",
             skip_boundary_check: true,
             post_attrs: %{
               post_content: %{
                 html_body: content
               },
               reply_to: preprint
             }
           ) do
        {:ok, post} ->
          # Notify the thread to reload
          send_update(Bonfire.UI.Social.ThreadLive,
            id: "preprint-thread-#{preprint.id}",
            new_reply: post
          )

          {:noreply,
           socket
           |> assign(posting: false)
           |> assign_flash(:info, l("Your discussion has been posted!"))}

        {:error, reason} ->
          require Logger
          Logger.error("Failed to create discussion post: #{inspect(reason)}")

          # More detailed error message for debugging
          error_msg = case reason do
            %Ecto.Changeset{} = changeset ->
              errors = Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
              "Validation error: #{inspect(errors)}"
            other ->
              "Error: #{inspect(other)}"
          end

          Logger.error("Detailed error: #{error_msg}")

          {:noreply,
           socket
           |> assign(posting: false)
           |> assign_flash(:error, l("Failed to post discussion: ") <> error_msg)}
      end
    end
  end

  # Catch-all handler to delegate to common LiveView handlers
  def handle_event(event, params, socket) do
    Bonfire.UI.Common.LiveHandlers.handle_event(event, params, socket, __MODULE__)
  end

  @impl Phoenix.LiveView
  def handle_params(%{"doi" => doi_path_segments}, _uri, socket) do
    # The glob pattern `*doi` captures path segments as a list
    # e.g., ["10.1101", "2025.04.03.647082"]
    # We join them back together with "/" to reconstruct the DOI
    doi = Enum.join(doi_path_segments, "/")

    # Get or create the preprint record for this DOI
    # This will automatically fetch metadata from bioRxiv on first visit
    case Preprints.get_or_create_preprint(doi) do
      {:ok, preprint} ->
        # Check if we got metadata or just a minimal record
        metadata_fetched? = preprint.title && preprint.title != ""

        socket =
          socket
          |> assign(
            doi: doi,
            preprint: preprint,
            loading: false,
            metadata_fetched: metadata_fetched?,
            page_title: preprint.title || l("Preprint discussion"),
            # Thread configuration for discussions
            thread_id: preprint.id,
            thread_mode: :nested,
            showing_within: :preprint_discussion,
            # Set reply_to context so the existing composer attaches posts to this preprint
            reply_to_id: preprint.id,
            reply_to: preprint
          )

        # Show a soft warning if metadata fetch failed but we still created the record
        socket =
          if !metadata_fetched? do
            assign_flash(
              socket,
              :info,
              l(
                "We couldn't automatically fetch details for this preprint. The metadata may not be available in bioRxiv or medRxiv."
              )
            )
          else
            socket
          end

        {:noreply, socket}

      {:error, _changeset} ->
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


