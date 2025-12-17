defmodule Bonfire.Preprints do
  @moduledoc """
  Context module for working with scientific preprints.

  Provides functions to create, retrieve, and manage preprint records
  identified by their DOI (Digital Object Identifier).
  """

  alias Bonfire.Preprints.Preprint
  alias Bonfire.Common.Repo
  import Ecto.Query
  use Arrows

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
      nil -> {:error, :not_found}
      preprint -> {:ok, preprint}
    end
  end

  @doc """
  Gets an existing preprint by DOI, or creates a new one if it doesn't exist.

  ## Parameters

    - `doi`: The DOI string (required)
    - `attrs`: Additional attributes to set on the preprint (optional)

  ## Examples

      iex> get_or_create_preprint("10.1101/2025.04.03.647082")
      {:ok, %Preprint{}}

      iex> get_or_create_preprint("10.1101/2025.04.03.647082", %{title: "My Paper"})
      {:ok, %Preprint{title: "My Paper"}}
  """
  def get_or_create_preprint(doi, attrs \\ %{}) when is_binary(doi) do
    case get_preprint_by_doi(doi) do
      {:ok, preprint} ->
        # Preprint already exists, optionally update it if attrs provided
        if map_size(attrs) > 0 do
          update_preprint(preprint, attrs)
        else
          {:ok, preprint}
        end

      {:error, :not_found} ->
        # Create new preprint with the DOI and any additional attrs
        create_preprint(Map.put(attrs, :doi, doi))
    end
  end

  @doc """
  Creates a new preprint.

  ## Examples

      iex> create_preprint(%{doi: "10.1101/2025.04.03.647082", title: "My Paper"})
      {:ok, %Preprint{}}

      iex> create_preprint(%{doi: "invalid"})
      {:error, %Ecto.Changeset{}}
  """
  def create_preprint(attrs) do
    %Preprint{}
    |> Preprint.changeset(attrs)
    |> Repo.insert()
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
