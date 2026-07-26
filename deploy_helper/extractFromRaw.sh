#!/bin/bash
set -e

if [ -f .env ]; then
  export $(cat .env | sed 's/#.*//g' | xargs)
fi

RAW_TMP="$(dirname "$0")/raw.tmp"
DEPLOYMENT_FILE="$(dirname "$0")/out/deployment.json"
OUT_FILE="$(dirname "$0")/out/out.json"
DAPP_PATH="../noma-home/src/assets/"

if [ ! -s "$RAW_TMP" ]; then
  echo "Warning: $RAW_TMP is empty, skipping address extraction to avoid overwriting existing outputs."
  exit 0
fi

# Fetch network ID from the RPC URL
NETWORK_ID=$(curl -s -X POST -H "Content-Type: application/json" \
  --data '{"jsonrpc":"2.0","method":"net_version","params":[],"id":1}' \
  "$RPC_URL" | grep -o '"result":"[^"]*' | grep -o '[^"]*$')

# Validate NETWORK_ID
if [ -z "$NETWORK_ID" ]; then
  echo "Error: Failed to fetch network ID."
  exit 1
fi

declare -A ADDR_MAP

normalize_key() {
  local raw_key="$1"
  case "$raw_key" in
    "Factory deployed to address"|"Factory Address"|"Factory address") echo "Factory" ;;
    "Resolver Address"|"Resolver address") echo "Resolver" ;;
    "Model Helper Address"|"Model Helper address"|"ModelHelper address") echo "ModelHelper" ;;
    "IDOHelper Address"|"IDOHelper address") echo "IDOHelper" ;;
    "Proxy Address"|"Proxy address") echo "Proxy" ;;
    "Pool Address"|"Pool address") echo "Pool" ;;
    "Vault Address"|"Vault address") echo "Vault" ;;
    *) echo "$(echo "$raw_key" | awk '{print $1}')" ;;
  esac
}

load_existing_map() {
  local source_file="$1"
  if [ ! -f "$source_file" ]; then
    return
  fi

  while IFS= read -r line; do
    local key
    local value
    key=$(echo "$line" | sed -n 's/^[[:space:]]*"\([^"]*\)"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
    value=$(echo "$line" | sed -n 's/^[[:space:]]*"\([^"]*\)"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\2/p')
    if [ -n "$key" ] && [ -n "$value" ]; then
      ADDR_MAP["$key"]="$value"
    fi
  done < "$source_file"
}

# Merge with existing deployment data to avoid dropping keys not emitted in current step logs.
load_existing_map "$DEPLOYMENT_FILE"

# Apply latest raw log addresses (overwrite same key when present).
while IFS= read -r line; do
  raw_key=$(echo "$line" | awk -F: '{print $1}' | xargs)
  address=$(echo "$line" | awk -F: '{print $2}' | xargs)
  key=$(normalize_key "$raw_key")

  if [ -n "$key" ] && [ -n "$address" ]; then
    ADDR_MAP["$key"]="$address"
  fi
done < "$RAW_TMP"

# Write merged deployment.json
echo "{ \"$NETWORK_ID\": {" > "$DEPLOYMENT_FILE"
for key in "${!ADDR_MAP[@]}"; do
  echo "  \"$key\": \"${ADDR_MAP[$key]}\"," >> "$DEPLOYMENT_FILE"
done
sed -i '$ s/,$//' "$DEPLOYMENT_FILE"
echo "}}" >> "$DEPLOYMENT_FILE"

# Create out.json with specific keys used by tests/scripts
echo "{ \"$NETWORK_ID\": {" > "$OUT_FILE"
for key in "IDOHelper" "ModelHelper" "Proxy" "Factory" "Resolver"; do
  address=$(grep -o "\"$key\": \".*\"" "$DEPLOYMENT_FILE" | awk -F: '{print $2}' | xargs)
  if [ -n "$address" ]; then
    echo "  \"$key\": \"$address\"," >> "$OUT_FILE"
  fi
done
sed -i '$ s/,$//' "$OUT_FILE"
echo "}}" >> "$OUT_FILE"

# Update .env file to be in the root directory of the project
ENV_FILE="$(cd "$(dirname "$0")"/.. && pwd)/.env"

# Process individual environment variables
for env_var in "MODEL_HELPER_ADDRESS=ModelHelper" "POOL_ADDRESS=Pool" "VAULT_ADDRESS=Vault"; do
  env_name=$(echo "$env_var" | awk -F= '{print $1}')
  json_key=$(echo "$env_var" | awk -F= '{print $2}')
  address=$(grep -o "\"$json_key\": \".*\"" "$DEPLOYMENT_FILE" | awk -F: '{print $2}' | xargs)

  if [ -n "$address" ]; then
    # Check if the variable exists in the .env file and replace it
    if grep -q "^$env_name=" "$ENV_FILE"; then
      sed -i "s/^$env_name=.*/$env_name=$address/" "$ENV_FILE"
    else
      # Append the variable to the .env file
      echo "$env_name=$address" >> "$ENV_FILE"
    fi
  fi
done

# Display the resulting files
echo "Deployment addresses saved to $DEPLOYMENT_FILE and $OUT_FILE:"
cat "$DEPLOYMENT_FILE"
cat "$OUT_FILE"
echo ".env updated with selected addresses:"
cat "$ENV_FILE"
#cp "$DEPLOYMENT_FILE" "$DAPP_PATH/deployment.json"