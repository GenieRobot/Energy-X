require "open3"

namespace :energy_x do
  namespace :chain do
    desc "Deploy EnergyXLedger with forge create and write CHAIN_CONTRACT to .env.local"
    task :deploy do
      rpc = ENV.fetch("CHAIN_RPC_URL")
      from = ENV.fetch("CHAIN_FROM")
      out, status = Open3.capture2e(
        "forge", "create", "src/EnergyXLedger.sol:EnergyXLedger",
        "--rpc-url", rpc, "--unlocked", "--from", from, "--broadcast",
        chdir: Rails.root.join("chain").to_s
      )
      address = out[/Deployed to:\s*(0x[0-9a-fA-F]{40})/, 1]
      abort "forge create failed:\n#{out}" unless status.success? && address

      env_file = Rails.root.join(".env.local")
      lines = env_file.exist? ? env_file.readlines(chomp: true).reject { |l| l.start_with?("CHAIN_CONTRACT=") } : []
      env_file.write((lines + ["CHAIN_CONTRACT=#{address}"]).join("\n") + "\n")
      puts address
    end
  end
end
