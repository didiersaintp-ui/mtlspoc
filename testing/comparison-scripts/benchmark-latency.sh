#!/bin/bash

# Benchmark mTLS Handshake Latency for all 3 solutions

set -e

RESULTS_DIR="./results"
mkdir -p ${RESULTS_DIR}

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
OUTPUT_FILE="${RESULTS_DIR}/latency_comparison_${TIMESTAMP}.txt"

echo "🔍 Benchmarking mTLS Handshake Latency"
echo "======================================"
echo ""

# Function to measure latency
measure_latency() {
  local solution=$1
  local namespace=$2
  local service=$3
  local port=$4

  echo "Testing ${solution}..."

  # Port forward in background
  kubectl port-forward -n ${namespace} svc/${service} ${port}:${port} &
  PF_PID=$!
  sleep 5

  # Use openssl s_time to measure handshake performance
  # Run 100 connections and measure time
  LATENCY=$(openssl s_time \
    -connect localhost:${port} \
    -time 30 \
    -www /health 2>&1 | grep "connections in" | awk '{print $1/$3*1000}' || echo "ERROR")

  # Kill port-forward
  kill $PF_PID 2>/dev/null || true
  sleep 2

  echo "${solution}: ${LATENCY} ms per connection"
  echo "${solution},${LATENCY}" >> ${OUTPUT_FILE}
}

# Header
echo "Solution,Latency_ms" > ${OUTPUT_FILE}

# Test Solution 1 (SPIRE)
echo ""
echo "1️⃣  Testing Solution 1: SPIFFE/SPIRE"
measure_latency "SPIRE" "mtls-solution1" "mtls-backend" 8443

# Test Solution 2 (Vault)
echo ""
echo "2️⃣  Testing Solution 2: Vault"
measure_latency "Vault" "mtls-solution2" "mtls-backend" 8443

# Test Solution 3 (EJBCA) - if deployed
if kubectl get namespace mtls-solution3 &>/dev/null; then
  echo ""
  echo "3️⃣  Testing Solution 3: EJBCA"
  measure_latency "EJBCA" "mtls-solution3" "mtls-backend" 8443
else
  echo ""
  echo "3️⃣  Solution 3 (EJBCA) not deployed, skipping"
fi

echo ""
echo "======================================"
echo "✅ Latency benchmarking complete!"
echo "======================================"
echo ""
echo "📊 Results saved to: ${OUTPUT_FILE}"
echo ""

# Display results
echo "Summary:"
cat ${OUTPUT_FILE}

echo ""
echo "📈 To visualize results, run:"
echo "   python3 generate-report.py ${OUTPUT_FILE}"
