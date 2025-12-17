defmodule Bonfire.Preprints.Preprint do
  @moduledoc """
  Represents a scientific preprint/article by its DOI.

  Stores metadata about preprints that are being discussed on Bonfire.
  The DOI is the primary identifier and must be unique.
  """

  use Needle.Pointable,
    otp_app: :bonfire,
    table_id: "30NF1REPR1NTTAB1ENVMBER0NE",
    source: "bonfire_preprint"

  alias Bonfire.Preprints.Preprint
  alias Ecto.Changeset

  pointable_schema do
    field(:doi, :string)
    field(:title, :string)
    field(:abstract, :string)
    field(:authors, :string)
    field(:source_url, :string)
  end

  @cast [:doi, :title, :abstract, :authors, :source_url]
  @required [:doi]

  def changeset(preprint \\ %Preprint{}, params) do
    preprint
    |> Changeset.cast(params, @cast)
    |> Changeset.validate_required(@required)
    |> Changeset.validate_format(:doi, ~r/^10\.\d{4,9}\/\S+$/,
      message: "must be a valid DOI format"
    )
    |> Changeset.unique_constraint(:doi)
  end
end

defmodule Bonfire.Preprints.Preprint.Migration do
  @moduledoc false
  use Ecto.Migration
  import Needle.Migration
  alias Bonfire.Preprints.Preprint

  @table Preprint.__schema__(:source)

  # create_preprint_table/{0,1}

  defp make_preprint_table(exprs) do
    quote do
      require Needle.Migration

      Needle.Migration.create_pointable_table(Bonfire.Preprints.Preprint) do
        add(:doi, :text, null: false)
        add(:title, :text)
        add(:abstract, :text)
        add(:authors, :text)
        add(:source_url, :text)
        unquote_splicing(exprs)
      end

      # Add unique index on DOI since it's our primary lookup key
      create_if_not_exists(unique_index(unquote(@table), [:doi]))
    end
  end

  defmacro create_preprint_table(), do: make_preprint_table([])
  defmacro create_preprint_table(do: body), do: make_preprint_table(body)

  # drop_preprint_table/0

  def drop_preprint_table() do
    drop_if_exists(unique_index(@table, [:doi]))
    drop_pointable_table(Preprint)
  end

  # migrate_preprint/{0,1}

  defp mp(:up), do: make_preprint_table([])

  defp mp(:down) do
    quote do: Bonfire.Preprints.Preprint.Migration.drop_preprint_table()
  end

  defmacro migrate_preprint() do
    quote do
      if Ecto.Migration.direction() == :up,
        do: unquote(mp(:up)),
        else: unquote(mp(:down))
    end
  end

  defmacro migrate_preprint(dir), do: mp(dir)
end
