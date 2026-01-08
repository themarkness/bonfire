defmodule Bonfire.Preprints.BioRxivClient do
  @moduledoc """
  Client for fetching preprint metadata from the bioRxiv API.

  The bioRxiv API provides access to metadata for preprints hosted on
  bioRxiv and medRxiv. This module handles fetching and parsing that data.

  API documentation: https://api.biorxiv.org/
  """

  require Logger
  use Arrows

  @doc """
  Fetches metadata for a preprint from bioRxiv by its DOI.

  ## Parameters

    - `doi`: The DOI string (e.g., "10.1101/2025.04.03.647082")

  ## Returns

    - `{:ok, map}` - Success with metadata containing:
      - `:title` - The preprint title
      - `:authors` - Comma-separated author names
      - `:abstract` - The abstract text
      - `:source_url` - URL to the preprint on bioRxiv
    - `{:error, reason}` - Failure with error reason

  ## Examples

      iex> BioRxivClient.fetch("10.1101/2025.04.03.647082")
      {:ok, %{title: "...", authors: "...", abstract: "...", source_url: "..."}}

      iex> BioRxivClient.fetch("invalid-doi")
      {:error, :not_found}
  """
  def fetch(doi) when is_binary(doi) do
    # bioRxiv API endpoint - try bioRxiv first, can fallback to medrxiv if needed
    url = "https://api.biorxiv.org/details/biorxiv/#{doi}"

    Logger.debug("Fetching preprint metadata from bioRxiv API: #{url}")

    case Req.get(url, retry: false, max_redirects: 3) do
      {:ok, %{status: 200, body: body}} ->
        parse_response(body, doi)

      {:ok, %{status: 404}} ->
        Logger.info("Preprint not found on bioRxiv, trying medRxiv: #{doi}")
        # Try medRxiv as fallback
        fetch_from_medrxiv(doi)

      {:ok, %{status: status}} ->
        Logger.warning("bioRxiv API returned non-200 status: #{status} for DOI: #{doi}")
        {:error, {:http_error, status}}

      {:error, exception} ->
        Logger.error("Failed to fetch from bioRxiv API: #{inspect(exception)}")
        {:error, :network_error}
    end
  end

  defp fetch_from_medrxiv(doi) do
    url = "https://api.biorxiv.org/details/medrxiv/#{doi}"
    Logger.debug("Fetching preprint metadata from medRxiv API: #{url}")

    case Req.get(url, retry: false, max_redirects: 3) do
      {:ok, %{status: 200, body: body}} ->
        parse_response(body, doi)

      {:ok, %{status: 404}} ->
        Logger.info("Preprint not found on medRxiv either: #{doi}")
        {:error, :not_found}

      {:ok, %{status: status}} ->
        Logger.warning("medRxiv API returned non-200 status: #{status} for DOI: #{doi}")
        {:error, {:http_error, status}}

      {:error, exception} ->
        Logger.error("Failed to fetch from medRxiv API: #{inspect(exception)}")
        {:error, :network_error}
    end
  end

  defp parse_response(body, doi) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> parse_response(decoded, doi)
      {:error, _} -> {:error, :invalid_json}
    end
  end

  defp parse_response(%{"collection" => collection}, doi) when is_list(collection) do
    # The bioRxiv API returns a "collection" array with preprint data
    case Enum.find(collection, fn item -> item["doi"] == doi end) do
      nil ->
        {:error, :not_found}

      preprint_data ->
        extract_metadata(preprint_data)
    end
  end

  defp parse_response(_body, _doi) do
    {:error, :unexpected_format}
  end

  defp extract_metadata(data) do
    # Extract and clean the metadata fields
    title = data["title"] || "Untitled"
    abstract = data["abstract"] || ""
    doi = data["doi"]
    server = data["server"] || "biorxiv"

    # Build source URL
    source_url = "https://www.#{server}.org/content/#{doi}"

    # Parse authors - the API returns "authors" as a semicolon-separated string
    authors =
      case data["authors"] do
        nil ->
          nil

        authors_str when is_binary(authors_str) ->
          # Convert "Smith, John; Doe, Jane" to more readable format
          authors_str
          |> String.split(";")
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == ""))
          |> Enum.join(", ")

        _ ->
          nil
      end

    {:ok,
     %{
       title: title,
       authors: authors,
       abstract: abstract,
       source_url: source_url
     }}
  rescue
    error ->
      Logger.error("Error extracting metadata: #{inspect(error)}")
      {:error, :extraction_failed}
  end
end
