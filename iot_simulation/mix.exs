defmodule IotSimulator.MixProject do
  use Mix.Project

  def project do
    [
      app: :iot_simulator,
      version: "0.1.0",
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {IotSimulator.Application, []}
    ]
  end

  defp deps do
    [
      {:tortoise, "~> 0.10"},
      {:jason, "~> 1.4"},
      {:dotenvy, "~> 0.8.0", only: [:dev]}
    ]
  end
end
