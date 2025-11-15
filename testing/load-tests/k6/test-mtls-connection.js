// K6 Load Test for mTLS Solutions
// Tests connection latency and throughput for all 3 solutions

import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend, Counter } from 'k6/metrics';

// Custom metrics
const connectionErrors = new Counter('connection_errors');
const successfulConnections = new Counter('successful_connections');
const mtlsHandshakeDuration = new Trend('mtls_handshake_duration');
const requestDuration = new Trend('request_duration');

// Test configuration
export const options = {
  stages: [
    { duration: '1m', target: 100 },    // Ramp up to 100 users
    { duration: '3m', target: 1000 },   // Ramp up to 1,000 users
    { duration: '5m', target: 1000 },   // Stay at 1,000 users
    { duration: '2m', target: 5000 },   // Spike to 5,000 users
    { duration: '5m', target: 5000 },   // Stay at 5,000 users
    { duration: '2m', target: 10000 },  // Spike to 10,000 users (if testing for 10k)
    { duration: '3m', target: 10000 },  // Stay at 10,000 users
    { duration: '2m', target: 0 },      // Ramp down to 0 users
  ],
  thresholds: {
    'http_req_duration': ['p(95)<500', 'p(99)<1000'], // 95% of requests under 500ms, 99% under 1s
    'http_req_failed': ['rate<0.01'], // Less than 1% errors
    'connection_errors': ['count<100'], // Less than 100 connection errors total
  },
};

// Get solution from environment variable
const SOLUTION = __ENV.SOLUTION || 'vault';  // spire, vault, or ejbca
const API_HOST = __ENV.API_HOST || 'localhost';
const API_PORT = __ENV.API_PORT || '8443';

// TLS configuration (mTLS)
const tlsConfig = {
  // In real test, load actual certificates
  // For now, test HTTP endpoint or configure certificates
};

export default function () {
  const deviceId = `device-${__VU}`;  // Virtual User as device ID
  const url = `https://${API_HOST}:${API_PORT}/api/devices/me`;

  const params = {
    // TLS client certificate configuration
    // In production, load certificates from files
    tags: {
      solution: SOLUTION,
      device_id: deviceId,
    },
  };

  // Measure request
  const start = new Date();
  const response = http.get(url, params);
  const duration = new Date() - start;

  // Record metrics
  requestDuration.add(duration);

  // Check response
  const success = check(response, {
    'status is 200': (r) => r.status === 200,
    'response has device info': (r) => r.json('subject') !== undefined,
    'mTLS certificate validated': (r) => r.status !== 401 && r.status !== 403,
  });

  if (success) {
    successfulConnections.add(1);
  } else {
    connectionErrors.add(1);
  }

  // Small sleep to simulate realistic device behavior
  sleep(Math.random() * 2 + 1); // Random sleep between 1-3 seconds
}

// Setup function (runs once per VU)
export function setup() {
  console.log(`Starting load test for solution: ${SOLUTION}`);
  console.log(`Target: ${API_HOST}:${API_PORT}`);
  return { solution: SOLUTION, startTime: new Date() };
}

// Teardown function (runs once after test)
export function teardown(data) {
  console.log(`Test completed for solution: ${data.solution}`);
  const duration = (new Date() - data.startTime) / 1000;
  console.log(`Total test duration: ${duration}s`);
}
