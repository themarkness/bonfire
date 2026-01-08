defmodule Bonfire.Preprints.Preprint.MigrationInit do
  @moduledoc """
  Creates the preprint table for storing scientific preprint metadata.
  """
  use Ecto.Migration
  import Bonfire.Preprints.Preprint.Migration

  def up, do: migrate_preprint(:up)
  def down, do: migrate_preprint(:down)
end
