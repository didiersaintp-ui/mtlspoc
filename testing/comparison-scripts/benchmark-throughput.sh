#!/bin/bash

# Benchmark Throughput (requests/sec) for all 3 solutions

set -e

RESULTS_DIR="./results"
mkdir -p ${RESULTS_DIR}

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
OUTPUT_FILE="${RESULTS_DIR}/throughput_comparison_${TIMESTAMP}.txt"

echo "🚀 Benchmarking Throughput (req/sec)"
echo "===================================="
echo ""

# Function to measure throughput using K6
measure_throughput() {
  local solution=$1
  local namespace=$2
  local port=$3

  echo "Testing ${solution}..."

  # Run K6 test
  cd ../load-tests/k6

  k6 run \
    --vus 1000 \
    --duration 60s \
    --env SOLUTION=${solution} \
    --env API_HOST=mtls-backend.${namespace}.svc.cluster.local \
    --env API_PORT=${port} \
    --out json=${RESULTS_DIR}/${solution}_throughput.json \
    test-mtls-connection.js

  # Extract throughput from results
  THROUGHPUT=$(cat ${RESULTS_DIR}/${solution}_throughput.json | \
    jq '[.metrics.http_reqs.values.rate] | add / length' || echo "0")

  echo "${solution}: ${THROUGHPUT} req/s"
  echo "${solution},${THROUGHPUT}" >> ${OUTPUT_FILE}

  cd - > /dev/null
}

# Header
echo "Solution,Throughput_req_per_sec" > ${OUTPUT_FILE}

# Test Solution 1 (SPIRE)
echo ""
echo "1️⃣  Testing Solution 1: SPIFFE/SPIRE"
measure_throughput "SPIRE" "mtls-solution1" 8443

# Test Solution 2 (Vault)
echo ""
echo "2️⃣  Testing Solution 2: Vault"
measure_throughput "Vault" "mtls-solution2" 8443

# Test Solution 3 (EJBCA) - if deployed
if kubectl get namespace mtls-solution3 &>/dev/null; then
  echo ""
  echo "3️⃣  Testing Solution 3: EJBCA"
  measure_throughput "EJBCA" "mtls-solution3" 8443
else
  echo ""
  echo "3️⃣  Solution 3 (EJBCA) not deployed, skipping"
fi

echo ""
echo "===================================="
echo "✅ Throughput benchmarking complete!"
echo "===================================="
echo ""
echo "📊 Results saved to: ${OUTPUT_FILE}"
echo ""

# Display results
echo "Summary:"
cat ${OUTPUT_FILE}

echo ""
echo "📈 To visualize results, run:"
echo "   python3 generate-report.py"
