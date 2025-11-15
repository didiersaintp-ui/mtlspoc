using Microsoft.AspNetCore.Mvc;
using Serilog;

namespace MtlsApi.Controllers;

[ApiController]
[Route("api/[controller]")]
public class DevicesController : ControllerBase
{
    private readonly IDeviceRepository _repository;
    private readonly MtlsMetrics _metrics;

    public DevicesController(IDeviceRepository repository, MtlsMetrics metrics)
    {
        _repository = repository;
        _metrics = metrics;
    }

    /// <summary>
    /// Get all registered devices
    /// </summary>
    [HttpGet]
    public async Task<ActionResult<IEnumerable<Device>>> GetAllDevices()
    {
        using (_metrics.MeasureRequestDuration("GET", "/api/devices", GetSolutionName()))
        {
            var devices = await _repository.GetAllDevicesAsync();
            return Ok(devices);
        }
    }

    /// <summary>
    /// Get a specific device by ID
    /// </summary>
    [HttpGet("{id}")]
    public async Task<ActionResult<Device>> GetDevice(string id)
    {
        using (_metrics.MeasureRequestDuration("GET", "/api/devices/{id}", GetSolutionName()))
        {
            var device = await _repository.GetDeviceAsync(id);
            if (device == null)
            {
                return NotFound(new { error = $"Device {id} not found" });
            }
            return Ok(device);
        }
    }

    /// <summary>
    /// Register a new device
    /// </summary>
    [HttpPost]
    public async Task<ActionResult<Device>> RegisterDevice([FromBody] RegisterDeviceRequest request)
    {
        using (_metrics.MeasureRequestDuration("POST", "/api/devices", GetSolutionName()))
        {
            var device = new Device(
                Id: request.Id,
                Name: request.Name,
                Status: "active",
                RegisteredAt: DateTime.UtcNow,
                CertificateSerial: null // Will be set when certificate is issued
            );

            var registered = await _repository.RegisterDeviceAsync(device);
            Log.Information("Device registered: {DeviceId} - {DeviceName}", device.Id, device.Name);

            return CreatedAtAction(nameof(GetDevice), new { id = device.Id }, registered);
        }
    }

    /// <summary>
    /// Revoke a device certificate
    /// </summary>
    [HttpPatch("{id}/revoke")]
    public async Task<ActionResult> RevokeDevice(string id)
    {
        using (_metrics.MeasureRequestDuration("PATCH", "/api/devices/{id}/revoke", GetSolutionName()))
        {
            var success = await _repository.RevokeDeviceAsync(id);
            if (!success)
            {
                return NotFound(new { error = $"Device {id} not found" });
            }

            Log.Warning("Device certificate revoked: {DeviceId}", id);
            return Ok(new { message = $"Device {id} certificate revoked", revokedAt = DateTime.UtcNow });
        }
    }

    /// <summary>
    /// Delete a device
    /// </summary>
    [HttpDelete("{id}")]
    public async Task<ActionResult> DeleteDevice(string id)
    {
        using (_metrics.MeasureRequestDuration("DELETE", "/api/devices/{id}", GetSolutionName()))
        {
            var device = await _repository.GetDeviceAsync(id);
            if (device == null)
            {
                return NotFound(new { error = $"Device {id} not found" });
            }

            // First revoke, then could delete from registry
            await _repository.RevokeDeviceAsync(id);
            Log.Warning("Device deleted: {DeviceId}", id);

            return NoContent();
        }
    }

    /// <summary>
    /// Get current authenticated device info from mTLS certificate
    /// </summary>
    [HttpGet("me")]
    public ActionResult<object> GetCurrentDevice()
    {
        var clientCert = HttpContext.Connection.ClientCertificate;
        if (clientCert == null)
        {
            return Unauthorized(new { error = "No client certificate provided" });
        }

        return Ok(new
        {
            subject = clientCert.Subject,
            issuer = clientCert.Issuer,
            serialNumber = clientCert.SerialNumber,
            notBefore = clientCert.NotBefore,
            notAfter = clientCert.NotAfter,
            thumbprint = clientCert.Thumbprint
        });
    }

    private string GetSolutionName()
    {
        // This will be set via environment variable in each solution
        return Environment.GetEnvironmentVariable("SOLUTION_NAME") ?? "unknown";
    }
}

public record RegisterDeviceRequest(string Id, string Name);
