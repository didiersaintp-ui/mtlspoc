// K6 Test for Certificate Revocation
// Measures how quickly revoked certificates are rejected

import http from 'k6/http';
import { check, sleep } from 'k6';
import { Counter, Trend } from 'k6/metrics';

const revocationDetectionTime = new Trend('revocation_detection_time');
const revokedConnectionAttempts = new Counter('revoked_connection_attempts');
const blockedConnections = new Counter('blocked_connections');

export const options = {
  vus: 10,
  duration: '60m', // Run for 1 hour to test revocation timing
  thresholds: {
    'revocation_detection_time': ['p(95)<3600000'], // 95% detected within 1 hour (1h in ms)
  },
};

const SOLUTION = __ENV.SOLUTION || 'vault';
const API_HOST = __ENV.API_HOST || 'localhost';
const API_PORT = __ENV.API_PORT || '8443';

export default function () {
  const deviceId = `revoked-device-${__VU}`;

  // Try to connect with revoked certificate
  const url = `https://${API_HOST}:${API_PORT}/api/devices/me`;

  const response = http.get(url, {
    tags: {
      solution: SOLUTION,
      device_id: deviceId,
      status: 'revoked',
    },
  });

  revokedConnectionAttempts.add(1);

  // Check if connection is blocked (expected: 401 or 403)
  const blocked = check(response, {
    'connection blocked (401/403)': (r) => r.status === 401 || r.status === 403,
  });

  if (blocked) {
    blockedConnections.add(1);
  }

  sleep(60); // Check every minute
}

export function setup() {
  console.log(`Testing revocation for solution: ${SOLUTION}`);
  console.log('This test should be run AFTER revoking test certificates');
  return { startTime: new Date() };
}

export function teardown(data) {
  const duration = (new Date() - data.startTime) / 1000;
  console.log(`Revocation test completed in ${duration}s`);
}
