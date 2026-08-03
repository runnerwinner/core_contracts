#!/bin/bash
set -euo pipefail

# Parse command-line arguments
NETWORKS=""
NO_RESET=false
DEPLOY_VAULT=false
while [[ $# -gt 0 ]]; do
  case $1 in
    --networks)
      NETWORKS="$2"
      shift 2
      ;;
    --no-reset)
      NO_RESET=true
      shift
      ;;
    --deploy-vault)
      DEPLOY_VAULT=true
      shift
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

# Default to a single network deployment if --networks not provided
if [ -z "$NETWORKS" ]; then
  NETWORKS="[default]"
fi

if [ -f .env ]; then
  export $(cat .env | sed 's/#.*//g' | xargs)
fi

FORGE_EXTRA_ARGS=()

is_local_rpc() {
  [[ "$1" == http://127.0.0.1:* ]] || [[ "$1" == http://localhost:* ]] || [[ "$1" == http://0.0.0.0:* ]]
}

run_forge_script() {
  local script_path="$1"
  forge script "$script_path" -vvvv --rpc-url="$RPC_URL" --private-key="$PRIVATE_KEY" --gas-price 50000000000 --broadcast --slow --optimize "${FORGE_EXTRA_ARGS[@]}"
}

OUT="$(dirname "$0")/deploy_helper/out"
OUT_DUMMY="$OUT/out_dummy.json"
OUT_BASE="$OUT/base_deployment.json"

if [ ! -d "$OUT" ]; then
  mkdir -p "$OUT"
fi

sync_out_dummy() {
  if [ -f "$OUT/deployment.json" ]; then
    cp "$OUT/deployment.json" "$OUT_DUMMY"

    if [ -f "$OUT_BASE" ]; then
      BASE_RESOLVER=$(sed -n 's/.*"Resolver"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$OUT_BASE" | head -n 1)
      BASE_FACTORY=$(sed -n 's/.*"Factory"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$OUT_BASE" | head -n 1)

      if [ -n "$BASE_RESOLVER" ]; then
        sed -i "s/\"Resolver\"[[:space:]]*:[[:space:]]*\"[^\"]*\"/\"Resolver\": \"$BASE_RESOLVER\"/" "$OUT_DUMMY"
      fi

      if [ -n "$BASE_FACTORY" ]; then
        sed -i "s/\"Factory\"[[:space:]]*:[[:space:]]*\"[^\"]*\"/\"Factory\": \"$BASE_FACTORY\"/" "$OUT_DUMMY"
      fi
    fi
  fi
}

# Define the output files
# DEPLOY_LOG=$(mktemp)
DEPLOY_LOG_1="$(dirname "$0")/deploy_helper/deploy1.log"
DEPLOY_LOG_2="$(dirname "$0")/deploy_helper/deploy2.log"
DEPLOY_LOG_3="$(dirname "$0")/deploy_helper/deploy3.log"
DEPLOY_LOG_4="$(dirname "$0")/deploy_helper/deploy4.log"
DEPLOY_LOG_5="$(dirname "$0")/deploy_helper/deploy5.log"
DEPLOY_LOG_6="$(dirname "$0")/deploy_helper/deploy6.log"
RAW_TMP="$(dirname "$0")/deploy_helper/raw.tmp"
DEPLOYMENT_FILE="$OUT/deployment.json"

# Initialize deployment.json with empty object if deploying to multiple networks
if [ "$NETWORKS" != "[default]" ]; then
  if [ "$NO_RESET" = false ]; then
    echo "{}" > "$DEPLOYMENT_FILE"
  fi
  export MULTI_NETWORK_MODE="true"
else
  export MULTI_NETWORK_MODE="false"
fi

# Parse networks array [1337,143] to iterate
NETWORK_LIST=$(echo "$NETWORKS" | tr -d '[]' | tr ',' ' ')

# If default, use current RPC_URL from .env
if [ "$NETWORKS" = "[default]" ]; then
  NETWORK_LIST="default"
fi

# Deploy to the first network only (or default RPC_URL)
PRIMARY_NETWORK=$(echo "$NETWORK_LIST" | awk '{print $1}')
echo "Deploying to primary network: $PRIMARY_NETWORK"

# Set RPC_URL based on network (you may need to adjust this logic)
if [ "$PRIMARY_NETWORK" != "default" ]; then
  # Look for RPC_URL_<NETWORK> in .env, e.g., RPC_URL_1337, RPC_URL_143
  NETWORK_RPC_VAR="RPC_URL_${PRIMARY_NETWORK}"
  NETWORK_RPC_URL="${!NETWORK_RPC_VAR}"

  if [ -z "$NETWORK_RPC_URL" ]; then
    echo "Warning: RPC_URL_${PRIMARY_NETWORK} not found in .env, using default RPC_URL"
    NETWORK_RPC_URL="$RPC_URL"
  fi

  export RPC_URL="$NETWORK_RPC_URL"
fi

if is_local_rpc "$RPC_URL"; then
  FORGE_EXTRA_ARGS+=(--disable-code-size-limit --non-interactive)
fi

# Step 1: Capture output of the deployment commands
run_forge_script script/deploy/DeployFactory.s.sol | tee "$DEPLOY_LOG_1"
awk '
  /== Logs ==/ { in_logs = 1; next } # Start capturing after "== Logs =="
  in_logs && /[Aa]ddress:/ { print; next } # Capture lines with "address:" or "Address:"
  in_logs && /^$/ { in_logs = 0 } # Stop capturing after a blank line
' "$DEPLOY_LOG_1" > "$RAW_TMP"

# # Step 5: Extract the addresses and update the deployment file
bash "$(dirname "$0")/deploy_helper/extractFromRaw.sh"
cp "$OUT/deployment.json" "$OUT_BASE"
sync_out_dummy

run_forge_script script/deploy/DeployVaultUpgrade1.s.sol | tee "$DEPLOY_LOG_2"

awk '
  /== Logs ==/ { in_logs = 1; next } # Start capturing after "== Logs =="
  in_logs && /[Aa]ddress:/ { print; next } # Capture lines with "address:" or "Address:"
  in_logs && /^$/ { in_logs = 0 } # Stop capturing after a blank line
' "$DEPLOY_LOG_2" > "$RAW_TMP"

# # Step 5: Extract the addresses and update the deployment file
bash "$(dirname "$0")/deploy_helper/extractFromRaw.sh"
sync_out_dummy

run_forge_script script/deploy/DeployVaultUpgrade2.s.sol | tee "$DEPLOY_LOG_3"

awk '
  /== Logs ==/ { in_logs = 1; next } # Start capturing after "== Logs =="
  in_logs && /[Aa]ddress:/ { print; next } # Capture lines with "address:" or "Address:"
  in_logs && /^$/ { in_logs = 0 } # Stop capturing after a blank line
' "$DEPLOY_LOG_3" > "$RAW_TMP"

# # Step 5: Extract the addresses and update the deployment file
bash "$(dirname "$0")/deploy_helper/extractFromRaw.sh"
sync_out_dummy

run_forge_script script/deploy/DeploySatellite.s.sol | tee "$DEPLOY_LOG_4"

awk '
  /== Logs ==/ { in_logs = 1; next } # Start capturing after "== Logs =="
  in_logs && /[Aa]ddress:/ { print; next } # Capture lines with "address:" or "Address:"
  in_logs && /^$/ { in_logs = 0 } # Stop capturing after a blank line
' "$DEPLOY_LOG_4" > "$RAW_TMP"

# # Step 5: Extract the addresses and update the deployment file
bash "$(dirname "$0")/deploy_helper/extractFromRaw.sh"
sync_out_dummy

run_forge_script script/deploy/ConfigureFactory.s.sol | tee "$DEPLOY_LOG_5"

awk '
  /== Logs ==/ { in_logs = 1; next } # Start capturing after "== Logs =="
  in_logs && /[Aa]ddress:/ { print; next } # Capture lines with "address:" or "Address:"
  in_logs && /^$/ { in_logs = 0 } # Stop capturing after a blank line
' "$DEPLOY_LOG_5" > "$RAW_TMP"

# # Step 5: Extract the addresses and update the deployment file
bash "$(dirname "$0")/deploy_helper/extractFromRaw.sh"
sync_out_dummy

# Step 6: Deploy the Vault contract (optional)
if [ "$DEPLOY_VAULT" = true ]; then
  run_forge_script script/deploy/DeployVault.s.sol | tee "$DEPLOY_LOG_6"

  # Step 2: Extract relevant logs into a temporary file
  awk '
    /== Logs ==/ { in_logs = 1; next } # Start capturing after "== Logs =="
    in_logs && /[Aa]ddress:/ { print; next } # Capture lines with "address:" or "Address:"
    in_logs && /^$/ { in_logs = 0 } # Stop capturing after a blank line
  ' "$DEPLOY_LOG_6" > "$RAW_TMP"

  # # Step 5: Extract the addresses and update the deployment file
  bash "$(dirname "$0")/deploy_helper/extractFromRaw.sh"
  sync_out_dummy
fi

echo "Completed deployment for network: $PRIMARY_NETWORK"

# If multi-network mode, copy addresses to other networks
if [ "$MULTI_NETWORK_MODE" = "true" ]; then
  export COPY_NETWORKS="$NETWORKS"
  sh "$(dirname "$0")/deploy_helper/copyToNetworks.sh"
fi

echo "All deployments completed!"

