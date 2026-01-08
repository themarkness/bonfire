defmodule Bonfire.Preprints do
  @moduledoc """
  Context module for working with scientific preprints.

  Provides functions to create, retrieve, and manage preprint records
  identified by their DOI (Digital Object Identifier).
  """

  alias Bonfire.Preprints.Preprint
  alias Bonfire.Preprints.BioRxivClient
  alias Bonfire.Common.Repo
  import Ecto.Query
  use Arrows
  require Logger

  @doc """
  Retrieves a preprint by its DOI.

  ## Examples

      iex> get_preprint_by_doi("10.1101/2025.04.03.647082")
      {:ok, %Preprint{}}

      iex> get_preprint_by_doi("nonexistent")
      {:error, :not_found}
  """
  def get_preprint_by_doi(doi) when is_binary(doi) do
    case Repo.one(from(p in Preprint, where: p.doi == ^doi)) do
      nil ->
        {:error, :not_found}

      preprint ->
        # Preload controlled association for boundaries
        preprint = Repo.preload(preprint, [:controlled])
        {:ok, preprint}
    end
  end

  @doc """
  Gets an existing preprint by DOI, or creates a new one if it doesn't exist.

  When creating a new preprint, attempts to fetch metadata from bioRxiv API.
  If the fetch succeeds, the metadata is merged with any provided attrs.
  If the fetch fails, creates the preprint with just the DOI and any provided attrs.

  ## Parameters

    - `doi`: The DOI string (required)
    - `attrs`: Additional attributes to set on the preprint (optional)
    - `opts`: Options including:
      - `fetch_metadata`: Whether to fetch metadata from bioRxiv (default: true)

  ## Examples

      iex> get_or_create_preprint("10.1101/2025.04.03.647082")
      {:ok, %Preprint{title: "...", abstract: "...", ...}}

      iex> get_or_create_preprint("10.1101/2025.04.03.647082", %{}, fetch_metadata: false)
      {:ok, %Preprint{doi: "10.1101/2025.04.03.647082"}}
  """
  def get_or_create_preprint(doi, attrs \\ %{}, opts \\ []) when is_binary(doi) do
    fetch_metadata? = Keyword.get(opts, :fetch_metadata, true)

    case get_preprint_by_doi(doi) do
      {:ok, preprint} ->
        # Preprint already exists, optionally update it if attrs provided
        if map_size(attrs) > 0 do
          update_preprint(preprint, attrs)
        else
          {:ok, preprint}
        end

      {:error, :not_found} ->
        # Create new preprint - fetch metadata if enabled
        attrs_with_metadata =
          if fetch_metadata? do
            case BioRxivClient.fetch(doi) do
              {:ok, metadata} ->
                Logger.info("Successfully fetched metadata for DOI: #{doi}")
                # Merge fetched metadata with provided attrs (attrs take precedence)
                Map.merge(metadata, attrs)

              {:error, reason} ->
                Logger.warning(
                  "Failed to fetch metadata for DOI #{doi}: #{inspect(reason)}. Creating with minimal data."
                )

                # Just use provided attrs
                attrs
            end
          else
            attrs
          end

        # Always include the DOI
        create_preprint(Map.put(attrs_with_metadata, :doi, doi))
    end
  end

  @doc """
  Creates a new preprint with public boundaries so anyone can reply/discuss.

  ## Examples

      iex> create_preprint(%{doi: "10.1101/2025.04.03.647082", title: "My Paper"})
      {:ok, %Preprint{}}

      iex> create_preprint(%{doi: "invalid"})
      {:error, %Ecto.Changeset{}}
  """
  def create_preprint(attrs) do
    changeset = Preprint.changeset(%Preprint{}, attrs)

    # Use Bonfire's boundaries system to create with public boundaries
    # This allows users to reply/discuss the preprint
    with {:ok, preprint} <- Repo.insert(changeset) do
      # Set public boundaries so anyone can see, read, and reply
      case Bonfire.Boundaries.set_boundaries(
             nil,
             preprint,
             boundary: "public"
           ) do
        {:ok, _} ->
          # Reload the preprint to get the updated boundaries
          {:ok, Repo.preload(preprint, [:controlled], force: true)}

        error ->
          Logger.warning(
            "Failed to set boundaries on preprint #{preprint.id}: #{inspect(error)}"
          )

          # Still return the preprint even if boundaries fail
          {:ok, preprint}
      end
    end
  end

  @doc """
  Updates an existing preprint.

  ## Examples

      iex> update_preprint(preprint, %{title: "Updated Title"})
      {:ok, %Preprint{}}
  """
  def update_preprint(%Preprint{} = preprint, attrs) do
    preprint
    |> Preprint.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a preprint.

  ## Examples

      iex> delete_preprint(preprint)
      {:ok, %Preprint{}}
  """
  def delete_preprint(%Preprint{} = preprint) do
    Repo.delete(preprint)
  end
end
