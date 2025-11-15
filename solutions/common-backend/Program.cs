using Serilog;
using Prometheus;
using System.Security.Cryptography.X509Certificates;
using Microsoft.AspNetCore.Server.Kestrel.Core;
using Microsoft.AspNetCore.Server.Kestrel.Https;

var builder = WebApplication.CreateBuilder(args);

// Configure Serilog
Log.Logger = new LoggerConfiguration()
    .WriteTo.Console()
    .CreateLogger();

builder.Host.UseSerilog();

// Add services to the container
builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

// Add device repository (in-memory for demo)
builder.Services.AddSingleton<IDeviceRepository, InMemoryDeviceRepository>();

// Add mTLS metrics
builder.Services.AddSingleton<MtlsMetrics>();

// Add HTTP client for metrics
builder.Services.AddHttpClient();

// Configure Kestrel for HTTPS and mTLS
builder.WebHost.ConfigureKestrel(serverOptions =>
{
    serverOptions.ListenAnyIP(8080); // HTTP for health checks
    serverOptions.ListenAnyIP(8443, listenOptions =>
    {
        listenOptions.Protocols = HttpProtocols.Http1AndHttp2;
        listenOptions.UseHttps(httpsOptions =>
        {
            // This will be overridden by specific solution implementations
            httpsOptions.ClientCertificateMode = ClientCertificateMode.RequireCertificate;
            httpsOptions.AllowAnyClientCertificate(); // Override this in production!

            // Custom certificate validation will be added per solution
            httpsOptions.ClientCertificateValidation = (cert, chain, errors) =>
            {
                // Base validation - override in specific implementations
                Log.Information("Client certificate received: {Subject}", cert?.Subject);
                return true; // Override this!
            };
        });
    });
});

var app = builder.Build();

// Configure the HTTP request pipeline
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

// Prometheus metrics
app.UseMetricServer(); // /metrics endpoint
app.UseHttpMetrics();  // HTTP metrics

app.UseAuthorization();
app.MapControllers();

// Health check endpoint
app.MapGet("/health", () => Results.Ok(new { status = "healthy", timestamp = DateTime.UtcNow }));

Log.Information("🚀 mTLS API starting...");
app.Run();

// Device model
public record Device(string Id, string Name, string Status, DateTime RegisteredAt, string? CertificateSerial);

// Device repository interface
public interface IDeviceRepository
{
    Task<Device?> GetDeviceAsync(string id);
    Task<IEnumerable<Device>> GetAllDevicesAsync();
    Task<Device> RegisterDeviceAsync(Device device);
    Task<bool> RevokeDeviceAsync(string id);
    Task<bool> IsDeviceRevokedAsync(string certificateSerial);
}

// In-memory implementation
public class InMemoryDeviceRepository : IDeviceRepository
{
    private readonly Dictionary<string, Device> _devices = new();
    private readonly HashSet<string> _revokedCertificates = new();
    private readonly SemaphoreSlim _lock = new(1, 1);

    public async Task<Device?> GetDeviceAsync(string id)
    {
        await _lock.WaitAsync();
        try
        {
            return _devices.GetValueOrDefault(id);
        }
        finally
        {
            _lock.Release();
        }
    }

    public async Task<IEnumerable<Device>> GetAllDevicesAsync()
    {
        await _lock.WaitAsync();
        try
        {
            return _devices.Values.ToList();
        }
        finally
        {
            _lock.Release();
        }
    }

    public async Task<Device> RegisterDeviceAsync(Device device)
    {
        await _lock.WaitAsync();
        try
        {
            _devices[device.Id] = device;
            return device;
        }
        finally
        {
            _lock.Release();
        }
    }

    public async Task<bool> RevokeDeviceAsync(string id)
    {
        await _lock.WaitAsync();
        try
        {
            if (_devices.TryGetValue(id, out var device) && device.CertificateSerial != null)
            {
                _revokedCertificates.Add(device.CertificateSerial);
                _devices[id] = device with { Status = "revoked" };
                return true;
            }
            return false;
        }
        finally
        {
            _lock.Release();
        }
    }

    public async Task<bool> IsDeviceRevokedAsync(string certificateSerial)
    {
        await _lock.WaitAsync();
        try
        {
            return _revokedCertificates.Contains(certificateSerial);
        }
        finally
        {
            _lock.Release();
        }
    }
}

// Metrics collector
public class MtlsMetrics
{
    private readonly Counter _certificateValidations = Metrics.CreateCounter(
        "mtls_certificate_validations_total",
        "Total number of certificate validations",
        new CounterConfiguration { LabelNames = new[] { "result", "solution" } });

    private readonly Histogram _requestDuration = Metrics.CreateHistogram(
        "mtls_request_duration_seconds",
        "HTTP request duration in seconds",
        new HistogramConfiguration { LabelNames = new[] { "method", "endpoint", "solution" } });

    private readonly Gauge _activeConnections = Metrics.CreateGauge(
        "mtls_active_connections",
        "Number of active mTLS connections",
        new GaugeConfiguration { LabelNames = new[] { "solution" } });

    public void RecordCertificateValidation(bool success, string solution)
    {
        _certificateValidations.WithLabels(success ? "success" : "failure", solution).Inc();
    }

    public IDisposable MeasureRequestDuration(string method, string endpoint, string solution)
    {
        return _requestDuration.WithLabels(method, endpoint, solution).NewTimer();
    }

    public void SetActiveConnections(int count, string solution)
    {
        _activeConnections.WithLabels(solution).Set(count);
    }
}
