defmodule DstarDemo.MixProject do
  use Mix.Project

  @heroicons_version "v2.2.0"
  @heroicons_url "https://github.com/tailwindlabs/heroicons/archive/refs/tags/#{@heroicons_version}.tar.gz"
  @heroicons_sha256 "42bd31001127631a20270e7bd87ac13647bfcd628dd533e2ff31497068b4f7af"

  def project do
    [
      app: :dstar_demo,
      version: "0.1.0",
      elixir: "~> 1.15",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      listeners: [Phoenix.CodeReloader]
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {DstarDemo.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:phoenix, "~> 1.8.7"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.1.0"},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:phoenix_live_dashboard, "~> 0.8.3"},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.3", runtime: Mix.env() == :dev},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gettext, "~> 1.0"},
      {:jason, "~> 1.2"},
      {:dns_cluster, "~> 0.2.0"},
      {:bandit, "~> 1.5"},
      {:dstar, github: "ricotrevisan/dstar"},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, "~> 0.22"},
      {:tidewave, "~> 0.8", only: [:dev]},
      {:makeup, "~> 1.2"},
      {:makeup_elixir, "~> 1.0"},
      {:makeup_eex, "~> 2.0"},
      # makeup_eex's HEEx lexer refuses to run without an HTML lexer
      # registered. Its error message suggests "~> 1.0", which does not exist.
      {:makeup_html, "~> 0.2"}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ecto.setup", "assets.setup", "assets.build"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"],
      "assets.setup": [
        "tailwind.install --if-missing",
        "esbuild.install --if-missing",
        "heroicons.install --if-missing"
      ],
      "assets.build": [
        "compile",
        "heroicons.install --if-missing",
        "tailwind dstar_demo",
        "esbuild dstar_demo"
      ],
      "assets.deploy": [
        "heroicons.install --if-missing",
        "tailwind dstar_demo --minify",
        "esbuild dstar_demo --minify",
        "phx.digest"
      ],
      "heroicons.install": &install_heroicons/1,
      precommit: ["compile --warnings-as-errors", "deps.unlock --unused", "format", "test"]
    ]
  end

  defp install_heroicons(args) do
    dest = Path.expand("deps/heroicons", __DIR__)
    version_file = Path.join(dest, ".version")
    if_missing? = "--if-missing" in args

    already_installed? =
      File.regular?(version_file) and
        String.trim(File.read!(version_file)) == @heroicons_version and
        File.dir?(Path.join(dest, "optimized/24/outline")) and
        not File.exists?(Path.join(dest, ".git"))

    unless if_missing? and already_installed? do
      Mix.shell().info("Installing heroicons #{@heroicons_version} into #{dest}...")
      tarball = fetch_tarball!(@heroicons_url)

      actual_sha =
        :crypto.hash(:sha256, tarball)
        |> Base.encode16(case: :lower)

      if actual_sha != @heroicons_sha256 do
        Mix.raise("""
        Heroicons tarball checksum mismatch!
          expected: #{@heroicons_sha256}
          actual:   #{actual_sha}
        """)
      end

      prefix = "heroicons-#{String.trim_leading(@heroicons_version, "v")}/optimized/"
      File.mkdir_p!(Path.dirname(dest))

      tmp_dir =
        Path.join(Path.dirname(dest), ".heroicons-tmp-#{System.unique_integer([:positive])}")

      try do
        File.mkdir_p!(tmp_dir)
        {:ok, files} = :erl_tar.extract({:binary, tarball}, [:compressed, :memory])

        for {entry, content} <- files,
            path = List.to_string(entry),
            String.starts_with?(path, prefix),
            not String.ends_with?(path, "/") do
          rel = String.replace_prefix(path, prefix, "")

          if ".." in Path.split(rel) or Path.type(rel) != :relative do
            Mix.raise("Refusing to extract unsafe path from heroicons tarball: #{path}")
          end

          target = Path.join([tmp_dir, "optimized", rel])
          File.mkdir_p!(Path.dirname(target))
          File.write!(target, content)
        end

        File.write!(Path.join(tmp_dir, ".version"), @heroicons_version <> "\n")
        File.rm_rf!(dest)
        File.rename!(tmp_dir, dest)
      after
        File.rm_rf(tmp_dir)
      end
    end
  end

  defp fetch_tarball!(url) do
    {:ok, _} = Application.ensure_all_started(:inets)
    {:ok, _} = Application.ensure_all_started(:ssl)

    http_opts = [
      autoredirect: true,
      ssl: [
        verify: :verify_peer,
        cacerts: :public_key.cacerts_get(),
        depth: 3,
        customize_hostname_check: [
          match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
        ]
      ]
    ]

    headers = [{~c"user-agent", ~c"mix"}]

    case :httpc.request(:get, {String.to_charlist(url), headers}, http_opts, body_format: :binary) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        body

      other ->
        Mix.raise("Failed to download #{url}: #{inspect(other)}")
    end
  end
end
