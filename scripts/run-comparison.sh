#!/bin/bash

# Run Complete Comparison Tests for all mTLS Solutions

set -e

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${PROJECT_ROOT}/testing/comparison-scripts"

echo "🧪 Running Complete Comparison Tests"
echo "====================================="
echo ""

# Make scripts executable
chmod +x benchmark-latency.sh benchmark-throughput.sh benchmark-revocation.sh

# Run benchmarks
echo "1️⃣  Running Latency Benchmark..."
./benchmark-latency.sh
echo ""

echo "2️⃣  Running Throughput Benchmark..."
./benchmark-throughput.sh
echo ""

echo "3️⃣  Running Revocation Time Benchmark..."
./benchmark-revocation.sh
echo ""

# Generate report
echo "📊 Generating Comparison Report..."
python3 generate-report.py

echo ""
echo "====================================="
echo "✅ All Comparison Tests Complete!"
echo "====================================="
echo ""
echo "📁 Results saved in: testing/comparison-scripts/results/"
echo ""
echo "📊 View the report:"
echo "   cat testing/comparison-scripts/results/comparison_report_*.md"
echo ""
