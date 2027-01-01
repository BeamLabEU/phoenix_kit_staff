defmodule PhoenixKitStaff.MigrationsVersionTest do
  @moduledoc """
  How the chain reads its installed version, through core's
  `PhoenixKit.Migrations.ModuleChain`: a missing table, each marker form, and a
  table without a marker. These are the answers the module's own reader gave
  before it moved to core, so an installed site reads the same version. The one
  deliberate difference is a failed read, which used to answer 0.
  """
  use PhoenixKitStaff.DataCase, async: false

  alias PhoenixKit.Migrations.ModuleChain.UnreadableError
  alias PhoenixKitStaff.Migrations, as: Chain
  alias PhoenixKitStaff.Test.Repo, as: VersionRepo

  @prefix "pk_mc_version_test"
  @table "phoenix_kit_staff_people"

  # Repos whose catalog query fails in each way a real one does: an error
  # result, a raise, and the exit of a dead or unstarted pool.
  defmodule ErrorRepo do
    @moduledoc false
    def query(_sql, _params, _opts \\ []), do: {:error, %RuntimeError{message: "query refused"}}
  end

  defmodule RaisingRepo do
    @moduledoc false
    def query(_sql, _params, _opts \\ []), do: raise("connection lost")
  end

  defmodule ExitingRepo do
    @moduledoc false
    def query(_sql, _params, _opts \\ []), do: exit({:noproc, :pool})
  end

  setup do
    VersionRepo.query!("CREATE SCHEMA #{@prefix}")
    :ok
  end

  defp create_version_table(comment) do
    VersionRepo.query!("CREATE TABLE #{@prefix}.#{@table} (id integer)")

    if comment do
      VersionRepo.query!("COMMENT ON TABLE #{@prefix}.#{@table} IS '#{comment}'")
    end
  end

  test "a schema without the version table reads 0" do
    assert Chain.migrated_version_runtime(prefix: @prefix) == 0
    assert Chain.migrated_version_runtime(%{prefix: @prefix}) == 0
  end

  for {comment, expected} <- [
        {nil, 0},
        {"pkstf_schema:1", 1},
        {"pkstf_schema:0", 0},
        {"pkstf_schema:-1", 0},
        {"pkstf_schema:1 ", 0},
        {"1", 0},
        {"not a version", 0}
      ] do
    test "a version table commented #{inspect(comment)} reads #{expected}" do
      create_version_table(unquote(comment))
      assert Chain.migrated_version_runtime(prefix: @prefix) == unquote(expected)
    end
  end

  test "the test database's own install reads the current version" do
    assert Chain.migrated_version_runtime() == Chain.current_version()
  end

  test "an invalid prefix raises instead of reading 0" do
    assert_raise ArgumentError, fn -> Chain.migrated_version_runtime(prefix: "bad prefix") end
  end

  # 0 means "not installed", and `mix phoenix_kit.update` answers it with a
  # migration that runs the chain from V1.
  for repo <- [ErrorRepo, RaisingRepo, ExitingRepo] do
    test "a catalog that cannot be read raises instead of reading 0 (#{inspect(repo)})" do
      configured = Application.fetch_env!(:phoenix_kit, :repo)
      on_exit(fn -> Application.put_env(:phoenix_kit, :repo, configured) end)
      Application.put_env(:phoenix_kit, :repo, unquote(Module.concat(__MODULE__, repo)))

      assert_raise UnreadableError, fn -> Chain.migrated_version_runtime() end
    end
  end
end
